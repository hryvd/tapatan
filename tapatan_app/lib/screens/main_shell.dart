import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../services/generational_features.dart';
import '../ui/motion.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'analytics_screen.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'nfc_flow_screen.dart';
import 'nfc_unlock_screen.dart';
import 'profile_screen.dart';
import 'sare_screen.dart';
import 'security_info_screen.dart';
import 'virtual_cards_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _showNfcOverlay = false;
  bool _showNfcUnlock = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(userProvider.notifier).syncArmedStateFromPrefs();
    }
  }

  void _selectTab(int nextIndex) {
    if (nextIndex == _currentIndex) return;
    setState(() {
      _currentIndex = nextIndex;
    });
  }

  void _openNfcOverlay() => setState(() => _showNfcOverlay = true);
  void _closeNfcOverlay() => setState(() => _showNfcOverlay = false);
  void _closeNfcUnlock() => setState(() => _showNfcUnlock = false);

  void _lockSession() {
    Navigator.of(context).pushReplacement(
      CardFlightPageRoute(
        builder: (_) => const AuthScreen(showSplash: false),
      ),
    );
  }

  void _openSecurity() {
    Navigator.of(context).push(
      SlideRevealPageRoute(
        builder: (_) => const SecurityInfoScreen(),
      ),
    );
  }

  void _handleArmCard() {
    setState(() => _showNfcUnlock = true);
  }

  bool _unlockArmedViaWallet = false;

  void _handleActivatedCard(
    Map<String, dynamic> res, {
    bool fromUnlock = false,
  }) {
    if (fromUnlock) {
      _unlockArmedViaWallet = true;
    }
    final centavos = (res['syncedBalanceCentavos'] as num?)?.toInt();
    ref.read(userProvider.notifier).armCard(
      activeUntilEpoch: res['activeUntilEpoch'] as int?,
      syncedBalance: centavos != null ? centavos / 100.0 : null,
      walletSeq: res['walletSeq'] as int?,
    );
  }

  void _handlePosSpendReconciled(Map<String, dynamic> res) {
    final spent = (res['reconciledPosSpendCentavos'] as num?)?.toInt() ?? 0;
    if (spent <= 0) return;
    final newSeq = (res['walletSeq'] as num?)?.toInt() ?? 0;
    final remaining = (res['syncedBalanceCentavos'] as num?)?.toInt() ?? 0;
    ref.read(userProvider.notifier).reconcileOfflinePosSpend(
      spentCentavos: spent,
      newWalletSeq: newSeq,
      remainingCardCentavos: remaining,
      cardId: res['cardId'] as String?,
      cardUid: res['uid'] as String?,
    );
    if (mounted) {
      showToast(
        context,
        'Synced offline POS spend: -₱${(spent / 100.0).toStringAsFixed(2)}',
      );
    }
  }

  void _handleCardUnlocked() {
    if (!_unlockArmedViaWallet) {
      ref.read(userProvider.notifier).armCard();
    }
    _unlockArmedViaWallet = false;
    setState(() => _showNfcUnlock = false);
    if (mounted) {
      showToast(context, 'Card armed for 5 minutes');
    }
  }

  void _handleTransactionComplete(double amount) {
    final user = ref.read(userProvider);
    final gen = ref.read(generationalPrefsProvider);
    final ws = gen.workspaceMode.name;
    final cardName = user.activeCard?.provider ?? 'Tapat Smart Card';
    double paidAmount = amount;
    String merchantName = 'NFC POS Terminal';

    if (user.sarePendingOrder != null) {
      final order = user.sarePendingOrder!;
      paidAmount = order.totalAmount;
      merchantName = order.merchant;
      ref.read(userProvider.notifier).sendMoney(
            order.totalAmount,
            recipient: order.merchant,
            type: 'nfc',
            workspace: ws,
            category: 'Food & Sar-E',
            cardUsed: cardName,
          );
      ref.read(userProvider.notifier).clearSarEOrder();
    } else if (amount > 0) {
      ref.read(userProvider.notifier).sendMoney(
            amount,
            recipient: 'NFC POS Payment',
            type: 'nfc',
            workspace: ws,
            category: 'NFC Tap',
            cardUsed: cardName,
          );
    }
    ref.read(userProvider.notifier).completeTransaction();
    setState(() => _showNfcOverlay = false);

    if (mounted && paidAmount > 0) {
      showToast(
        context,
        'Approved · ₱${paidAmount.toStringAsFixed(2)} to $merchantName',
      );
    }
  }

  void _navigateToTabName(String tab) {
    switch (tab) {
      case 'home':
        _selectTab(0);
        break;
      case 'cards':
        _selectTab(1);
        break;
      case 'sare':
        _selectTab(2);
        break;
      case 'analytics':
        _selectTab(3);
        break;
      case 'profile':
        _selectTab(4);
        break;
    }
  }

  Widget _screenForIndex(int index) {
    switch (index) {
      case 0:
        return HomeScreen(
          onArmCard: _handleArmCard,
          onOpenOverlay: (type) {
            if (type == 'nfc') _openNfcOverlay();
          },
          onNavigateTab: _navigateToTabName,
          onLockSession: _lockSession,
          onOpenSecurity: _openSecurity,
        );
      case 1:
        return const VirtualCardsScreen();
      case 2:
        return SarEScreen(
          onNavigateHome: () => _selectTab(0),
          onCheckoutWithCard: () => setState(() {
            _currentIndex = 0;
            _showNfcOverlay = true;
          }),
        );
      case 3:
        return const AnalyticsScreen();
      case 4:
        return ProfileScreen(
          onSignOut: () => Navigator.of(context).pushAndRemoveUntil(
            CardFlightPageRoute(
              builder: (_) => const AuthScreen(showSplash: false),
            ),
            (_) => false,
          ),
          onNavigate: _navigateToTabName,
          onOpenSecurity: _openSecurity,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final genPrefs = ref.watch(generationalPrefsProvider);
    final homeHeroEnabled = _currentIndex == 0 && !_showNfcUnlock && !_showNfcOverlay;

    return Scaffold(
      backgroundColor: T.bg,
      body: AppBackground(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: HeroMode(
                enabled: homeHeroEnabled,
                child: ProgressiveTabStage(
                  tabIndex: _currentIndex,
                  builder: _screenForIndex,
                ),
              ),
            ),
            AppBottomNav.positioned(
              index: _currentIndex,
              onTap: _selectTab,
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  key: const ValueKey('nfc-overlay-backdrop-fade'),
                  opacity: (_showNfcUnlock || _showNfcOverlay) ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: ColoredBox(color: T.inkOp(.38)),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_showNfcUnlock,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 340),
                  reverseDuration: const Duration(milliseconds: 240),
                  switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.05),
                        end: Offset.zero,
                      ).animate(anim),
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.97, end: 1.0).animate(anim),
                        child: child,
                      ),
                    ),
                  ),
                  child: _showNfcUnlock
                      ? SizedBox.expand(
                          key: const ValueKey('nfc-unlock-overlay'),
                          child: NfcUnlockScreen(
                            userName: user.name,
                            cardId: user.cardId,
                            userEmail: user.email,
                            userHandle: user.displayHandle,
                            userBalance: user.balance,
                            accountSlot: user.activeAccountSlot,
                            activeCardName: user.activeCard?.provider,
                            singleTapAutoLock: user.singleTapAutoLock,
                            includeBackdrop: false,
                            onActivatedCard: (res) =>
                                _handleActivatedCard(res, fromUnlock: true),
                            onPosSpendReconciled: _handlePosSpendReconciled,
                            onUnlocked: _handleCardUnlocked,
                            onBack: _closeNfcUnlock,
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('no-nfc-unlock')),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_showNfcOverlay,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 340),
                  reverseDuration: const Duration(milliseconds: 240),
                  switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.05),
                        end: Offset.zero,
                      ).animate(anim),
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.97, end: 1.0).animate(anim),
                        child: child,
                      ),
                    ),
                  ),
                  child: _showNfcOverlay
                      ? SizedBox.expand(
                          key: const ValueKey('nfc-flow-overlay'),
                          child: NfcFlowScreen(
                            onClose: _closeNfcOverlay,
                            onTransactionComplete: _handleTransactionComplete,
                            cardId: user.cardId,
                            pendingOrder: user.sarePendingOrder,
                            userEmail: user.email,
                            userHandle: user.displayHandle,
                            userBalance: user.balance,
                            accountSlot: user.activeAccountSlot,
                            activeCardName: user.activeCard?.provider,
                            singleTapAutoLock: user.singleTapAutoLock,
                            includeBackdrop: false,
                            highRiskThreshold:
                                genPrefs.businessProfile.adaptiveRiskThreshold,
                            onActivatedCard: _handleActivatedCard,
                            onPosSpendReconciled: _handlePosSpendReconciled,
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('no-nfc-flow')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
