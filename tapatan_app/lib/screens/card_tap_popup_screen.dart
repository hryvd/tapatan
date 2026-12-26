import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../providers/wallet_cards_provider.dart';
import '../services/account_backend_service.dart';
import '../services/generational_features.dart';
import '../services/nfc_service.dart';
import '../ui/card_face.dart' as ui_card;
import '../ui/shipbits_ui.dart';
import '../ui/tapatan_brand.dart';
import '../ui/tapat_card_3d.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/error_messages.dart';
import '../utils/lucide_icons.dart';

/// Translucent Android OS home-screen popup displayed when the user taps their
/// physical JCOP4 smart card outside the app. Prompts to activate whichever card
/// is currently selected on the Cards page and keeps the whole app in sync.
class CardTapPopupScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? initialTapPayload;
  final VoidCallback? onDismiss;
  final VoidCallback? onOpenApp;

  const CardTapPopupScreen({
    super.key,
    this.initialTapPayload,
    this.onDismiss,
    this.onOpenApp,
  });

  @override
  ConsumerState<CardTapPopupScreen> createState() => _CardTapPopupScreenState();
}

class _CardTapPopupScreenState extends ConsumerState<CardTapPopupScreen>
    with SingleTickerProviderStateMixin {
  static const _channel = MethodChannel('com.sare.secure_nfc_pay/nfc_popup');

  late final AnimationController _fadeCtrl;
  late final CurvedAnimation _fadeAnim;
  late final PageController _cardPageCtrl;
  String _tappedUid = '';
  bool _hasTag = false;
  bool _hydrated = false;
  bool _autoActivated = false;
  bool _syncingChip = false;
  bool _syncedToChip = false;
  bool _dismissing = false;
  String? _statusNote;
  Timer? _tick;
  int _secsLeft = 300;
  int _lastSyncedCardIdx = -1;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 140),
    );
    _fadeAnim = CurvedAnimation(
      parent: _fadeCtrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduce) {
        _fadeCtrl.value = 1.0;
      } else {
        _fadeCtrl.forward();
      }
    });
    _cardPageCtrl = PageController(viewportFraction: 1.0, initialPage: 0);

    if (widget.initialTapPayload != null) {
      _applyPayload(widget.initialTapPayload!);
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNewCardTap' && call.arguments is Map && mounted) {
        _applyPayload(Map<String, dynamic>.from(call.arguments as Map));
      }
      return null;
    });

    _bootstrapPopup();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final user = ref.read(userProvider);
      if (user.cardArmed && user.cardActiveUntilEpoch > 0) {
        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final left = (user.cardActiveUntilEpoch - nowEpoch).clamp(0, 300);
        if (left != _secsLeft) {
          setState(() => _secsLeft = left);
        }
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _cardPageCtrl.dispose();
    _fadeAnim.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  void _applyPayload(Map<String, dynamic> map) {
    final uid = (map['uid'] ?? '').toString().trim();
    final hasTag = map['hasTag'] == true || uid.isNotEmpty;
    if (mounted && (uid.isNotEmpty || hasTag)) {
      setState(() {
        if (uid.isNotEmpty) _tappedUid = uid;
        if (hasTag) _hasTag = true;
      });
    }
    if (hasTag &&
        _hydrated &&
        mounted &&
        !ref.read(userProvider).cardArmed &&
        !_autoActivated) {
      _autoActivated = true;
      unawaited(_autoActivateCurrentCard());
    }
  }

  Future<void> _autoActivateCurrentCard() async {
    if (!mounted) return;
    final user = ref.read(userProvider);
    final cardMeta = ref.read(walletCardMetaProvider);
    final cards = resolveWalletCards(user, cardMeta);
    final activeIdx = resolveActiveCardIndex(cards, user.activeCardId);
    await _activateSelectedCard(cards[activeIdx]);
  }

  Future<void> _bootstrapPopup() async {
    if (widget.initialTapPayload == null) {
      try {
        final payload = await _channel.invokeMethod<dynamic>(
          'getInitialTapPayload',
        );
        if (payload is Map && mounted) {
          _applyPayload(Map<String, dynamic>.from(payload));
        }
      } on MissingPluginException {
        // Running inside unit/widget tests or unsupported host
      } catch (_) {}
    }

    // Hydrate remembered or active session account without overriding if caller
    // already seeded UserNotifier (e.g., widget tests or active foreground state).
    final cur = ref.read(userProvider);
    if (cur.email.isEmpty && cur.virtualCards.isEmpty) {
      final session = await AccountBackendService.getActiveSessionAccount() ??
          await AccountBackendService.getRememberedAccount(forceReload: true);
      if (session != null && mounted) {
        await ref
            .read(userProvider.notifier)
            .applyAuthenticatedAccount(session);
      }
    } else {
      await ref.read(userProvider.notifier).syncArmedStateFromPrefs();
    }
    if (mounted) {
      await ref.read(walletCardMetaProvider.notifier).reload();
    }
    _hydrated = true;
    if (_hasTag &&
        mounted &&
        !ref.read(userProvider).cardArmed &&
        !_autoActivated) {
      _autoActivated = true;
      await _autoActivateCurrentCard();
    }
  }

  Future<void> _activateSelectedCard(ResolvedWalletCard activeCard) async {
    final notifier = ref.read(userProvider.notifier);
    if (ref.read(userProvider).activeCardId != activeCard.raw.id) {
      notifier.setActiveCard(activeCard.raw.id);
    }
    final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final until = nowEpoch + 300;
    notifier.armCard(
      activeUntilEpoch: until,
      syncedBalance: ref.read(userProvider).balance,
    );
    HapticFeedback.mediumImpact();
    setState(() {
      _secsLeft = 300;
      _statusNote = null;
    });
  }

  Future<void> _syncActiveToPhysicalChip(ResolvedWalletCard activeCard) async {
    if (_syncingChip) return;
    final user = ref.read(userProvider);
    if (user.email.isEmpty) {
      setState(() {
        _statusNote = 'Sign in once inside tap@tan before syncing chip data.';
      });
      return;
    }
    setState(() {
      _syncingChip = true;
      _statusNote = 'Hold your smart card steady against the back of phone…';
    });

    final res = await NfcService.activateCardWallet(
      cardId: user.cardId,
      email: user.email,
      handle: user.displayHandle,
      balance: user.balance,
      accountSlot: user.activeAccountSlot,
      singleTapAutoLock: user.singleTapAutoLock,
      pinVerified: true,
    );

    if (!mounted) return;
    if (res['success'] == true) {
      final centavos = (res['syncedBalanceCentavos'] as num?)?.toInt();
      ref.read(userProvider.notifier).armCard(
            activeUntilEpoch: res['activeUntilEpoch'] as int?,
            syncedBalance: centavos != null ? centavos / 100.0 : null,
            walletSeq: res['walletSeq'] as int?,
          );
      setState(() {
        _syncingChip = false;
        _syncedToChip = true;
        _statusNote = '${activeCard.ui.name} synced to chip & ready at POS';
      });
    } else {
      setState(() {
        _syncingChip = false;
        _statusNote = humanizeError(
          (res['error'] as String?) ?? 'Hold card steady to sync chip.',
        );
      });
    }
  }

  Future<void> _dismiss() async {
    if (_dismissing) return;
    _dismissing = true;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!reduce && _fadeCtrl.value > 0.0) {
      await _fadeCtrl.reverse();
    }
    if (!mounted) return;
    if (widget.onDismiss != null) {
      widget.onDismiss!();
      return;
    }
    try {
      await _channel.invokeMethod<dynamic>('dismissPopup');
      return;
    } on MissingPluginException {
      // Fall through to Navigator pop inside Flutter test/in-app host
    } catch (_) {}
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openMainWallet() async {
    if (widget.onOpenApp != null) {
      widget.onOpenApp!();
      return;
    }
    try {
      await _channel.invokeMethod<dynamic>('openMainApp');
      return;
    } on MissingPluginException {
      // Fall back to main shell inside widget test
    } catch (_) {}
    if (mounted) {
      await Navigator.of(context).pushReplacementNamed('/main');
    }
  }

  String _mmss(int secs) {
    final s = secs.clamp(0, 3599);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  String _peso(double amount) {
    final abs = amount.abs().toStringAsFixed(2);
    final parts = abs.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return '₱$intPart.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final cardMeta = ref.watch(walletCardMetaProvider);
    final genPrefs = ref.watch(generationalPrefsProvider);
    final isBiz = genPrefs.workspaceMode == WorkspaceMode.business;
    final express = genPrefs.expressTransit;
    final cards = resolveWalletCards(user, cardMeta);
    final activeIdx = resolveActiveCardIndex(cards, user.activeCardId);
    final activeCard = cards[activeIdx];
    final holder = user.name.trim().isNotEmpty
        ? user.name.trim().toUpperCase()
        : (activeCard.raw.holderName.trim().isNotEmpty &&
                activeCard.raw.holderName.trim().toLowerCase() != 'richard'
            ? activeCard.raw.holderName.trim().toUpperCase()
            : 'TAPAT MEMBER');
    final tail = activeCard.ui.num.length >= 4
        ? activeCard.ui.num.substring(activeCard.ui.num.length - 4)
        : activeCard.ui.num;
    final armed = user.cardArmed;

    if (activeIdx != _lastSyncedCardIdx) {
      _lastSyncedCardIdx = activeIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_cardPageCtrl.hasClients) return;
        final curPage = _cardPageCtrl.page?.round() ?? _cardPageCtrl.initialPage;
        if (curPage != activeIdx) {
          _cardPageCtrl.jumpToPage(activeIdx);
        }
      });
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _dismiss,
              child: FadeTransition(
                key: const ValueKey('popup-backdrop-fade'),
                opacity: _fadeAnim,
                child: ColoredBox(
                  color: T.isDark
                      ? const Color(0x88040A12)
                      : const Color(0x6E09131F),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                          decoration: BoxDecoration(
                            color: T.isDark
                                ? const Color(0xEC0F1A28)
                                : Colors.white.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: T.isDark
                                  ? T.surfaceBorder
                                  : Colors.white.withValues(alpha: 0.92),
                              width: 1.2,
                            ),
                            boxShadow: T.strongShadow,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 34,
                                height: 4,
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: T.slate300,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        TapatanLogo(
                                          size: TapatanLogoSize.sm,
                                          color: T.ink,
                                          accent: T.teal,
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color:
                                                armed ? T.tealPale : T.skyPale,
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: armed
                                              ? Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      'ACTIVE · ',
                                                      style: T.mono(
                                                        9,
                                                        w: T.w700,
                                                        color: T.tealPressed,
                                                        ls: 0.6,
                                                      ),
                                                    ),
                                                    ShipbitsTimerRoll(
                                                      text: _mmss(_secsLeft),
                                                      style: T.mono(
                                                        9,
                                                        w: T.w700,
                                                        color: T.tealPressed,
                                                        ls: 0.6,
                                                      ),
                                                    ),
                                                  ],
                                                )
                                              : Text(
                                                  _tappedUid.isNotEmpty
                                                      ? 'CARD DETECTED'
                                                      : 'SMART CARD',
                                                  style: T.mono(
                                                    9,
                                                    w: T.w700,
                                                    color: T.skyText,
                                                    ls: 0.6,
                                                  ),
                                                ),
                                        ),
                                        if (isBiz || express.enabled)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: isBiz
                                                  ? T.skyPale
                                                  : T.tealPale,
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              isBiz
                                                  ? 'BUSINESS'
                                                  : 'EXPRESS ₱${express.capAmount.toStringAsFixed(0)}',
                                              style: T.mono(
                                                8.5,
                                                w: T.w700,
                                                color: isBiz
                                                    ? T.skyText
                                                    : T.tealPressed,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  GlassIconBtn(
                                    icon: LucideIcons.x,
                                    size: 32,
                                    iconSize: 15,
                                    onTap: _dismiss,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: SizedBox(
                                  height: 156,
                                  child: PageView.builder(
                                    controller: _cardPageCtrl,
                                    physics: cards.length > 1
                                        ? const BouncingScrollPhysics()
                                        : const NeverScrollableScrollPhysics(),
                                    itemCount: cards.length,
                                    onPageChanged: (idx) {
                                      if (idx >= 0 && idx < cards.length) {
                                        HapticFeedback.selectionClick();
                                        _lastSyncedCardIdx = idx;
                                        ref
                                            .read(userProvider.notifier)
                                            .setActiveCard(cards[idx].raw.id);
                                      }
                                    },
                                    itemBuilder: (_, i) {
                                      final item = cards[i];
                                      return Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 236),
                                          child: AspectRatio(
                                            aspectRatio: 1.586,
                                            child: FittedBox(
                                              fit: BoxFit.contain,
                                              child: SizedBox(
                                                width: 280,
                                                height: 176.5,
                                                child: item.ui.physical
                                                    ? TapatCard3D(
                                                        compact: true,
                                                        handle:
                                                            user.displayHandle,
                                                        holder: holder,
                                                        cardNumber: item.ui.num,
                                                        forgedPads: 6,
                                                        litPads: 6,
                                                        hardwareInteraction:
                                                            armed &&
                                                                i == activeIdx,
                                                        nfcActive: armed &&
                                                            i == activeIdx,
                                                        armed: armed &&
                                                            i == activeIdx,
                                                        badge: (armed &&
                                                                i == activeIdx)
                                                            ? 'ACTIVE · TAP TO PAY'
                                                            : 'DETECTED',
                                                        interactive: false,
                                                      )
                                                    : ui_card.CardFace(
                                                        card: item.ui,
                                                        holder: holder,
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              if (cards.length > 1) ...[
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (var i = 0; i < cards.length; i++)
                                      AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 3),
                                        width: i == activeIdx ? 16 : 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: i == activeIdx
                                              ? T.teal
                                              : T.slate300,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 10),
                              Text(
                                armed
                                    ? '${activeCard.ui.name} Active'
                                    : 'Activate ${activeCard.ui.name}?',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(18, w: T.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                user.email.isNotEmpty
                                    ? '•••• $tail · ${_peso(user.balance)} · Slot #${user.activeAccountSlot + 1}'
                                    : 'Swipe card to switch · •••• $tail',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(12, color: T.inkMuted),
                              ),
                              if (_statusNote != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _statusNote!,
                                  textAlign: TextAlign.center,
                                  style: T.text(
                                    11.5,
                                    w: T.w600,
                                    color: _syncedToChip || armed
                                        ? T.tealPressed
                                        : T.inkSub,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              if (!armed)
                                Btn(
                                  width: double.infinity,
                                  onTap: () =>
                                      _activateSelectedCard(activeCard),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(LucideIcons.nfc, size: 17),
                                      const SizedBox(width: 8),
                                      Text('Activate Card'),
                                    ],
                                  ),
                                )
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: Btn.text(
                                        _syncingChip
                                            ? 'Hold card…'
                                            : (_syncedToChip
                                                ? 'Synced ✓'
                                                : 'Sync to Chip'),
                                        variant: BtnVariant.glass,
                                        disabled: _syncingChip,
                                        onTap: () =>
                                            _syncActiveToPhysicalChip(
                                                activeCard),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Btn.text(
                                        'Open Wallet',
                                        onTap: _openMainWallet,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
