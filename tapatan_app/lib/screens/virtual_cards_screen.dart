import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../providers/wallet_cards_provider.dart';
import '../services/card_wallet_protocol.dart';
import '../services/generational_features.dart';
import '../services/nfc_service.dart';
import '../ui/card_face.dart' as ui_card;
import '../ui/chip_wallet_sheet.dart';
import '../ui/motion.dart';
import '../ui/shipbits_icons.dart';
import '../ui/shipbits_ui.dart';
import '../ui/shipbits_wallet.dart';
import '../ui/tapat_card_3d.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/error_messages.dart';
import '../utils/lucide_icons.dart';

class VirtualCardsScreen extends ConsumerStatefulWidget {
  const VirtualCardsScreen({super.key});

  @override
  ConsumerState<VirtualCardsScreen> createState() => _VirtualCardsScreenState();
}

class _VirtualCardsScreenState extends ConsumerState<VirtualCardsScreen>
    with TickerProviderStateMixin {
  bool _flip = false;
  bool _xray = false;
  bool _spreadAll = false;
  bool _drawerOpen = false;
  bool _routingOpen = false;
  bool _syncing = false;
  String _syncStatus = '';
  final ValueNotifier<int> _tokenTick = ValueNotifier<int>(0);
  int _revealSecs = 0;
  Timer? _revealTimer;
  final Map<String, bool> _frozen = {};

  Timer? _tokenTimer;
  late final AnimationController _xrayTraceCtrl;
  late final AnimationController _xraySpreadCtrl;
  late final AnimationController _releaseCtrl;

  bool _inspecting = false;
  Map<String, dynamic>? _liveChipSnapshot;
  DateTime? _liveChipReadAt;
  WalletSyncAnim _syncAnim = WalletSyncAnim.idle;
  int _syncAnimNonce = 0;
  Timer? _syncResetTimer;

  @override
  void initState() {
    super.initState();
    _xrayTraceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _xraySpreadCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _releaseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..forward();
    _tokenTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) _tokenTick.value++;
    });
  }

  @override
  void dispose() {
    _syncResetTimer?.cancel();
    _tokenTimer?.cancel();
    _revealTimer?.cancel();
    _tokenTick.dispose();
    _xrayTraceCtrl.dispose();
    _xraySpreadCtrl.dispose();
    _releaseCtrl.dispose();
    super.dispose();
  }

  void _toggleRevealCardInfo() {
    _revealTimer?.cancel();
    if (_revealSecs > 0) {
      setState(() => _revealSecs = 0);
      return;
    }
    setState(() => _revealSecs = 10);
    _revealTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_revealSecs <= 1) {
        t.cancel();
        setState(() => _revealSecs = 0);
      } else {
        setState(() => _revealSecs--);
      }
    });
  }

  String _peso(double amount) {
    final abs = amount.abs().toStringAsFixed(0);
    final intPart = abs.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return '₱$intPart';
  }

  void _setXray(bool next) {
    if (next) {
      _xraySpreadCtrl.forward(from: 0);
      _xrayTraceCtrl.repeat();
    } else {
      _xraySpreadCtrl.reverse();
      _xrayTraceCtrl.stop();
    }
  }

  void _selectCard(List<ResolvedWalletCard> cards, int nextIdx, int currentIdx) {
    if (cards.isEmpty) return;
    final target = cards[nextIdx.clamp(0, cards.length - 1)];
    _setXray(false);
    _revealTimer?.cancel();
    ref.read(userProvider.notifier).setActiveCard(target.raw.id);
    setState(() {
      _flip = false;
      _xray = false;
      _revealSecs = 0;
    });
  }

  Future<void> _readLiveChipXray() async {
    if (_inspecting || _syncing) return;
    setState(() => _inspecting = true);
    showToast(context, 'Hold your smart card to read live chip content…');
    final result = await NfcService.inspectCardWallet();
    if (!mounted) return;
    setState(() => _inspecting = false);
    if (result['success'] == true) {
      setState(() {
        _liveChipSnapshot = result;
        _liveChipReadAt = DateTime.now();
      });
      HapticFeedback.mediumImpact();
      showToast(context, 'Live chip content refreshed');
    } else {
      HapticFeedback.heavyImpact();
      showToast(
        context,
        humanizeError(
          (result['error'] as String?) ?? 'Could not read card details.',
        ),
        isError: true,
      );
    }
  }

  Future<void> _inspectChipWallet() async {
    if (_inspecting || _syncing) return;
    setState(() => _inspecting = true);
    showToast(context, 'Hold your card to inspect chip wallet…');
    final result = await NfcService.inspectCardWallet();
    if (!mounted) return;
    setState(() => _inspecting = false);
    if (result['success'] == true) {
      setState(() {
        _liveChipSnapshot = result;
        _liveChipReadAt = DateTime.now();
      });
      await showChipWalletInspectorSheet(context, result);
    } else {
      showToast(
        context,
        humanizeError(
          (result['error'] as String?) ?? 'Could not read card details.',
        ),
        isError: true,
      );
    }
  }

  Future<void> _syncJcopCard() async {
    if (_syncing) return;
    _syncResetTimer?.cancel();
    final user = ref.read(userProvider);
    setState(() {
      _syncing = true;
      _spreadAll = false;
      _xray = false;
      _syncAnim = WalletSyncAnim.syncing;
      _syncStatus = 'Hold your smart card steady against the phone…';
    });

    final targetCardId =
        user.cardId.isNotEmpty ? user.cardId : NfcService.generateCardId();
    final result = await NfcService.writeCardIdentity(
      targetCardId,
      user.email,
      name: user.name,
      handle: user.displayHandle,
      balance: user.balance,
      accountSlot: user.activeAccountSlot,
      singleTapAutoLock: user.singleTapAutoLock,
    );
    if (!mounted) return;

    if (result['success'] == true) {
      final uid = (result['uid'] as String?) ?? '';
      ref.read(userProvider.notifier).updateJcopCardInfo(
            uid: uid.isNotEmpty ? uid : user.jcopCardUid,
            pinRetriesLeft: 5,
            lifecycleState: 'ENROLLED',
          );
      HapticFeedback.mediumImpact();
      setState(() {
        _syncing = false;
        _syncAnim = WalletSyncAnim.success;
        _syncAnimNonce++;
        _syncStatus =
            'Status synced to ${user.name.isNotEmpty ? user.name : 'Account'}';
      });
      showToast(context, 'Smart card status updated');
    } else {
      final err = humanizeError(
        (result['error'] as String?) ?? 'Could not sync card. Please try again.',
      );
      HapticFeedback.heavyImpact();
      setState(() {
        _syncing = false;
        _syncAnim = WalletSyncAnim.failed;
        _syncAnimNonce++;
        _syncStatus = err;
      });
      showToast(context, err, isError: true);
    }

    _syncResetTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted && !_syncing) {
        setState(() => _syncAnim = WalletSyncAnim.idle);
      }
    });
  }

  void _openAddCardSheet(UserState user) {
    showAppSheet(
      context,
      title: 'Add to wallet',
      tall: true,
      child: _AddCardStudio(
        defaultHolder: user.name.trim().isNotEmpty
            ? user.name.trim().toUpperCase()
            : 'TAPAT MEMBER',
        onAddCard: (card, meta) async {
          ref.read(userProvider.notifier).addVirtualCard(card);
          await ref.read(walletCardMetaProvider.notifier).saveMeta(card.id, meta);
          ref.read(userProvider.notifier).setActiveCard(card.id);
          if (mounted) {
            showToast(context, '${card.provider} added & set active');
          }
        },
      ),
    );
  }

  String _lifecycleLabel(String state) {
    switch (state) {
      case 'op_ready':
        return 'PERSONALIZED · READY';
      case 'secured':
        return 'PIN_SET · SECURED';
      case 'locked':
        return 'PIN_BLOCKED';
      case 'terminated':
        return 'TERMINATED';
      default:
        return 'READY';
    }
  }

  Color _lifecycleColor(String state) {
    switch (state) {
      case 'op_ready':
      case 'ENROLLED':
        return T.teal;
      case 'secured':
        return T.amber500;
      case 'locked':
      case 'terminated':
        return T.red500;
      default:
        return T.skyDeep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final cardMeta = ref.watch(walletCardMetaProvider);
    final leather = ref.watch(walletLeatherProvider);
    final genPrefs = ref.watch(generationalPrefsProvider);
    final cards = resolveWalletCards(user, cardMeta);
    final safeIdx = resolveActiveCardIndex(cards, user.activeCardId);
    final current = cards[safeIdx];
    final currentTail = current.ui.num.length >= 4
        ? current.ui.num.substring(current.ui.num.length - 4)
        : current.ui.num;
    final holder = user.name.trim().isNotEmpty
        ? user.name.trim().toUpperCase()
        : current.raw.holderName.trim().isNotEmpty &&
                current.raw.holderName.trim().toLowerCase() != 'richard'
            ? current.raw.holderName.trim().toUpperCase()
            : 'TAPAT MEMBER';
    final isFrozen = _frozen[current.ui.id] == true;
    final isActive =
        current.raw.id == user.activeCardId || (cards.length == 1 && current.isSyntheticPrimary);
    final uidText = user.jcopCardUid.isNotEmpty
        ? user.jcopCardUid
        : (user.cardId.isNotEmpty ? user.cardId : 'Not synced yet');
    final pocketPalette = walletPocketPaletteFor(
      leather,
      isDark: T.isDark,
      cardTuckedBehind: false,
    );

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          T.screenPad,
          10,
          T.screenPad,
          T.navBottomPad + MediaQuery.of(context).padding.bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ───────────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _spreadAll
                            ? 'All Cards Out (${cards.length})'
                            : current.tag,
                        style: T.text(12, w: T.w600, color: T.inkMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _spreadAll ? 'Your Wallet' : current.ui.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.text(22, w: T.w800, height: 1.15),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PressScale(
                      onTap: () {
                        setState(() => _spreadAll = !_spreadAll);
                        _releaseCtrl.forward(from: 0);
                      },
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: _spreadAll ? T.tealPale : T.card,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: T.pillShadow,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: Icon(
                                _spreadAll
                                    ? Icons.view_carousel_rounded
                                    : Icons.grid_view_rounded,
                                key: ValueKey(_spreadAll),
                                size: 15,
                                color: _spreadAll ? T.tealPressed : T.ink,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _spreadAll ? 'Focus' : 'Spread',
                              style: T.text(
                                11.5,
                                w: T.w700,
                                color: _spreadAll ? T.tealPressed : T.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _RoundDockBtn(
                      icon: LucideIcons.plus,
                      primary: true,
                      onTap: () => _openAddCardSheet(user),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (_spreadAll) ...[
              // ── Spread Mode: Multi-Column 2-Up Card Grid View ──────────
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cards.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.586,
                ),
                itemBuilder: (_, i) {
                  final card = cards[i];
                  final isSel = i == safeIdx;
                  return AnimatedBuilder(
                    animation: _releaseCtrl,
                    builder: (_, child) {
                      final st = (i * 0.08).clamp(0.0, 0.45);
                      final raw = ((_releaseCtrl.value - st) / (1.0 - st))
                          .clamp(0.0, 1.0);
                      final t = const Cubic(0.16, 1.0, 0.3, 1.0).transform(raw);
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, (1.0 - t) * (18.0 + i * 6.0)),
                          child: Transform.scale(
                            scale: 0.94 + 0.06 * t,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: PressScale(
                      scale: .97,
                      onTap: () {
                        setState(() => _spreadAll = false);
                        _selectCard(cards, i, safeIdx);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: isSel
                              ? Border.all(color: T.tealBright, width: 2.0)
                              : Border.all(color: T.surfaceBorder, width: 1.0),
                          boxShadow: isSel ? T.strongShadow : T.pillShadow,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16.5),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              FittedBox(
                                fit: BoxFit.contain,
                                child: SizedBox(
                                  width: 280,
                                  height: 176.5,
                                  child: card.ui.physical
                                      ? TapatCard3D(
                                          handle: user.displayHandle,
                                          holder: holder,
                                          cardNumber: card.ui.num,
                                          forgedPads: 6,
                                          litPads: 6,
                                          hardwareInteraction: user.cardArmed,
                                          nfcActive: user.cardArmed,
                                          armed: user.cardArmed,
                                          frozen: _frozen[card.ui.id] == true,
                                          interactive: false,
                                        )
                                      : ui_card.CardFace(
                                          card: card.ui,
                                          holder: holder,
                                          frozen: _frozen[card.ui.id] == true,
                                        ),
                                ),
                              ),
                              if (isSel)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: .52),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      'SELECTED',
                                      style: T.mono(8, w: T.w700, color: T.tealMint),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ] else ...[
              // ── Focus Mode: X-Ray Inspector OR Small Sleeve + Pulled-Out 3D Card ─
              if (_xray) ...[
                _buildXRayInspectionPanel(
                  user: user,
                  current: current,
                  uidText: uidText,
                ),
                const SizedBox(height: 14),
              ] else ...[
                ShipbitsWallet(
                  selectedIndex: safeIdx,
                  armed: user.cardArmed,
                  leather: leather,
                  showLeatherPicker: false,
                  singleCardHero: false,
                  animateFromHero: false,
                  enableTapToOpen: true,
                  cardPulledOut: true,
                  flipped: _flip,
                  syncAnim: _syncAnim,
                  syncAnimNonce: _syncAnimNonce,
                  selectedBackBuilder: (_) => _CardBackFace(
                    resolved: current,
                    uid: uidText,
                    holder: holder,
                    slotNumber: user.activeAccountSlot + 1,
                    tokenTick: _tokenTick,
                    onCopyUid: () {
                      Clipboard.setData(ClipboardData(text: uidText));
                      showToast(context, 'Hardware UID copied');
                    },
                  ),
                  onLeatherChanged: (f) =>
                      ref.read(walletLeatherProvider.notifier).setFinish(f),
                  onSelectCard: (nextIdx) =>
                      _selectCard(cards, nextIdx, safeIdx),
                  onTapSelected: () {
                    _setXray(false);
                    setState(() {
                      _xray = false;
                      _flip = !_flip;
                    });
                  },
                  cards: [
                    for (final c in cards)
                      ShipbitsWalletItem(
                        id: c.ui.id,
                        label: c.ui.name,
                        last4: c.ui.num.length >= 4
                            ? c.ui.num.substring(c.ui.num.length - 4)
                            : c.ui.num,
                        builder: (_) => c.ui.physical
                            ? TapatCard3D(
                                handle: user.displayHandle,
                                holder: holder,
                                cardNumber: c.ui.num,
                                forgedPads: 6,
                                litPads: 6,
                                hardwareInteraction:
                                    (_syncing || user.cardArmed) &&
                                        c.ui.id == current.ui.id,
                                nfcActive: (_syncing || user.cardArmed) &&
                                    c.ui.id == current.ui.id,
                                armed: user.cardArmed && c.ui.id == current.ui.id,
                                frozen: _frozen[c.ui.id] == true,
                                interactive: false,
                              )
                            : ui_card.CardFace(
                                card: c.ui,
                                holder: holder,
                                frozen: _frozen[c.ui.id] == true,
                              ),
                      ),
                  ],
                  pocketOverlay: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              current.ui.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.text(
                                15,
                                w: T.w800,
                                color: pocketPalette.primary,
                              ).copyWith(
                                letterSpacing: -0.3,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '•••• $currentTail · ${safeIdx + 1}/${cards.length}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.mono(
                                9,
                                w: T.w600,
                                color: pocketPalette.subtitle,
                              ).copyWith(letterSpacing: 0.4),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      PressScale(
                        scale: .90,
                        onTap: () => _openAddCardSheet(user),
                        child: SizedBox(
                          width: 30,
                          height: 30,
                          child: Center(
                            child: Icon(
                              LucideIcons.plus,
                              color: pocketPalette.primary,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ],

            // ── 4-Button Control Dock ────────────────────────────────────
            StaggerReveal(
              index: 1,
              placeholderHeight: 68,
              placeholderRadius: 26,
              child: Glass(
                radius: 26,
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    _DockAction(
                      icon: LucideIcons.rotateCw,
                      label: 'Flip 180°',
                      active: _flip,
                      onTap: () {
                        _setXray(false);
                        setState(() {
                          _spreadAll = false;
                          _xray = false;
                          _flip = !_flip;
                        });
                      },
                    ),
                    _DockAction(
                      icon: LucideIcons.layers,
                      monoIcon: MonoIconName.layers,
                      label: 'X-Ray',
                      active: _xray,
                      onTap: () {
                        final next = !_xray;
                        _setXray(next);
                        setState(() {
                          _spreadAll = false;
                          _flip = false;
                          _xray = next;
                        });
                      },
                    ),
                    _DockAction(
                      icon: LucideIcons.zap,
                      monoIcon: MonoIconName.touch,
                      label: _syncing ? 'Tap…' : 'Sync',
                      active: _syncing,
                      onTap: _syncJcopCard,
                    ),
                    _HoldFreezeDockAction(
                      frozen: isFrozen,
                      onToggleFreeze: () {
                        setState(() => _frozen[current.ui.id] = !isFrozen);
                        showToast(
                          context,
                          isFrozen
                              ? '${current.ui.name} unfrozen'
                              : '${current.ui.name} frozen',
                        );
                      },
                      onShortTap: () => showToast(
                        context,
                        isFrozen
                            ? 'Press & hold to unfreeze card'
                            : 'Press & hold to freeze card',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ── Telemetry / Card Info Drawer ─────────────────────────────
            StaggerReveal(
              index: 2,
              placeholderHeight: 96,
              placeholderRadius: 26,
              child: current.ui.physical
                  ? Glass(
                radius: 26,
                child: Column(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _drawerOpen = !_drawerOpen),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: T.tealBright,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Card status',
                                  style: T.text(14, w: T.w700),
                                ),
                              ],
                            ),
                            AnimatedRotation(
                              turns: _drawerOpen ? 0.5 : 0,
                              duration: const Duration(milliseconds: 180),
                              child: Icon(
                                LucideIcons.chevronDown,
                                size: 16,
                                color: T.inkSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ShipbitsSmoothAccordion(
                      expanded: _drawerOpen,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          children: [
                            _TelemetryRow(
                              k: 'Lifecycle State',
                              v: Text(
                                _lifecycleLabel(user.cardLifecycleState),
                                style: T.mono(
                                  12,
                                  color: _lifecycleColor(user.cardLifecycleState),
                                  w: T.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _TelemetryRow(
                              k: 'Hardware UID',
                              v: GestureDetector(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: uidText));
                                  showToast(context, 'Hardware UID copied');
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      uidText.length > 20
                                          ? '${uidText.substring(0, 20)}…'
                                          : uidText,
                                      style: T.mono(12),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      LucideIcons.copy,
                                      size: 14,
                                      color: T.teal,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _TelemetryRow(
                              k: 'Card Details',
                              v: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _toggleRevealCardInfo,
                                child: Text(
                                  _revealSecs > 0
                                      ? '${current.ui.num} · ${current.raw.expiry.isNotEmpty ? current.raw.expiry : "12/29"} · CVV ${current.raw.cvv.isNotEmpty ? current.raw.cvv : "882"} (${_revealSecs}s)'
                                      : 'Tap to reveal',
                                  textAlign: TextAlign.right,
                                  style: T.mono(11.5, color: T.teal, w: T.w600),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _TelemetryRow(
                              k: 'PIN Retries',
                              v: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var i = 0; i < 5; i++)
                                    Container(
                                      width: 16,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 4),
                                      decoration: BoxDecoration(
                                        color: (user.pinRetriesLeft < 0 ||
                                                i < user.pinRetriesLeft)
                                            ? (user.pinRetriesLeft == 0
                                                ? T.red500
                                                : T.tealBright)
                                            : T.trackBg,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  const SizedBox(width: 4),
                                  Text(
                                    user.pinRetriesLeft < 0
                                        ? '5/5'
                                        : '${user.pinRetriesLeft}/5',
                                    style: T.mono(12),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            _TelemetryRow(
                              k: 'Card Sync',
                              v: Text(
                                'Verified · Active',
                                style: T.mono(12, w: T.w700, color: T.teal),
                              ),
                            ),
                            if (_syncStatus.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Glass(
                                kind: GlassKind.tint,
                                radius: 14,
                                padding: const EdgeInsets.all(10),
                                child: Text(
                                  _syncStatus,
                                  textAlign: TextAlign.center,
                                  style: T.text(11.5, w: T.w600, color: T.ink),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            _TelemetryRow(
                              k: 'Chip Wallet Sync',
                              v: Text(
                                'Synced · ${user.displayHandle} · Seq #${user.lastCardWalletSeq}',
                                style: T.mono(12, color: T.teal, w: T.w600),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Btn(
                              variant: BtnVariant.glass,
                              width: double.infinity,
                              onTap: _syncing ? null : _syncJcopCard,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.nfc,
                                    size: 16,
                                    color: T.skyText,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _syncing
                                        ? 'Hold JCOP4 Card Against Phone…'
                                        : 'Tap to Verify & Sync Card',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Btn(
                              variant: BtnVariant.glass,
                              width: double.infinity,
                              onTap: (_syncing || _inspecting)
                                  ? null
                                  : _inspectChipWallet,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.cpu,
                                    size: 16,
                                    color: T.teal,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _inspecting
                                        ? 'Reading JCOP4 Chip Wallet…'
                                        : 'Inspect Chip Wallet',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Glass(
                radius: 26,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _TelemetryRow(
                      k: 'Type',
                      v: Text(
                        current.ui.kind == 'pass'
                            ? ((current.ui.format ?? 'qr') == 'qr'
                                ? 'QR pass'
                                : 'Barcode pass')
                            : current.ui.kind == 'bank'
                                ? 'Bank / ATM account'
                                : current.ui.network,
                        style: T.text(12.5, w: T.w600),
                      ),
                    ),
                    if (current.ui.kind == 'bank' && current.acct != null) ...[
                      const SizedBox(height: 10),
                      _TelemetryRow(
                        k: 'Account',
                        v: Text(
                          '•••• ${current.acct!.length >= 4 ? current.acct!.substring(current.acct!.length - 4) : current.acct}',
                          style: T.mono(12),
                        ),
                      ),
                    ],
                    if (current.ui.kind == 'virtual') ...[
                      const SizedBox(height: 10),
                      _TelemetryRow(
                        k: 'Spending limit',
                        v: Text(_peso(current.limit), style: T.text(12.5, w: T.w600)),
                      ),
                    ],
                    if (current.role != 'personal') ...[
                      const SizedBox(height: 10),
                      _TelemetryRow(
                        k: 'Card Role',
                        v: Text(
                          current.role.toUpperCase(),
                          style: T.mono(11.5, w: T.w700, color: T.skyDeep),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _TelemetryRow(
                        k: 'Schedule',
                        v: Text(
                          current.scheduleWindow,
                          style: T.text(12, w: T.w600),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _TelemetryRow(
                        k: 'Allowed Categories',
                        v: Text(
                          current.allowedCategories.isEmpty
                              ? 'All categories'
                              : current.allowedCategories.join(', '),
                          textAlign: TextAlign.right,
                          style: T.text(11.5, w: T.w600, color: T.inkSub),
                        ),
                      ),
                    ],
                    if (current.ui.kind != 'pass') ...[
                      const SizedBox(height: 10),
                      _TelemetryRow(
                        k: 'Card Details',
                        v: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _toggleRevealCardInfo,
                          child: Text(
                            _revealSecs > 0
                                ? '${current.ui.num} · ${current.raw.expiry.isNotEmpty ? current.raw.expiry : "12/29"} · CVV ${current.raw.cvv.isNotEmpty ? current.raw.cvv : "428"} (${_revealSecs}s)'
                                : 'Tap to reveal',
                            textAlign: TextAlign.right,
                            style: T.mono(11.5, color: T.teal, w: T.w600),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _TelemetryRow(
                      k: 'Status',
                      v: Text(
                        isFrozen ? 'Frozen' : (isActive ? 'Active · Primary' : 'Ready'),
                        style: T.text(
                          12.5,
                          w: T.w700,
                          color: isFrozen ? T.skyDeep : T.teal,
                        ),
                      ),
                    ),
                    if (!current.isSyntheticPrimary) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          if (!isActive)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Btn.text(
                                  'Set Active',
                                  variant: BtnVariant.glass,
                                  onTap: () {
                                    ref
                                        .read(userProvider.notifier)
                                        .setActiveCard(current.raw.id);
                                    showToast(
                                      context,
                                      '${current.ui.name} set as active card',
                                    );
                                  },
                                ),
                              ),
                            ),
                          Expanded(
                            child: Btn(
                              variant: BtnVariant.danger,
                              onTap: () async {
                                final id = current.raw.id;
                                final name = current.ui.name;
                                ref.read(userProvider.notifier).deleteCard(id);
                                await ref
                                    .read(walletCardMetaProvider.notifier)
                                    .removeMeta(id);
                                if (!context.mounted) return;
                                setState(() {
                                  _flip = false;
                                });
                                showToast(context, '$name removed');
                              },
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.trash2, size: 15),
                                  SizedBox(width: 6),
                                  Text('Delete Card'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // ── Smart Category Auto-Routing Accordion ────────────────────
            StaggerReveal(
              index: 3,
              placeholderHeight: 120,
              placeholderRadius: 26,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Glass(
                    radius: 26,
                    child: Column(
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () =>
                              setState(() => _routingOpen = !_routingOpen),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      ShipbitsMonoIcon(
                                        name: MonoIconName.compass,
                                        size: 17,
                                        active: true,
                                        primaryColor: T.skyDeep,
                                        accentColor: T.tealMint,
                                      ),
                                      const SizedBox(width: 9),
                                      Flexible(
                                        child: Text(
                                          'Smart Auto-Routing',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: T.text(14, w: T.w700),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Badge2('Fallback On', color: T.teal),
                                const SizedBox(width: 8),
                                AnimatedRotation(
                                  turns: _routingOpen ? 0.5 : 0,
                                  duration: const Duration(milliseconds: 180),
                                  child: Icon(
                                    LucideIcons.chevronDown,
                                    size: 16,
                                    color: T.inkSubtle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ShipbitsSmoothAccordion(
                          expanded: _routingOpen,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Tap any category to cycle its preferred payment card. Frozen or capped cards auto-fallback cleanly.',
                                  style: T.text(11.5,
                                      color: T.inkMuted, height: 1.35),
                                ),
                                const SizedBox(height: 10),
                                for (final rule in genPrefs.effectiveRoutingRules)
                                  Builder(builder: (_) {
                                    final matched = cards
                                        .where((c) =>
                                            c.raw.id == rule.preferredCardId)
                                        .toList();
                                    final targetCard = matched.isNotEmpty
                                        ? matched.first
                                        : cards.first;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () async {
                                        if (cards.isEmpty) return;
                                        final curIdx = cards.indexWhere((c) =>
                                            c.raw.id == targetCard.raw.id);
                                        final nextCard = cards[
                                            ((curIdx < 0 ? 0 : curIdx) + 1) %
                                                cards.length];
                                        await ref
                                            .read(generationalPrefsProvider
                                                .notifier)
                                            .setRoutingRule(
                                                rule.category, nextCard.raw.id);
                                        if (context.mounted) {
                                          showToast(
                                            context,
                                            '${rule.category} -> ${nextCard.ui.name}',
                                          );
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8, horizontal: 4),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                rule.category,
                                                style: T.text(12.5, w: T.w700),
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: T.skyPale,
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                targetCard.ui.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: T.text(11,
                                                    w: T.w700,
                                                    color: T.skyText),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── Add Card or Pass Button ──────────────────────────────────
                  Btn(
                    width: double.infinity,
                    onTap: () => _openAddCardSheet(user),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.plus, size: 18),
                        SizedBox(width: 8),
                        Text('Add Card or Pass'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _pesoExact(double amount) {
    final abs = amount.abs().toStringAsFixed(2);
    final parts = abs.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return '${amount < 0 ? '-' : ''}₱$intPart.${parts[1]}';
  }

  Widget _buildXRayInspectionPanel({
    required UserState user,
    required ResolvedWalletCard current,
    required String uidText,
  }) {
    final liveRecord = _liveChipSnapshot?['record'] as CardWalletRecord?;
    final liveHw = _liveChipSnapshot?['hardwareTelemetry'] as Map<String, dynamic>?;
    final liveUid = (_liveChipSnapshot?['uid'] as String?) ?? uidText;
    final isPhysical = current.ui.physical;
    final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    final codedCardId = liveRecord?.cardId.isNotEmpty == true
        ? liveRecord!.cardId
        : (user.cardId.isNotEmpty ? user.cardId : 'Not coded yet');
    final codedHandle = liveRecord?.displayHandle.isNotEmpty == true
        ? liveRecord!.displayHandle
        : user.displayHandle;
    final codedSlot = (liveRecord?.accountSlot ?? user.activeAccountSlot) + 1;
    final codedBalance = liveRecord != null && !liveRecord.isLegacy
        ? liveRecord.balance
        : (user.cardSyncedBalance ?? user.balance);
    final codedSeq = liveRecord != null && !liveRecord.isLegacy
        ? liveRecord.walletSeq
        : user.lastCardWalletSeq;
    final autoLock = liveRecord != null && !liveRecord.isLegacy
        ? liveRecord.singleTapAutoLock
        : user.singleTapAutoLock;
    final codedStatus = liveRecord != null
        ? liveRecord.status.label
        : (user.cardRevoked
            ? 'REVOKED'
            : (user.cardArmed ? 'ACTIVE' : 'IDLE'));
    final voucher = liveRecord?.voucher ??
        (user.escrowedVouchers.isNotEmpty ? null : null);
    final localEscrowCount = user.escrowedVouchers.length;
    final voucherText = voucher != null
        ? '${voucher.tptxId} · ${_pesoExact(voucher.amount)}'
        : (localEscrowCount > 0
            ? '${user.escrowedVouchers.first.tptxId} · ${_pesoExact(user.escrowedVouchers.first.amount)}'
            : 'None loaded');
    final pinTriesVal = (liveHw?['pinTries'] as num?)?.toInt() ??
        (user.pinRetriesLeft < 0 ? 5 : user.pinRetriesLeft);
    final codedWindowSecs = liveRecord != null && !liveRecord.isLegacy
        ? (liveRecord.activeUntilEpoch - nowEpoch).clamp(0, 86400)
        : (user.cardArmed && user.cardActiveUntilEpoch > 0
            ? (user.cardActiveUntilEpoch - nowEpoch).clamp(0, 300)
            : 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: isPhysical ? 236 : 196,
          child: Stack(
            alignment: Alignment.center,
            children: [
              GestureDetector(
                key: ValueKey('xray-${current.ui.id}'),
                onDoubleTap: () {
                  _setXray(false);
                  setState(() => _xray = false);
                },
                child: Center(
                  child: SizedBox(
                    width: 256,
                    child: isPhysical
                        ? _XRayExplodedCard(
                            spreadAnim: _xraySpreadCtrl,
                            traceAnim: _xrayTraceCtrl,
                            pinRetriesLeft: pinTriesVal,
                            armed: user.cardArmed ||
                                (liveRecord?.isActiveNow(nowEpoch) == true),
                          )
                        : Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: T.card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: T.skyBorder),
                              boxShadow: T.strongShadow,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'CODED CARD BLUEPRINT',
                                  style: T.mono(9, w: T.w700, color: T.skyDeep),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  current.ui.name,
                                  style: T.text(16, w: T.w800),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${current.tag} · ${current.ui.num}',
                                  style: T.mono(10.5, color: T.inkSub),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Glass(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(LucideIcons.cpu, size: 15, color: T.teal),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Coded Card Content',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.text(13.5, w: T.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Badge2(
                    _liveChipReadAt != null ? 'LIVE CHIP READ' : 'CODED STATE',
                    color: _liveChipReadAt != null ? T.teal : T.skyDeep,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (isPhysical) ...[
                _TelemetryRow(
                  k: 'Card ID',
                  v: Text(codedCardId, style: T.mono(11, w: T.w700)),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Hardware UID',
                  v: Text(
                    liveUid.length > 22
                        ? '${liveUid.substring(0, 22)}…'
                        : liveUid,
                    style: T.mono(11),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Bound Account',
                  v: Text(
                    '$codedHandle · Slot #$codedSlot',
                    style: T.mono(11, w: T.w700, color: T.teal),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Coded Status',
                  v: Text(
                    codedWindowSecs > 0
                        ? '$codedStatus (${codedWindowSecs}s)'
                        : codedStatus,
                    style: T.mono(
                      11,
                      w: T.w700,
                      color: codedStatus == 'ACTIVE' ? T.teal : T.skyText,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Coded Balance & Seq',
                  v: Text(
                    '${_pesoExact(codedBalance)} · Seq #$codedSeq',
                    style: T.mono(11, w: T.w700),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Tap Policy',
                  v: Text(
                    autoLock ? 'Single-Tap Auto-Lock' : '5-min Active Window',
                    style: T.mono(11),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Offline Voucher',
                  v: Text(
                    voucherText,
                    textAlign: TextAlign.right,
                    style: T.mono(11, color: T.tealPressed, w: T.w600),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Applet & Format',
                  v: Text(
                    liveRecord?.isLegacy == true
                        ? 'v1 JSON · F07461706174616E0101'
                        : 'TCW2 v2 · F07461706174616E0101',
                    textAlign: TextAlign.right,
                    style: T.mono(10.5),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'PIN Tries & Auth',
                  v: Text(
                    liveRecord != null && !liveRecord.isLegacy
                        ? '$pinTriesVal/5 · ${liveRecord.posTagValid ? 'POS MAC OK' : 'MAC INVALID'}'
                        : '$pinTriesVal/5 remaining',
                    style: T.mono(11),
                  ),
                ),
                const SizedBox(height: 12),
                Btn.text(
                  _inspecting ? 'Hold Card Against Phone…' : 'Read Live Chip',
                  variant: BtnVariant.glass,
                  disabled: _inspecting || _syncing,
                  onTap: _readLiveChipXray,
                ),
              ] else ...[
                _TelemetryRow(
                  k: 'Card Type',
                  v: Text(current.tag, style: T.mono(11, w: T.w700)),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Coded Number',
                  v: Text(current.ui.num, style: T.mono(11)),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Role & Schedule',
                  v: Text(
                    '${current.role.toUpperCase()} · ${current.scheduleWindow}',
                    style: T.mono(11, color: T.skyText),
                  ),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Spending Cap',
                  v: Text(_peso(current.limit), style: T.mono(11, w: T.w700)),
                ),
                const SizedBox(height: 8),
                _TelemetryRow(
                  k: 'Allowed Categories',
                  v: Text(
                    current.allowedCategories.isEmpty
                        ? 'All categories'
                        : current.allowedCategories.join(', '),
                    textAlign: TextAlign.right,
                    style: T.text(11, w: T.w600),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ── Small Controls ──────────────────────────────────────────────────────────

class _RoundDockBtn extends StatelessWidget {
  final IconData icon;
  final bool primary;
  final VoidCallback onTap;
  const _RoundDockBtn({
    required this.icon,
    this.primary = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressScale(
      scale: .92,
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: primary ? T.btnLiquidGradient : null,
          color: primary ? null : T.card,
          border: primary ? null : Border.all(color: T.surfaceBorder),
          boxShadow: T.pillShadow,
        ),
        child: Icon(icon, size: 16, color: primary ? Colors.white : T.ink),
      ),
    );
  }
}

class _DockAction extends StatelessWidget {
  final IconData icon;
  final MonoIconName? monoIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _DockAction({
    required this.icon,
    this.monoIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PressScale(
        scale: .92,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? T.tealPale : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (monoIcon != null)
                ShipbitsMonoIcon(
                  name: monoIcon!,
                  size: 18,
                  active: active,
                  primaryColor: active ? T.tealPressed : T.inkSub,
                  accentColor: active ? T.tealMint : T.inkSubtle,
                )
              else
                Icon(
                  icon,
                  size: 18,
                  color: active ? T.tealPressed : T.inkSub,
                ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.text(
                  10.5,
                  w: T.w700,
                  color: active ? T.tealPressed : T.inkSub,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HoldFreezeDockAction extends StatefulWidget {
  final bool frozen;
  final VoidCallback onToggleFreeze;
  final VoidCallback onShortTap;

  const _HoldFreezeDockAction({
    required this.frozen,
    required this.onToggleFreeze,
    required this.onShortTap,
  });

  @override
  State<_HoldFreezeDockAction> createState() => _HoldFreezeDockActionState();
}

class _HoldFreezeDockActionState extends State<_HoldFreezeDockAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _holding = false;
  bool _confirmed = false;
  DateTime? _downAt;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed && !_confirmed && _holding) {
          _confirmed = true;
          setState(() => _holding = false);
          HapticFeedback.mediumImpact();
          widget.onToggleFreeze();
        }
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _begin() {
    if (_holding) return;
    _confirmed = false;
    _downAt = DateTime.now();
    setState(() => _holding = true);
    _ctrl.forward(from: 0);
  }

  void _end({required bool cancel}) {
    if (!_holding && !_ctrl.isAnimating) return;
    final elapsed = _downAt != null
        ? DateTime.now().difference(_downAt!).inMilliseconds
        : 650;
    _ctrl.reset();
    final wasHolding = _holding;
    setState(() => _holding = false);
    if (!cancel && wasHolding && !_confirmed && elapsed < 220) {
      widget.onShortTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.frozen ? T.tealPressed : T.inkSub;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _begin(),
        onTapUp: (_) => _end(cancel: false),
        onTapCancel: () => _end(cancel: true),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: widget.frozen ? T.tealPale : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _ctrl,
                    builder: (_, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _holding ? _ctrl.value : 0.0,
                        heightFactor: 1.0,
                        child: ColoredBox(color: T.op(T.sky, .18)),
                      ),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ShipbitsMonoIcon(
                      name: MonoIconName.lock,
                      size: 18,
                      active: widget.frozen,
                      primaryColor: fg,
                      accentColor: widget.frozen ? T.tealMint : T.inkSubtle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.frozen ? 'Hold · Unfreeze' : 'Hold · Freeze',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.text(10, w: T.w700, color: fg),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TelemetryRow extends StatelessWidget {
  final String k;
  final Widget v;
  const _TelemetryRow({required this.k, required this.v});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: T.text(12, color: T.inkSubtle)),
        const SizedBox(width: 12),
        Flexible(child: v),
      ],
    );
  }
}

// ── Back Card Face (1:1 CardsScreen.tsx) ────────────────────────────────────

class _CardBackFace extends StatefulWidget {
  final ResolvedWalletCard resolved;
  final String uid;
  final String holder;
  final int slotNumber;
  final ValueListenable<int> tokenTick;
  final VoidCallback onCopyUid;

  const _CardBackFace({
    required this.resolved,
    required this.uid,
    required this.holder,
    required this.slotNumber,
    required this.tokenTick,
    required this.onCopyUid,
  });

  @override
  State<_CardBackFace> createState() => _CardBackFaceState();
}

class _CardBackFaceState extends State<_CardBackFace> {
  int _cvvSecs = 0;
  Timer? _cvvTimer;
  DateTime _lastToggle = DateTime.fromMillisecondsSinceEpoch(0);
  Offset _tapDown = Offset.zero;

  @override
  void dispose() {
    _cvvTimer?.cancel();
    super.dispose();
  }

  void _revealCvv() {
    final now = DateTime.now();
    if (now.difference(_lastToggle).inMilliseconds < 180) return;
    _lastToggle = now;
    _cvvTimer?.cancel();
    if (_cvvSecs > 0) {
      setState(() => _cvvSecs = 0);
      return;
    }
    setState(() => _cvvSecs = 10);
    _cvvTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cvvSecs <= 1) {
        t.cancel();
        setState(() => _cvvSecs = 0);
      } else {
        setState(() => _cvvSecs--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.resolved.ui;
    final m = ui_card.kMaterials[c.material] ?? ui_card.kMaterials['obsidian']!;

    if (c.kind == 'pass') {
      final isQr = (c.format ?? 'qr') == 'qr';
      return AspectRatio(
        aspectRatio: ui_card.kCardAspect,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(T.rCard),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: isQr ? 96 : 184,
                height: isQr ? 96 : 62,
                child: ui_card.CodeMark(qr: isQr, value: c.code ?? c.num),
              ),
              const SizedBox(height: 6),
              Text(
                c.code ?? c.num,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.mono(10.5, color: T.slate900),
              ),
              Text(
                'Show at the scanner',
                style: T.text(9, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      );
    }

    if (c.kind == 'bank') {
      final acctTail = (widget.resolved.acct ?? widget.resolved.raw.cardNumber)
          .replaceAll(RegExp(r'\s+'), '');
      final last4 = acctTail.length >= 4
          ? acctTail.substring(acctTail.length - 4)
          : acctTail;
      return AspectRatio(
        aspectRatio: ui_card.kCardAspect,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(T.rCard),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: m.base),
              for (final g in m.layers.reversed)
                DecoratedBox(decoration: BoxDecoration(gradient: g)),
              ColoredBox(color: T.blk(.45)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BANK', style: T.mono(8, color: T.white(.55))),
                    Text(c.bank ?? c.name,
                        style: T.mono(11, color: Colors.white)),
                    const SizedBox(height: 8),
                    Text('ACCOUNT NO.', style: T.mono(8, color: T.white(.55))),
                    GestureDetector(
                      onTap: _revealCvv,
                      child: Text(
                        _cvvSecs > 0
                            ? (widget.resolved.acct ?? widget.resolved.raw.cardNumber)
                            : '•••• •••• $last4',
                        style: T.mono(11, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('EXPIRES', style: T.mono(8, color: T.white(.55))),
                            Text(
                              widget.resolved.raw.expiry.isNotEmpty
                                  ? widget.resolved.raw.expiry
                                  : '12/28',
                              style: T.mono(11, color: Colors.white),
                            ),
                          ],
                        ),
                        const SizedBox(width: 24),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('CVV', style: T.mono(8, color: T.white(.5))),
                            Listener(
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (e) => _tapDown = e.position,
                              onPointerUp: (e) {
                                if ((e.position - _tapDown).distance < 24) {
                                  _revealCvv();
                                }
                              },
                              child: Text(
                                _cvvSecs > 0
                                    ? (widget.resolved.raw.cvv.isNotEmpty
                                        ? widget.resolved.raw.cvv
                                        : '428')
                                    : '•••  tap',
                                style: T.mono(11, color: T.teal),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      'Secured by Tapatan · tap to flip',
                      style: T.text(9, color: T.white(.65)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final cvvValue = widget.resolved.raw.cvv.isNotEmpty
        ? widget.resolved.raw.cvv
        : '882';
    final expValue = widget.resolved.raw.expiry.isNotEmpty
        ? widget.resolved.raw.expiry
        : '12/29';
    final fullNumber = widget.resolved.raw.cardNumber.isNotEmpty
        ? widget.resolved.raw.cardNumber
        : widget.resolved.ui.num;

    return AspectRatio(
      aspectRatio: ui_card.kCardAspect,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(T.rCard),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: m.base),
            for (final g in m.layers.reversed)
              DecoratedBox(decoration: BoxDecoration(gradient: g)),
            ColoredBox(color: T.blk(.48)),
            Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  height: 26,
                  color: T.blk(.84),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          widget.holder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.mono(
                            8,
                            w: T.w700,
                            color: T.white(.75),
                            ls: 0.7,
                          ),
                        ),
                      ),
                      Text(
                        'SLOT #${widget.slotNumber}',
                        style: T.mono(
                          8,
                          w: T.w700,
                          color: T.tealLight,
                          ls: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CARD NUMBER',
                                style: T.mono(7, color: T.white(.55)),
                              ),
                              GestureDetector(
                                onTap: () {
                                  Clipboard.setData(
                                    ClipboardData(text: fullNumber),
                                  );
                                  showToast(context, 'Card number copied');
                                },
                                child: Text(
                                  fullNumber,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.mono(
                                    9.5,
                                    w: T.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Listener(
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (e) => _tapDown = e.position,
                                onPointerUp: (e) {
                                  if ((e.position - _tapDown).distance < 24) {
                                    _revealCvv();
                                  }
                                },
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _revealCvv,
                                  child: Container(
                                    height: 28,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: .94),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _cvvSecs > 0
                                                ? 'EXP $expValue · CVV $cvvValue'
                                                : 'EXP $expValue · Tap CVV',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: T.mono(9, color: T.slate900),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _cvvSecs > 0 ? '${_cvvSecs}s' : '•••',
                                          style: T.mono(
                                            9.5,
                                            w: T.w700,
                                            color: T.teal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                c.physical ? 'HARDWARE UID' : 'CARD NETWORK',
                                style: T.mono(7, color: T.white(.5)),
                              ),
                              GestureDetector(
                                onTap: widget.onCopyUid,
                                child: Text(
                                  c.physical
                                      ? (widget.uid.length > 20
                                          ? '${widget.uid.substring(0, 20)}…'
                                          : widget.uid)
                                      : '${c.network} · ${widget.resolved.tag}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.mono(8.5, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ValueListenableBuilder<int>(
                          valueListenable: widget.tokenTick,
                          builder: (_, tick, _) {
                            final macHex = (0x8F2A + tick)
                                .toRadixString(16)
                                .toUpperCase();
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: CustomPaint(
                                    painter: _DynamicQrPainter(tick),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'TM•$macHex',
                                  style: T.mono(7, color: T.white(.65)),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DynamicQrPainter extends CustomPainter {
  final int tick;
  _DynamicQrPainter(this.tick);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = T.slate900;
    const cols = 7;
    const gap = 1.0;
    final cell = (size.width - gap * (cols - 1)) / cols;
    for (var i = 0; i < 49; i++) {
      final on = ((i * 7 + tick * 13 + (i % 5) * tick) % 3) == 0;
      if (!on) continue;
      final r = i ~/ cols;
      final c = i % cols;
      canvas.drawRect(
        Rect.fromLTWH(c * (cell + gap), r * (cell + gap), cell, cell),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_DynamicQrPainter old) => old.tick != tick;
}

// ── 3-Layer X-Ray Hardware Inspection View ──────────────────────────────────

class _XRayExplodedCard extends StatelessWidget {
  final AnimationController spreadAnim;
  final AnimationController traceAnim;
  final int pinRetriesLeft;
  final bool armed;

  const _XRayExplodedCard({
    required this.spreadAnim,
    required this.traceAnim,
    required this.pinRetriesLeft,
    required this.armed,
  });

  Widget _angledLayer(double dy, double spreadT, Widget child) {
    final tilt = 0.46 * spreadT;
    final m = Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateX(tilt);
    return Transform.translate(
      offset: Offset(0, dy * spreadT),
      child: Transform(
        alignment: Alignment.center,
        transform: m,
        child: AspectRatio(
          aspectRatio: ui_card.kCardAspect,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: spreadAnim,
      builder: (_, _) {
        final t = const Cubic(0.22, 1.0, 0.36, 1.0).transform(spreadAnim.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            // Bottom Layer: Silicon Die
            _angledLayer(
              34,
              t,
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xEA0B1828),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: T.op(T.teal, .4)),
                  boxShadow: T.strongShadow,
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 126,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: T.op(T.tealBright, .16),
                    border: Border.all(color: T.tealMint),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('NXP J3R150 DIE',
                          style: T.mono(9, w: T.w700, color: Colors.white)),
                      Text(
                        'Secure Element',
                        style: T.mono(8, color: T.tealLight),
                      ),
                      Text('EEPROM ● OK', style: T.mono(8, color: T.tealLight)),
                      Text(
                        'PIN ${pinRetriesLeft < 0 ? 5 : pinRetriesLeft}/5 tries',
                        style: T.mono(8, color: T.tealLight),
                      ),
                      Text(
                        'Session: ${armed ? 'armed' : 'idle'}',
                        style: T.mono(8, color: T.tealLight),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Middle Layer: ISO 14443-4 Coil + Animated Trace
            _angledLayer(
              0,
              t,
              Container(
                decoration: BoxDecoration(
                  color: T.op(T.teal, .10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: T.op(T.tealBright, .5)),
                ),
                padding: const EdgeInsets.all(8),
                child: AnimatedBuilder(
                  animation: traceAnim,
                  builder: (_, _) => CustomPaint(
                    painter: _AntennaPainter(traceAnim.value),
                  ),
                ),
              ),
            ),

            // Top Layer: Frosted Sky Polycarbonate Shell + Hologram
            _angledLayer(
              -34,
              t,
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [T.white(.76), T.op(T.skyPale, .38)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: T.skyBorder),
                  boxShadow: T.glassShadow,
                ),
                padding: const EdgeInsets.all(12),
                alignment: Alignment.topLeft,
                child: Text(
                  'tap@tan · polycarbonate + hologram',
                  style: T.text(11, w: T.w800, color: T.ink),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AntennaPainter extends CustomPainter {
  final double progress;
  _AntennaPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final coil = Paint()
      ..color = T.sky
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (var i = 0; i < 4; i++) {
      final inset = 4.0 + i * 7.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            inset,
            inset,
            size.width - inset * 2,
            size.height - inset * 2,
          ),
          const Radius.circular(8),
        ),
        coil,
      );
    }

    // Traveling teal APDU packet pulse around outermost loop
    final outer = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(4, 4, size.width - 8, size.height - 8),
          const Radius.circular(8),
        ),
      );
    for (final metric in outer.computeMetrics()) {
      final start = progress * metric.length;
      final seg = metric.length * 0.14;
      final end = start + seg;
      final pulsePaint = Paint()
        ..color = T.tealBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;

      if (end <= metric.length) {
        canvas.drawPath(metric.extractPath(start, end), pulsePaint);
      } else {
        canvas.drawPath(metric.extractPath(start, metric.length), pulsePaint);
        canvas.drawPath(metric.extractPath(0, end - metric.length), pulsePaint);
      }
    }
  }

  @override
  bool shouldRepaint(_AntennaPainter old) => old.progress != progress;
}

// ── 4-Step Add Card Studio Sheet (1:1 AddCard.tsx) ──────────────────────────

class _AddCardStudio extends StatefulWidget {
  final String defaultHolder;
  final Future<void> Function(CardData card, WalletCardMeta meta) onAddCard;

  const _AddCardStudio({
    required this.defaultHolder,
    required this.onAddCard,
  });

  @override
  State<_AddCardStudio> createState() => _AddCardStudioState();
}

class _AddCardStudioState extends State<_AddCardStudio> {
  int _step = 0; // 0 type, 1 details, 2 review, 3 done
  String _kind = 'bank'; // bank | virtual | allowance | qr | barcode
  String _material = 'cyber';
  String _network = 'Visa Tokenized';
  String _role = 'allowance';
  String _scheduleWindow = 'Always';
  final Set<String> _allowedCategories = {
    'Commute & Transit',
    'Food & Sar-E',
  };
  double _limit = 3000;

  late final _nameCtrl = TextEditingController();
  late final _codeCtrl = TextEditingController();
  late final _bankCtrl = TextEditingController();
  late final _acctCtrl = TextEditingController();
  late final _numCtrl = TextEditingController();
  late final _expCtrl = TextEditingController();
  late final _cvvCtrl = TextEditingController();
  late final _pinCtrl = TextEditingController();
  late final _holderCtrl = TextEditingController(text: widget.defaultHolder);

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _bankCtrl.dispose();
    _acctCtrl.dispose();
    _numCtrl.dispose();
    _expCtrl.dispose();
    _cvvCtrl.dispose();
    _pinCtrl.dispose();
    _holderCtrl.dispose();
    super.dispose();
  }

  bool get _isPass => _kind == 'qr' || _kind == 'barcode';

  bool get _isValid {
    if (_kind == 'bank') {
      final digits = _numCtrl.text.replaceAll(RegExp(r'\D'), '');
      final expOk = RegExp(r'^\d\d/\d\d$').hasMatch(_expCtrl.text.trim());
      return _bankCtrl.text.trim().isNotEmpty &&
          _acctCtrl.text.trim().length >= 8 &&
          digits.length == 16 &&
          expOk &&
          _cvvCtrl.text.trim().length >= 3 &&
          _pinCtrl.text.trim().length == 4 &&
          _holderCtrl.text.trim().isNotEmpty;
    }
    if (_isPass) {
      return _nameCtrl.text.trim().isNotEmpty && _codeCtrl.text.trim().length >= 4;
    }
    return _nameCtrl.text.trim().isNotEmpty && _holderCtrl.text.trim().isNotEmpty;
  }

  ui_card.CardData get _previewCard {
    final digits = _numCtrl.text.replaceAll(RegExp(r'\D'), '');
    final last4 = digits.length >= 4 ? digits.substring(digits.length - 4) : '0000';
    final prefix4 = digits.length >= 4 ? digits.substring(0, 4) : '0000';

    if (_isPass) {
      return ui_card.CardData(
        id: 'preview',
        name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'New pass',
        material: 'cyber',
        network: '',
        num: _codeCtrl.text.trim(),
        kind: 'pass',
        format: _kind,
        code: _codeCtrl.text.trim().isNotEmpty ? _codeCtrl.text.trim() : '000000',
      );
    }
    if (_kind == 'bank') {
      return ui_card.CardData(
        id: 'preview',
        name: _bankCtrl.text.trim().isNotEmpty ? '${_bankCtrl.text.trim()} ATM' : 'Bank card',
        material: 'indigo',
        network: 'Debit',
        num: '$prefix4 •••• •••• $last4',
        kind: 'bank',
        bank: _bankCtrl.text.trim(),
      );
    }
    if (_kind == 'allowance') {
      return ui_card.CardData(
        id: 'preview',
        name: _nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text.trim()
            : 'Smart Rule Card',
        material: _material,
        network: _network,
        num: '4000 •••• •••• 0000',
        kind: 'virtual',
      );
    }
    return ui_card.CardData(
      id: 'preview',
      name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Virtual card',
      material: _material,
      network: _network,
      num: '4000 •••• •••• 0000',
      kind: 'virtual',
    );
  }

  List<(String, String)> get _reviewRows {
    final digits = _numCtrl.text.replaceAll(RegExp(r'\D'), '');
    final last4 = digits.length >= 4 ? digits.substring(digits.length - 4) : '0000';
    final acct = _acctCtrl.text.trim();
    final acctLast4 = acct.length >= 4 ? acct.substring(acct.length - 4) : acct;

    if (_isPass) {
      return [
        ('Type', _kind == 'qr' ? 'QR pass' : 'Barcode pass'),
        ('Name', _nameCtrl.text.trim()),
        ('Code', _codeCtrl.text.trim()),
      ];
    }
    if (_kind == 'bank') {
      return [
        ('Bank', _bankCtrl.text.trim()),
        ('Account no.', '•••• $acctLast4'),
        ('Card', '•••• $last4'),
        ('Expires', _expCtrl.text.trim()),
        ('Holder', _holderCtrl.text.trim().toUpperCase()),
        ('PIN', '•••• (stored on secure element)'),
      ];
    }
    if (_kind == 'allowance') {
      return [
        ('Role', _role.toUpperCase()),
        ('Daily Cap', '₱${_limit.toStringAsFixed(0)}'),
        ('Schedule', _scheduleWindow),
        (
          'Categories',
          _allowedCategories.isEmpty
              ? 'All categories'
              : _allowedCategories.join(', ')
        ),
        ('Nickname', _nameCtrl.text.trim()),
        ('Holder', _holderCtrl.text.trim().toUpperCase()),
      ];
    }
    return [
      ('Network', _network),
      ('Limit', '₱${_limit.toStringAsFixed(0)}'),
      ('Nickname', _nameCtrl.text.trim()),
      ('Holder', _holderCtrl.text.trim().toUpperCase()),
    ];
  }

  Future<void> _confirmDialog() async {
    final rnd = math.Random();
    final digits = _numCtrl.text.replaceAll(RegExp(r'\D'), '');
    final last4 = digits.length >= 4
        ? digits.substring(digits.length - 4)
        : '${1000 + rnd.nextInt(8999)}';
    final prefix4 = digits.length >= 4
        ? digits.substring(0, 4)
        : (_network.contains('Master') ? '5412' : '4${100 + rnd.nextInt(899)}');
    final maskedNum = _isPass
        ? _codeCtrl.text.trim()
        : '$prefix4 •••• •••• $last4';

    final cardId = 'card-${DateTime.now().millisecondsSinceEpoch}';
    final cardMat = _kind == 'bank'
        ? 'indigo'
        : _isPass
            ? 'cyber'
            : _material;
    final matColors = ui_card.kMaterials[cardMat]?.base ?? T.teal;

    final newCard = CardData(
      id: cardId,
      provider: _previewCard.name,
      cardNumber: maskedNum,
      holderName: _holderCtrl.text.trim().isNotEmpty
          ? _holderCtrl.text.trim().toUpperCase()
          : widget.defaultHolder,
      expiry: _expCtrl.text.trim().isNotEmpty ? _expCtrl.text.trim() : '12/29',
      cvv: _cvvCtrl.text.trim().isNotEmpty
          ? _cvvCtrl.text.trim()
          : '${100 + rnd.nextInt(899)}',
      type: _isPass
          ? _kind
          : _kind == 'bank'
              ? 'bank'
              : (_network.contains('Master') ? 'mastercard' : 'visa'),
      colors: [matColors, T.teal],
      balance: 0,
    );

    final meta = WalletCardMeta(
      kind: _isPass
          ? 'pass'
          : (_kind == 'allowance' ? 'virtual' : _kind),
      material: cardMat,
      format: _isPass ? _kind : null,
      code: _isPass ? _codeCtrl.text.trim() : null,
      bank: _kind == 'bank' ? _bankCtrl.text.trim() : null,
      acct: _kind == 'bank' ? _acctCtrl.text.trim() : null,
      limit: _limit,
      role: _kind == 'allowance' ? _role : 'personal',
      allowedCategories: _kind == 'allowance'
          ? _allowedCategories.toList()
          : const <String>[],
      scheduleWindow: _kind == 'allowance' ? _scheduleWindow : 'Always',
    );

    await widget.onAddCard(newCard, meta);
    if (mounted) {
      setState(() => _step = 3);
    }
  }

  @override
  Widget build(BuildContext context) {
    final holder = _holderCtrl.text.trim().isNotEmpty
        ? _holderCtrl.text.trim().toUpperCase()
        : widget.defaultHolder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_step < 3) ...[
          Row(
            children: [
              if (_step > 0)
                GestureDetector(
                  onTap: () => setState(() => _step--),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      '‹ Back',
                      style: T.text(12, w: T.w700, color: T.teal),
                    ),
                  ),
                ),
              for (var n = 0; n < 3; n++)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 4,
                    margin: EdgeInsets.only(right: n == 2 ? 0 : 6),
                    decoration: BoxDecoration(
                      color: n <= _step ? T.teal : T.trackMuted,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        if (_step == 0) ...[
          Text('What do you want to add?',
              style: T.text(12.5, color: T.inkMuted)),
          const SizedBox(height: 10),
          for (final item in [
            (
              'bank',
              LucideIcons.database,
              'Bank / ATM card',
              'Full account: card number, expiry, account no. and PIN.',
              'Full details'
            ),
            (
              'virtual',
              LucideIcons.sparkles,
              '3D virtual card',
              'Mint a tokenized Visa or Mastercard with a spending limit.',
              'Instant'
            ),
            (
              'allowance',
              LucideIcons.shieldCheck,
              'Business / Allowance card',
              'Programmable daily cap, category lock & schedule for staff or family.',
              'Smart Rules'
            ),
            (
              'qr',
              LucideIcons.qrCode,
              'QR pass',
              'Store a ticket, membership or ID that scans as a QR.',
              'Pass only'
            ),
            (
              'barcode',
              LucideIcons.scanLine,
              'Barcode pass',
              'Loyalty, library or store cards that scan as a barcode.',
              'Pass only'
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PressScale(
                scale: .98,
                onTap: () => setState(() {
                  _kind = item.$1;
                  _step = 1;
                }),
                child: Glass(
                  radius: 22,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: T.skyPale,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(item.$2, color: T.skyDeep, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.$3,
                                    style: T.text(14, w: T.w700),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: T.inputFill,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    item.$5,
                                    style: T.text(9.5,
                                        w: T.w600, color: T.inkMuted),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.$4,
                              style: T.text(
                                11.5,
                                color: T.inkMuted,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(LucideIcons.chevronRight,
                          size: 16, color: T.inkFaint),
                    ],
                  ),
                ),
              ),
            ),
        ],

        if (_step == 1) ...[
          Center(
            child: SizedBox(
              width: 260,
              child: ui_card.CardFace(
                card: _previewCard,
                holder: holder,
                small: true,
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (_isPass) ...[
            Field(
              label: 'Pass name',
              controller: _nameCtrl,
              hint: _kind == 'qr' ? 'Concert ticket' : 'SM Advantage',
              onChanged: (_) => setState(() {}),
            ),
            Field(
              label: _kind == 'qr' ? 'QR content / link' : 'Barcode number',
              mono: true,
              controller: _codeCtrl,
              hint: _kind == 'qr' ? 'https://…' : '4800016644801',
              onChanged: (_) => setState(() {}),
            ),
          ],

          if (_kind == 'bank') ...[
            Field(
              label: 'Bank',
              controller: _bankCtrl,
              hint: 'BDO, BPI, Landbank…',
              onChanged: (_) => setState(() {}),
            ),
            Field(
              label: 'Account number',
              mono: true,
              controller: _acctCtrl,
              hint: '001234567890',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 14,
              onChanged: (_) => setState(() {}),
            ),
            Field(
              label: 'Card number',
              mono: true,
              controller: _numCtrl,
              hint: '0000 0000 0000 0000',
              keyboardType: TextInputType.number,
              maxLength: 19,
              onChanged: (v) {
                final clean = v.replaceAll(RegExp(r'\D'), '');
                final trimmed = clean.length > 16 ? clean.substring(0, 16) : clean;
                final buf = StringBuffer();
                for (var i = 0; i < trimmed.length; i++) {
                  if (i > 0 && i % 4 == 0) buf.write(' ');
                  buf.write(trimmed[i]);
                }
                final formatted = buf.toString();
                if (formatted != _numCtrl.text) {
                  _numCtrl.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(offset: formatted.length),
                  );
                }
                setState(() {});
              },
            ),
            Row(
              children: [
                Expanded(
                  child: Field(
                    label: 'Expiry',
                    mono: true,
                    controller: _expCtrl,
                    hint: 'MM/YY',
                    maxLength: 5,
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      var d = v.replaceAll(RegExp(r'\D'), '');
                      if (d.length > 4) d = d.substring(0, 4);
                      final out = d.length > 2
                          ? '${d.substring(0, 2)}/${d.substring(2)}'
                          : d;
                      if (out != _expCtrl.text) {
                        _expCtrl.value = TextEditingValue(
                          text: out,
                          selection: TextSelection.collapsed(offset: out.length),
                        );
                      }
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Field(
                    label: 'CVV',
                    mono: true,
                    obscure: true,
                    controller: _cvvCtrl,
                    maxLength: 3,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Field(
                    label: 'ATM PIN',
                    mono: true,
                    obscure: true,
                    controller: _pinCtrl,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            Field(
              label: 'Name on card',
              controller: _holderCtrl,
              onChanged: (v) {
                final up = v.toUpperCase();
                if (up != _holderCtrl.text) {
                  _holderCtrl.value = TextEditingValue(
                    text: up,
                    selection: TextSelection.collapsed(offset: up.length),
                  );
                }
                setState(() {});
              },
            ),
          ],

          if (_kind == 'virtual' || _kind == 'allowance') ...[
            if (_kind == 'allowance') ...[
              Text('Card Role', style: T.text(11, w: T.w600, color: T.inkMuted)),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final r in ['business', 'allowance', 'fleet'])
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: r == 'fleet' ? 0 : 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _role = r),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _role == r ? T.tealPale : T.inputFill,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: _role == r
                                    ? T.teal
                                    : Colors.transparent,
                              ),
                            ),
                            child: Text(
                              '${r[0].toUpperCase()}${r.substring(1)}',
                              style: T.text(
                                11.5,
                                w: T.w700,
                                color:
                                    _role == r ? T.tealPressed : T.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Text('Material', style: T.text(11, w: T.w600, color: T.inkMuted)),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final key in ['obsidian', 'cyber', 'chrome', 'emerald'])
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: key == 'emerald' ? 0 : 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _material = key),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _material == key
                                ? T.op(T.tealPale, .55)
                                : T.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _material == key ? T.teal : T.surfaceBorder,
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                height: 28,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: ui_card.kMaterials[key]!.base,
                                  gradient: ui_card.kMaterials[key]!.layers.last,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ui_card.kMaterials[key]!.label.split(' ').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(
                                  10,
                                  w: T.w600,
                                  color: _material == key
                                      ? T.tealPressed
                                      : T.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final net in ['Visa Tokenized', 'Mastercard Tokenized'])
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: net.startsWith('Master') ? 0 : 8,
                      ),
                      child: GestureDetector(
                        onTap: () => setState(() => _network = net),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _network == net ? T.skyPale : T.inputFill,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: _network == net
                                  ? T.skyBorder
                                  : Colors.transparent,
                            ),
                          ),
                          child: Text(
                            net.split(' ').first,
                            style: T.text(
                              12,
                              w: T.w700,
                              color: _network == net ? T.skyText : T.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Spending limit: ',
                    style: T.text(12, color: T.inkMuted)),
                Text(
                  '₱${_limit.toStringAsFixed(0)}',
                  style: T.text(12, w: T.w700, color: T.ink),
                ),
              ],
            ),
            Slider(
              value: _limit,
              min: 500,
              max: 20000,
              divisions: 39,
              activeColor: T.teal,
              inactiveColor: T.trackBg,
              onChanged: (v) => setState(() => _limit = v),
            ),
            Field(
              label: 'Nickname',
              controller: _nameCtrl,
              hint: _kind == 'allowance' ? 'Fleet / Staff card' : 'Grocery card',
              onChanged: (_) => setState(() {}),
            ),
            Field(
              label: 'Cardholder name',
              controller: _holderCtrl,
              onChanged: (v) {
                final up = v.toUpperCase();
                if (up != _holderCtrl.text) {
                  _holderCtrl.value = TextEditingValue(
                    text: up,
                    selection: TextSelection.collapsed(offset: up.length),
                  );
                }
                setState(() {});
              },
            ),
            if (_kind == 'allowance') ...[
              Text('Allowed Categories',
                  style: T.text(11, w: T.w600, color: T.inkMuted)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final cat in kSpendCategories)
                    GestureDetector(
                      onTap: () => setState(() {
                        if (_allowedCategories.contains(cat)) {
                          _allowedCategories.remove(cat);
                        } else {
                          _allowedCategories.add(cat);
                        }
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _allowedCategories.contains(cat)
                              ? T.tealPale
                              : T.inputFill,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          cat,
                          style: T.text(
                            11,
                            w: T.w700,
                            color: _allowedCategories.contains(cat)
                                ? T.tealPressed
                                : T.inkMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Active Schedule Window',
                  style: T.text(11, w: T.w600, color: T.inkMuted)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final win in kScheduleWindows)
                    GestureDetector(
                      onTap: () => setState(() => _scheduleWindow = win),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _scheduleWindow == win
                              ? T.skyPale
                              : T.inputFill,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          win,
                          style: T.text(
                            11,
                            w: T.w700,
                            color: _scheduleWindow == win
                                ? T.skyText
                                : T.inkMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ],

          const SizedBox(height: 4),
          Btn.text(
            'Review',
            width: double.infinity,
            disabled: !_isValid,
            onTap: () => setState(() => _step = 2),
          ),
        ],

        if (_step == 2) ...[
          Center(
            child: SizedBox(
              width: 280,
              child: ui_card.CardFace(card: _previewCard, holder: holder, small: true),
            ),
          ),
          const SizedBox(height: 16),
          Glass(
            radius: 22,
            child: Column(
              children: [
                for (var i = 0; i < _reviewRows.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      border: i == _reviewRows.length - 1
                          ? null
                          : Border(bottom: BorderSide(color: T.divider)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _reviewRows[i].$1,
                          style: T.text(12.5, color: T.inkSubtle),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            _reviewRows[i].$2,
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                            style: T.text(12.5, w: T.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(LucideIcons.lock, size: 14, color: T.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _kind == 'bank'
                      ? 'Card number, CVV and PIN are encrypted and bound to your JCOP4 key. They never appear in plain text again.'
                      : 'Stored locally and encrypted on this device.',
                  style: T.text(11, color: T.inkMuted, height: 1.35),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SlideToConfirm(
            label: 'Slide to Bind & Add Card',
            onConfirm: _confirmDialog,
          ),
        ],

        if (_step == 3) ...[
          const SizedBox(height: 24),
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: T.tealPale,
              ),
              child: const Icon(
                LucideIcons.check,
                size: 40,
                color: T.teal,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${_previewCard.name} added',
            textAlign: TextAlign.center,
            style: T.text(22, w: T.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'It\'s ready in your Cards tab.',
            textAlign: TextAlign.center,
            style: T.text(13, color: T.inkMuted),
          ),
          const SizedBox(height: 24),
          Btn.text(
            'View card',
            width: double.infinity,
            onTap: () => Navigator.pop(context),
          ),
        ],
      ],
    );
  }
}
