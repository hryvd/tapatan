import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../utils/lucide_icons.dart';
import 'shipbits_icons.dart';
import 'tokens.dart';

enum WalletLeatherFinish {
  ocean,
  obsidian,
  brown,
  blue,
  tan,
}

/// Sync state driven by hardware card writes/reads so Cards page animates cleanly.
enum WalletSyncAnim {
  idle,
  syncing,
  success,
  failed,
}

/// Preview base tint used by Profile -> Personalization wallet finish swatches.
Color walletFinishPreviewColor(WalletLeatherFinish f) => switch (f) {
      WalletLeatherFinish.ocean => const Color(0xFF14B8A6),
      WalletLeatherFinish.obsidian => const Color(0xFF94A3B8),
      WalletLeatherFinish.brown => const Color(0xFFB8896A),
      WalletLeatherFinish.blue => const Color(0xFF60A5FA),
      WalletLeatherFinish.tan => const Color(0xFFD9AE73),
    };

/// Multi-stop preview gradient matching the frosted wallet finish (with Ocean
/// matching the primary Activate button gradient).
LinearGradient walletFinishPreviewGradient(WalletLeatherFinish f) => switch (f) {
      WalletLeatherFinish.ocean => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [T.teal, T.sky],
        ),
      WalletLeatherFinish.obsidian => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFCBD5E1), Color(0xFF64748B)],
        ),
      WalletLeatherFinish.brown => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD6B49B), Color(0xFF9C7254)],
        ),
      WalletLeatherFinish.blue => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF93C5FD), Color(0xFF38BDF8)],
        ),
      WalletLeatherFinish.tan => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF3DEC0), Color(0xFFC89B5B)],
        ),
    };

/// Adaptive high-contrast foreground colors computed against the blurred card +
/// translucent pocket surface so wallet balance stays crisp on any finish/theme.
class WalletPocketPalette {
  final Color primary;
  final Color label;
  final Color subtitle;
  final Color armedAccent;
  final Color chevronFg;
  final Color chevronBg;
  final List<Shadow> textShadows;

  const WalletPocketPalette({
    required this.primary,
    required this.label,
    required this.subtitle,
    required this.armedAccent,
    required this.chevronFg,
    required this.chevronBg,
    required this.textShadows,
  });
}

WalletPocketPalette walletPocketPaletteFor(
  WalletLeatherFinish finish, {
  required bool isDark,
  Color? tuckedCardBaseColor,
  bool cardTuckedBehind = true,
}) {
  return const WalletPocketPalette(
    primary: Colors.white,
    label: Colors.white,
    subtitle: Colors.white,
    armedAccent: Colors.white,
    chevronFg: Colors.white,
    chevronBg: Colors.transparent,
    textShadows: [],
  );
}

class ShipbitsWalletItem {
  final String id;
  final String label;
  final String last4;
  final WidgetBuilder builder;

  const ShipbitsWalletItem({
    required this.id,
    required this.label,
    required this.last4,
    required this.builder,
  });
}

/// Interactive light-frosted translucent MagSafe sleeve wallet shared across
/// Home and Cards. The focused center card sits large in the middle while
/// sibling cards scale down cleanly beside it. Tapping the translucent wallet
/// pocket expands it smoothly into a 2-column multi-row view of all cards.
class ShipbitsWallet extends StatefulWidget {
  final List<ShipbitsWalletItem> cards;
  final int selectedIndex;
  final ValueChanged<int> onSelectCard;
  final VoidCallback? onTapSelected;
  final VoidCallback? onDoubleTapSelected;
  final WalletLeatherFinish? leather;
  final ValueChanged<WalletLeatherFinish>? onLeatherChanged;
  final WalletLeatherFinish initialLeather;
  final bool armed;
  final Widget? pocketOverlay;
  final Widget? footerLeading;
  final bool showLeatherPicker;
  final bool singleCardHero;
  final bool animateFromHero;
  final bool enableTapToOpen;
  final bool enlargeFocusCard;
  final bool tuckCardDeep;
  final bool cardPulledOut;
  final bool flipped;
  final WidgetBuilder? selectedBackBuilder;
  final VoidCallback? onHoldSelected;
  final WalletSyncAnim syncAnim;
  final int syncAnimNonce;
  final Color? tuckedCardBaseColor;

  const ShipbitsWallet({
    super.key,
    required this.cards,
    required this.selectedIndex,
    required this.onSelectCard,
    this.onTapSelected,
    this.onDoubleTapSelected,
    this.leather,
    this.onLeatherChanged,
    this.initialLeather = WalletLeatherFinish.ocean,
    this.armed = false,
    this.pocketOverlay,
    this.footerLeading,
    this.showLeatherPicker = false,
    this.singleCardHero = false,
    this.animateFromHero = false,
    this.enableTapToOpen = true,
    this.enlargeFocusCard = false,
    this.tuckCardDeep = false,
    this.cardPulledOut = false,
    this.flipped = false,
    this.selectedBackBuilder,
    this.onHoldSelected,
    this.syncAnim = WalletSyncAnim.idle,
    this.syncAnimNonce = 0,
    this.tuckedCardBaseColor,
  });

  @override
  State<ShipbitsWallet> createState() => _ShipbitsWalletState();
}

class _ShipbitsWalletState extends State<ShipbitsWallet>
    with TickerProviderStateMixin {
  late WalletLeatherFinish _localLeather;
  late final AnimationController _wheelCtrl;
  late final AnimationController _liftCtrl;
  late final AnimationController _morphCtrl;
  late final AnimationController _flipCtrl;
  late final AnimationController _holdPullCtrl;
  late final AnimationController _syncLoopCtrl;
  late final AnimationController _syncResultCtrl;
  late final AnimationController _blurRevealCtrl;

  Animation<double>? _routeAnim;
  bool _blurRevealScheduled = false;
  Timer? _collapseBlurTimer;
  double _dragAccumDx = 0;
  bool _isOpen = false;
  bool _holdingSelected = false;
  WalletSyncAnim _resultAnimType = WalletSyncAnim.idle;

  static const _wheelSpring = SpringDescription(
    mass: 0.78,
    stiffness: 360,
    damping: 32,
  );

  static const _liftSpring = SpringDescription(
    mass: 0.82,
    stiffness: 310,
    damping: 28,
  );

  WalletLeatherFinish get _effectiveLeather =>
      widget.leather ?? _localLeather;

  @override
  void initState() {
    super.initState();
    _localLeather = widget.initialLeather;
    final initialIdx = widget.cards.isEmpty
        ? 0.0
        : widget.selectedIndex.clamp(0, widget.cards.length - 1).toDouble();
    _wheelCtrl = AnimationController.unbounded(vsync: this, value: initialIdx);
    _liftCtrl = AnimationController.unbounded(
      vsync: this,
      value: widget.armed ? 1.0 : 0.0,
    );
    _morphCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.animateFromHero ? 0.0 : 1.0,
    );
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: widget.flipped ? 1.0 : 0.0,
    );
    _holdPullCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      reverseDuration: const Duration(milliseconds: 260),
    );
    _syncLoopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    _syncResultCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 540),
    );
    _blurRevealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 0.0,
    );
    if (widget.syncAnim == WalletSyncAnim.syncing) {
      _syncLoopCtrl.repeat(reverse: true);
    }
    if (widget.animateFromHero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        if (reduce) {
          _morphCtrl.value = 1.0;
        } else {
          _morphCtrl.forward(from: 0.0);
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeAnim = ModalRoute.of(context)?.animation;
    if (_routeAnim != routeAnim) {
      _routeAnim?.removeStatusListener(_onRouteStatusChanged);
      _routeAnim = routeAnim;
      _routeAnim?.addStatusListener(_onRouteStatusChanged);
    }
    if (!_blurRevealScheduled) {
      _blurRevealScheduled = true;
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduce) {
        _blurRevealCtrl.value = 1.0;
      } else if (routeAnim != null &&
          !routeAnim.isCompleted &&
          routeAnim.value < 0.99) {
        _blurRevealCtrl.value = 0.0;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final curRoute = _routeAnim;
          if (curRoute != null &&
              !curRoute.isCompleted &&
              curRoute.value < 0.99) {
            return;
          }
          _startBlurReveal();
        });
      }
    }
  }

  void _onRouteStatusChanged(AnimationStatus status) {
    if (!mounted) return;
    if (status == AnimationStatus.forward &&
        (_routeAnim?.value ?? 0.0) < 0.99) {
      if (_blurRevealCtrl.isAnimating || _blurRevealCtrl.value > 0.0) {
        _blurRevealCtrl.stop();
        _blurRevealCtrl.value = 0.0;
      }
      return;
    }
    if (status == AnimationStatus.completed &&
        _blurRevealCtrl.status == AnimationStatus.dismissed) {
      _startBlurReveal();
    }
  }

  void _startBlurReveal() {
    if (!mounted) return;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _blurRevealCtrl.value = 1.0;
    } else {
      _blurRevealCtrl.forward(from: 0.0);
    }
  }

  double _shortestDelta(double from, int toIdx, int len) {
    if (len <= 3) return toIdx - from;
    final modFrom = ((from % len) + len) % len;
    var delta = toIdx - modFrom;
    if (delta > len / 2.0) delta -= len;
    if (delta < -len / 2.0) delta += len;
    return delta;
  }

  int _normalizeIndex(num raw, int len) {
    if (len <= 0) return 0;
    if (len <= 3) return raw.round().clamp(0, len - 1);
    final m = raw.round() % len;
    return m < 0 ? m + len : m;
  }

  @override
  void didUpdateWidget(ShipbitsWallet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final len = widget.cards.length;
    if (len > 0 &&
        (oldWidget.selectedIndex != widget.selectedIndex ||
            oldWidget.cards.length != len)) {
      final safeIdx = widget.selectedIndex.clamp(0, len - 1);
      final targetVal = _wheelCtrl.value +
          _shortestDelta(_wheelCtrl.value, safeIdx, len);
      _drive(_wheelCtrl, targetVal, _wheelSpring);
    }
    if (oldWidget.armed != widget.armed) {
      _drive(_liftCtrl, widget.armed ? 1.0 : 0.0, _liftSpring);
    }
    if (oldWidget.flipped != widget.flipped) {
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduce) {
        _flipCtrl.value = widget.flipped ? 1.0 : 0.0;
      } else if (widget.flipped) {
        _flipCtrl.forward();
      } else {
        _flipCtrl.reverse();
      }
    }
    if (oldWidget.syncAnim != widget.syncAnim ||
        oldWidget.syncAnimNonce != widget.syncAnimNonce) {
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (widget.syncAnim == WalletSyncAnim.syncing) {
        _syncResultCtrl.stop();
        _resultAnimType = WalletSyncAnim.idle;
        if (!reduce && !_syncLoopCtrl.isAnimating) {
          _syncLoopCtrl.repeat(reverse: true);
        }
      } else {
        _syncLoopCtrl.stop();
        _syncLoopCtrl.value = 0.0;
        if (widget.syncAnim == WalletSyncAnim.success ||
            widget.syncAnim == WalletSyncAnim.failed) {
          _resultAnimType = widget.syncAnim;
          if (reduce) {
            _syncResultCtrl.value = 1.0;
          } else {
            _syncResultCtrl.forward(from: 0.0);
          }
        } else {
          _resultAnimType = WalletSyncAnim.idle;
        }
      }
    }
  }

  @override
  void dispose() {
    _routeAnim?.removeStatusListener(_onRouteStatusChanged);
    _collapseBlurTimer?.cancel();
    _wheelCtrl.dispose();
    _liftCtrl.dispose();
    _morphCtrl.dispose();
    _flipCtrl.dispose();
    _holdPullCtrl.dispose();
    _syncLoopCtrl.dispose();
    _syncResultCtrl.dispose();
    _blurRevealCtrl.dispose();
    super.dispose();
  }

  void _onHoldStart(int idx, int safeSelected) {
    if (widget.onHoldSelected == null || idx != safeSelected || _isOpen) return;
    _holdingSelected = true;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _holdPullCtrl.value = 1.0;
    } else {
      _holdPullCtrl.forward(from: 0.0);
    }
  }

  void _onHoldComplete(int idx, int safeSelected) {
    if (!_holdingSelected || idx != safeSelected) return;
    _holdingSelected = false;
    HapticFeedback.mediumImpact();
    _holdPullCtrl.reverse();
    widget.onHoldSelected?.call();
  }

  void _onHoldCancel() {
    if (!_holdingSelected) return;
    _holdingSelected = false;
    _holdPullCtrl.reverse();
  }

  void _drive(
    AnimationController ctrl,
    double target,
    SpringDescription spring, {
    double velocity = 0.0,
  }) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      ctrl.value = target;
      return;
    }
    ctrl.animateWith(SpringSimulation(spring, ctrl.value, target, velocity));
  }

  void _selectIndex(int idx) {
    final len = widget.cards.length;
    if (len == 0) return;
    final safeIdx = idx.clamp(0, len - 1);
    final currentIdx = widget.selectedIndex.clamp(0, len - 1);
    if (safeIdx == currentIdx) {
      widget.onTapSelected?.call();
      return;
    }
    final targetVal = _wheelCtrl.value +
        _shortestDelta(_wheelCtrl.value, safeIdx, len);
    _drive(_wheelCtrl, targetVal, _wheelSpring);
    widget.onSelectCard(safeIdx);
  }

  void _onHorizontalDragStart(DragStartDetails _) {
    if (widget.cards.length <= 1 || _isOpen) return;
    _wheelCtrl.stop();
    _dragAccumDx = 0;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails d, double availW) {
    final len = widget.cards.length;
    if (len <= 1 || _isOpen) return;
    _dragAccumDx += d.delta.dx;
    final stepPx = math.max(96.0, availW * 0.42);
    var nextVal = _wheelCtrl.value - d.delta.dx / stepPx;
    if (len <= 3) {
      nextVal = nextVal.clamp(-0.28, (len - 1) + 0.28);
    }
    _wheelCtrl.value = nextVal;
  }

  void _onHorizontalDragEnd(DragEndDetails d, double availW) {
    final len = widget.cards.length;
    if (len <= 1 || _isOpen) return;
    final vx = d.velocity.pixelsPerSecond.dx;
    final curIdx = widget.selectedIndex.clamp(0, len - 1);
    int targetIdx;
    if (vx.abs() > 260) {
      final step = vx < 0 ? 1 : -1;
      targetIdx = len <= 3
          ? (curIdx + step).clamp(0, len - 1)
          : _normalizeIndex(curIdx + step, len);
    } else if (_dragAccumDx.abs() > availW * 0.16 &&
        _normalizeIndex(_wheelCtrl.value, len) == curIdx) {
      final step = _dragAccumDx < 0 ? 1 : -1;
      targetIdx = len <= 3
          ? (curIdx + step).clamp(0, len - 1)
          : _normalizeIndex(curIdx + step, len);
    } else {
      targetIdx = _normalizeIndex(_wheelCtrl.value, len);
    }

    final targetVal = _wheelCtrl.value +
        _shortestDelta(_wheelCtrl.value, targetIdx, len);
    _drive(
      _wheelCtrl,
      targetVal,
      _wheelSpring,
      velocity: (-vx / math.max(120.0, availW * 0.42)).clamp(-5.0, 5.0),
    );
    if (targetIdx != curIdx) {
      widget.onSelectCard(targetIdx);
    }
  }

  double _relativeDelta(int idx, double wheelPos, int len) {
    if (len <= 3) return idx - wheelPos;
    var rel = ((idx - wheelPos + len / 2.0) % len) - len / 2.0;
    if (rel < -len / 2.0) rel += len;
    return rel;
  }

  void _toggleWalletOpen(bool open) {
    if (!widget.enableTapToOpen) return;
    _collapseBlurTimer?.cancel();
    HapticFeedback.selectionClick();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!open && !reduce) {
      _blurRevealCtrl.value = 0.0;
      _collapseBlurTimer =
          Timer(const Duration(milliseconds: 245), _startBlurReveal);
    }
    setState(() => _isOpen = open);
  }

  Widget _buildExpandedGrid(
    List<ShipbitsWalletItem> cards,
    int safeSelected,
  ) {
    final isDark = T.isDark;
    final panelColors = _pocketGradientColors(_effectiveLeather, isDark);

    return HeroMode(
      key: const ValueKey('wallet-expanded-grid'),
      enabled: false,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 20,
            sigmaY: 20,
            tileMode: TileMode.clamp,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: panelColors,
              ),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.85),
                width: 1.2,
              ),
              boxShadow: T.glassShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ShipbitsMonoIcon(
                      name: MonoIconName.wallet,
                      size: 16,
                      active: widget.armed,
                      primaryColor: isDark ? Colors.white : T.ink,
                      accentColor: T.tealBright,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'All Cards (${cards.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.text(
                          14,
                          w: T.w800,
                          color: isDark ? Colors.white : T.ink,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      container: true,
                      excludeSemantics: true,
                      label: 'Collapse wallet',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _toggleWalletOpen(false),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.white.withValues(alpha: 0.52),
                          ),
                          child: Icon(
                            LucideIcons.chevronUp,
                            size: 18,
                            color: isDark ? Colors.white : T.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: cards.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.586,
                  ),
                  itemBuilder: (context, i) {
                    final item = cards[i];
                    final isSel = i == safeSelected;
                    return Semantics(
                      button: true,
                      container: true,
                      excludeSemantics: true,
                      selected: isSel,
                      label: 'Pick ${item.label} ending in ${item.last4}',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          widget.onSelectCard(i);
                          _toggleWalletOpen(false);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            border: isSel
                                ? Border.all(color: T.tealBright, width: 2.0)
                                : Border.all(
                                    color: Colors.white.withValues(alpha: 0.32),
                                    width: 1.0,
                                  ),
                            boxShadow: [
                              BoxShadow(
                                color: isSel
                                    ? T.op(T.teal, 0.24)
                                    : const Color(0x1C0B1C2C),
                                blurRadius: isSel ? 12 : 6,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13.5),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                FittedBox(
                                  fit: BoxFit.contain,
                                  child: SizedBox(
                                    width: 280,
                                    height: 176.5,
                                    child: item.builder(context),
                                  ),
                                ),
                                if (isSel)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: Container(
                                      width: 18,
                                      height: 18,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: T.teal,
                                      ),
                                      child: const Icon(
                                        LucideIcons.check,
                                        size: 11,
                                        color: Colors.white,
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    if (cards.isEmpty) {
      return const SizedBox.shrink();
    }

    final safeSelected = widget.selectedIndex.clamp(0, cards.length - 1);
    final isDark = T.isDark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 340.0;
        final n = cards.length;

        final pocketW = widget.cardPulledOut
            ? math.min(242.0, availW * 0.68)
            : math.min(322.0, availW * 0.96);
        final pocketH = widget.cardPulledOut
            ? pocketW * 0.34
            : pocketW * (widget.tuckCardDeep ? 0.44 : 0.42);
        final backW = pocketW * (widget.cardPulledOut ? 0.94 : 0.96);
        final backH = widget.cardPulledOut
            ? pocketW * 0.44
            : pocketW * (widget.tuckCardDeep ? 0.64 : 0.66);

        // Focused center card sizing across the 3 modes:
        // 1. Home (`enlargeFocusCard`): huge ~290px center focus card while siblings stay small
        // 2. Cards pulled-out (`cardPulledOut`): crisp showcase card 100% outside a small sleeve
        // 3. Default compact fallback
        final centerCardW = widget.enlargeFocusCard
            ? (n == 1
                ? math.min(availW * 0.90, 304.0)
                : math.min(availW * 0.85, 290.0))
            : widget.cardPulledOut
                ? math.min(availW * 0.74, 256.0)
                : (n == 1
                    ? math.min(availW * 0.86, 286.0)
                    : math.min(availW * 0.64, 224.0));
        final centerCardH = centerCardW / 1.586;
        final sideScale = (widget.enlargeFocusCard || widget.cardPulledOut)
            ? 0.46
            : 0.62;

        final maxFocusH = centerCardH * (widget.armed ? 1.08 : 1.02);
        final double focusedBaseBottom;
        final double siblingBaseBottom;
        final double stageH;
        if (widget.cardPulledOut) {
          focusedBaseBottom = pocketH + 14.0;
          siblingBaseBottom = pocketH + 10.0;
          stageH = pocketH + 14.0 + maxFocusH + 18.0;
        } else if (widget.tuckCardDeep) {
          // Tuck >55% of the resting center card inside the translucent sleeve,
          // while lifting smoothly on activation and keeping side cards above edge.
          focusedBaseBottom = pocketH - centerCardH * 0.56;
          siblingBaseBottom = pocketH * 0.80;
          stageH = math.max(
            backH + 22.0,
            focusedBaseBottom +
                (widget.armed ? 44.0 : 0.0) +
                maxFocusH +
                16.0,
          );
        } else {
          focusedBaseBottom = pocketH * 0.78 - 4.0;
          siblingBaseBottom = pocketH * 0.78 - 4.0;
          stageH = math.max(
            backH + 22.0,
            pocketH * 0.78 + maxFocusH + (widget.armed ? 22.0 : 14.0),
          );
        }

        final stepAngle = widget.enlargeFocusCard
            ? (n <= 1 ? 0.0 : (n == 2 ? 0.62 : (n == 3 ? 0.60 : 0.58)))
            : widget.cardPulledOut
                ? (n <= 1 ? 0.0 : (n == 2 ? 0.60 : 0.56))
                : (n <= 1
                    ? 0.0
                    : (n == 2
                        ? 0.62
                        : (n == 3
                            ? 0.58
                            : (1.56 / math.min(n, 5)).clamp(0.40, 0.50))));
        final arcRadiusX = widget.enlargeFocusCard
            ? math.min(availW * 0.82, 276.0)
            : widget.cardPulledOut
                ? math.min(availW * 0.76, 250.0)
                : math.min(availW * 0.68, 228.0);
        final arcDropY = math.min(availW * 0.055, 16.0);

        // Pre-build heavy static card children once outside the 120Hz frame builder
        final cachedCardFaces = <Widget>[
          for (var i = 0; i < n; i++)
            RepaintBoundary(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 280,
                  height: 176.5,
                  child: cards[i].builder(context),
                ),
              ),
            ),
        ];
        final Widget? cachedSelectedBack = widget.selectedBackBuilder != null
            ? RepaintBoundary(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: 280,
                    height: 176.5,
                    child: widget.selectedBackBuilder!(context),
                  ),
                ),
              )
            : null;
        final cachedBackplate = RepaintBoundary(
          child: SizedBox(
            width: backW,
            height: backH,
            child: CustomPaint(
              isComplex: true,
              painter: _ShipbitsLeatherPainter(
                front: false,
                finish: _effectiveLeather,
                isDark: isDark,
              ),
            ),
          ),
        );
        final pocketPalette = walletPocketPaletteFor(
          _effectiveLeather,
          isDark: isDark,
          tuckedCardBaseColor: widget.tuckedCardBaseColor,
          cardTuckedBehind: !widget.cardPulledOut,
        );
        final cachedFrontPocket = SizedBox(
          width: pocketW,
          height: pocketH,
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: CustomPaint(
                  painter: _MagSafeShadowPainter(),
                ),
              ),
              ClipPath(
                clipper: const _MagSafePocketClipper(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.enableTapToOpen
                      ? () => _toggleWalletOpen(true)
                      : null,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _blurRevealCtrl,
                          builder: (_, _) {
                            final blurT = Curves.easeOutCubic.transform(
                              _blurRevealCtrl.value.clamp(0.0, 1.0),
                            );
                            final sigma = 14.0 * blurT;
                            final surface = RepaintBoundary(
                              child: CustomPaint(
                                isComplex: true,
                                painter: _ShipbitsLeatherPainter(
                                  front: true,
                                  finish: _effectiveLeather,
                                  isDark: isDark,
                                  frostVeilBoost: 1.0 - blurT,
                                ),
                              ),
                            );
                            if (sigma < 0.15) return surface;
                            return BackdropFilter(
                              filter: ImageFilter.blur(
                                sigmaX: sigma,
                                sigmaY: sigma,
                                tileMode: TileMode.clamp,
                              ),
                              child: surface,
                            );
                          },
                        ),
                      ),
                      if (widget.enableTapToOpen)
                        Align(
                          alignment: Alignment(
                            0,
                            widget.cardPulledOut ? -0.78 : -0.72,
                          ),
                          child: Semantics(
                            button: true,
                            container: true,
                            excludeSemantics: true,
                            label: 'Expand wallet',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: pocketPalette.chevronBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Icon(
                                LucideIcons.chevronDown,
                                size: 13,
                                color: pocketPalette.chevronFg,
                              ),
                            ),
                          ),
                        ),
                      if (widget.pocketOverlay != null)
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            widget.cardPulledOut ? 14 : 20,
                            widget.cardPulledOut ? 16 : 22,
                            widget.cardPulledOut ? 14 : 20,
                            widget.cardPulledOut ? 8 : 12,
                          ),
                          child: widget.pocketOverlay!,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

        final sleeveWidget = Column(
          key: const ValueKey('wallet-closed-sleeve'),
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _onHorizontalDragStart,
              onHorizontalDragUpdate: (d) => _onHorizontalDragUpdate(d, availW),
              onHorizontalDragEnd: (d) => _onHorizontalDragEnd(d, availW),
              child: SizedBox(
                width: availW,
                height: stageH,
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    _wheelCtrl,
                    _liftCtrl,
                    _morphCtrl,
                    _flipCtrl,
                    _holdPullCtrl,
                    _syncLoopCtrl,
                    _syncResultCtrl,
                  ]),
                  builder: (context, _) {
                    final wheelPos = _wheelCtrl.value;
                    final liftT = _liftCtrl.value.clamp(0.0, 1.15);
                    final morphT = const Cubic(0.16, 1.0, 0.3, 1.0).transform(
                      _morphCtrl.value.clamp(0.0, 1.0),
                    );
                    final flipT = const Cubic(0.16, 1.0, 0.3, 1.0).transform(
                      _flipCtrl.value.clamp(0.0, 1.0),
                    );
                    final holdPullT = Curves.easeOutCubic.transform(
                      _holdPullCtrl.value.clamp(0.0, 1.0),
                    );
                    final syncBreathDy = widget.syncAnim == WalletSyncAnim.syncing
                        ? -math.sin(_syncLoopCtrl.value * math.pi) * 4.5
                        : 0.0;
                    final sr = _syncResultCtrl.value.clamp(0.0, 1.0);
                    final successLiftDy = _resultAnimType == WalletSyncAnim.success
                        ? -14.0 * math.sin(sr * math.pi)
                        : 0.0;
                    final successScale = _resultAnimType == WalletSyncAnim.success
                        ? 1.0 + 0.038 * math.sin(sr * math.pi)
                        : 1.0;
                    final failShakeDx = _resultAnimType == WalletSyncAnim.failed
                        ? math.sin(sr * math.pi * 4.0) * 11.0 * (1.0 - sr)
                        : 0.0;
                    final failRotZ = _resultAnimType == WalletSyncAnim.failed
                        ? math.sin(sr * math.pi * 4.0) * 0.024 * (1.0 - sr)
                        : 0.0;

                    final visibleEntries = <({
                      int index,
                      double rel,
                      double absRel,
                    })>[];
                    for (var i = 0; i < n; i++) {
                      final rel = _relativeDelta(i, wheelPos, n);
                      final absRel = rel.abs();
                      if (absRel <= 2.35) {
                        visibleEntries.add(
                          (index: i, rel: rel, absRel: absRel),
                        );
                      }
                    }

                    // Draw outer side cards first, active centered card last (on top)
                    visibleEntries.sort((a, b) => b.absRel.compareTo(a.absRel));

                    return Stack(
                      alignment: Alignment.bottomCenter,
                      clipBehavior: Clip.none,
                      children: [
                        // 1. Airy translucent frosted backplate of MagSafe sleeve
                        Positioned(
                          bottom: 4,
                          child: cachedBackplate,
                        ),

                        // 2. Active center card (large) + smaller sibling cards around it
                        for (final entry in visibleEntries)
                          Builder(builder: (_) {
                            final i = entry.index;
                            final rel = entry.rel;
                            final dist = entry.absRel;
                            final item = cards[i];

                            final theta = rel * stepAngle;
                            final dx = math.sin(theta) * arcRadiusX;
                            final circDrop =
                                (1.0 - math.cos(theta)) * arcDropY;
                            final rotZ = theta * 0.44;
                            final focusCurve = Curves.easeOutCubic.transform(
                              (1.0 - dist.clamp(0.0, 1.0)),
                            );
                            final outerShrink = dist > 1.0
                                ? (1.0 - (dist - 1.0) * 0.14).clamp(0.54, 1.0)
                                : 1.0;
                            final targetScale =
                                lerpDouble(sideScale, 1.0, focusCurve)! *
                                    outerShrink;
                            final entranceScale =
                                widget.animateFromHero
                                    ? lerpDouble(0.95, 1.0, morphT)!
                                    : 1.0;
                            final isCentered = i == safeSelected && dist < 0.35;
                            final flipArc = isCentered
                                ? math.sin(flipT * math.pi)
                                : 0.0;
                            final holdScale =
                                isCentered ? (1.0 - 0.03 * holdPullT) : 1.0;
                            final resultScale = isCentered ? successScale : 1.0;
                            final scale = targetScale *
                                entranceScale *
                                holdScale *
                                resultScale *
                                (1.0 + 0.055 * flipArc);

                            final double bottom;
                            if (widget.cardPulledOut) {
                              final baseB = lerpDouble(
                                siblingBaseBottom,
                                focusedBaseBottom,
                                focusCurve,
                              )!;
                              final pullLift =
                                  focusCurve * (widget.armed ? 10.0 * liftT : 0.0);
                              bottom = (baseB + pullLift - circDrop)
                                  .clamp(pocketH * 0.45, stageH);
                            } else if (widget.tuckCardDeep) {
                              final baseB = lerpDouble(
                                siblingBaseBottom,
                                focusedBaseBottom,
                                focusCurve,
                              )!;
                              final activeLift = focusCurve * 44.0 * liftT;
                              final holdPullDy = focusCurve * 34.0 * holdPullT;
                              bottom = (baseB + activeLift - holdPullDy - circDrop)
                                  .clamp(4.0, stageH);
                            } else {
                              final focusLift =
                                  focusCurve * (-4.0 + 22.0 * liftT);
                              bottom =
                                  (pocketH * 0.78 + focusLift - circDrop)
                                      .clamp(pocketH * 0.42, stageH - 20.0);
                            }
                            final extraDy = isCentered
                                ? (syncBreathDy + successLiftDy)
                                : 0.0;
                            final extraDx = isCentered ? failShakeDx : 0.0;
                            final extraRotZ = isCentered ? failRotZ : 0.0;

                            final opacity = dist <= 1.5
                                ? 1.0
                                : (1.0 - (dist - 1.5) * 0.65).clamp(0.0, 1.0);

                            Widget faceWidget = cachedCardFaces[i];
                            if (isCentered &&
                                cachedSelectedBack != null &&
                                flipT > 0.001) {
                              final rotY = flipT * math.pi;
                              final showBack = math.cos(rotY) < 0;
                              final flipMatrix = Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..rotateY(rotY);
                              faceWidget = Transform(
                                alignment: Alignment.center,
                                transform: flipMatrix,
                                child: showBack
                                    ? Transform(
                                        alignment: Alignment.center,
                                        transform: Matrix4.rotationY(math.pi),
                                        child: cachedSelectedBack,
                                      )
                                    : faceWidget,
                              );
                            }

                            final statusHalo = isCentered && sr > 0.02 && sr < 0.98
                                ? (_resultAnimType == WalletSyncAnim.success
                                    ? T.op(T.tealBright, 0.42 * math.sin(sr * math.pi))
                                    : _resultAnimType == WalletSyncAnim.failed
                                        ? T.op(T.red400, 0.45 * (1.0 - sr))
                                        : null)
                                : null;

                            return Positioned(
                              bottom: bottom - extraDy,
                              left: (availW - centerCardW) / 2.0 + dx + extraDx,
                              child: Opacity(
                                opacity: opacity,
                                child: Transform.rotate(
                                  angle: rotZ + extraRotZ,
                                  alignment: Alignment.bottomCenter,
                                  child: Transform.scale(
                                    scale: scale,
                                    alignment: Alignment.bottomCenter,
                                    child: Semantics(
                                      container: true,
                                      button: true,
                                      selected: isCentered,
                                      label: isCentered
                                          ? 'Active card ${item.label} ending in ${item.last4}'
                                          : 'Select ${item.label} ending in ${item.last4}',
                                      child: ExcludeSemantics(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _selectIndex(i),
                                          onDoubleTap: isCentered
                                              ? widget.onDoubleTapSelected
                                              : null,
                                          onLongPressStart: widget.onHoldSelected != null && isCentered
                                              ? (_) => _onHoldStart(i, safeSelected)
                                              : null,
                                          onLongPress: widget.onHoldSelected != null && isCentered
                                              ? () => _onHoldComplete(i, safeSelected)
                                              : null,
                                          onLongPressCancel: _onHoldCancel,
                                          child: Container(
                                            width: centerCardW,
                                            height: centerCardH,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: statusHalo != null
                                                  ? Border.all(
                                                      color: statusHalo,
                                                      width: 1.8,
                                                    )
                                                  : null,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: statusHalo ??
                                                      (isCentered
                                                          ? T.op(T.teal, 0.24)
                                                          : const Color(0x28091424)),
                                                  blurRadius:
                                                      isCentered ? 18 : 10,
                                                  offset: const Offset(0, 8),
                                                ),
                                              ],
                                            ),
                                            child: faceWidget,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),

                        // 3. Light, truly translucent frosted MagSafe front sleeve
                        Positioned(
                          bottom: 0,
                          child: cachedFrontPocket,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),

            if (widget.showLeatherPicker || widget.footerLeading != null) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: widget.footerLeading ??
                        Row(
                          children: [
                            ShipbitsMonoIcon(
                              name: MonoIconName.wallet,
                              size: 13.5,
                              active: widget.armed,
                              primaryColor: T.teal,
                              accentColor: T.tealMint,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                n > 1
                                    ? 'Swipe a card · Tap wallet for all ($n)'
                                    : 'Tap card to activate · Tap wallet for grid',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(11.5, w: T.w600, color: T.inkMuted),
                              ),
                            ),
                          ],
                        ),
                  ),
                  if (widget.showLeatherPicker) ...[
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final f in WalletLeatherFinish.values)
                          Semantics(
                            button: true,
                            selected: _effectiveLeather == f,
                            label: '${f.name} wallet leather',
                            child: GestureDetector(
                              onTap: () {
                                if (widget.onLeatherChanged != null) {
                                  widget.onLeatherChanged!(f);
                                } else {
                                  setState(() => _localLeather = f);
                                }
                              },
                              child: Container(
                                width: 17,
                                height: 17,
                                margin: const EdgeInsets.only(left: 5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: walletFinishPreviewGradient(f),
                                  border: Border.all(
                                    color: _effectiveLeather == f
                                        ? T.teal
                                        : Colors.white,
                                    width: _effectiveLeather == f ? 2.0 : 1.1,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x220F172A),
                                      blurRadius: 3,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ],
        );

        return AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _isOpen
                ? _buildExpandedGrid(cards, safeSelected)
                : sleeveWidget,
          ),
        );
      },
    );
  }
}

List<Color> _pocketGradientColors(WalletLeatherFinish f, bool isDark) {
  switch (f) {
    case WalletLeatherFinish.ocean:
      // Luminous translucent frosted teal -> sky gradient matching Activate button
      return isDark
          ? [
              T.tealLight.withValues(alpha: 0.34),
              T.teal.withValues(alpha: 0.40),
              T.sky.withValues(alpha: 0.44),
            ]
          : [
              const Color(0xFF7CF2DF).withValues(alpha: 0.42),
              const Color(0xFF47DFCA).withValues(alpha: 0.44),
              const Color(0xFF60C8FA).withValues(alpha: 0.48),
            ];
    case WalletLeatherFinish.obsidian:
      return isDark
          ? [
              const Color(0xFF94A3B8).withValues(alpha: 0.28),
              const Color(0xFF64748B).withValues(alpha: 0.34),
              const Color(0xFF475569).withValues(alpha: 0.38),
            ]
          : [
              const Color(0xFFF1F5F9).withValues(alpha: 0.56),
              const Color(0xFFE2E8F0).withValues(alpha: 0.52),
              const Color(0xFFCBD5E1).withValues(alpha: 0.56),
            ];
    case WalletLeatherFinish.brown:
      return isDark
          ? [
              const Color(0xFFD6B49B).withValues(alpha: 0.28),
              const Color(0xFFB8896A).withValues(alpha: 0.34),
              const Color(0xFF9C7254).withValues(alpha: 0.38),
            ]
          : [
              const Color(0xFFF5E6DA).withValues(alpha: 0.54),
              const Color(0xFFE7CEBA).withValues(alpha: 0.50),
              const Color(0xFFD8B89F).withValues(alpha: 0.54),
            ];
    case WalletLeatherFinish.blue:
      return isDark
          ? [
              const Color(0xFF93C5FD).withValues(alpha: 0.28),
              const Color(0xFF60A5FA).withValues(alpha: 0.34),
              const Color(0xFF38BDF8).withValues(alpha: 0.38),
            ]
          : [
              const Color(0xFFDBEAFE).withValues(alpha: 0.54),
              const Color(0xFFBFDBFE).withValues(alpha: 0.50),
              const Color(0xFF93C5FD).withValues(alpha: 0.54),
            ];
    case WalletLeatherFinish.tan:
      return isDark
          ? [
              const Color(0xFFF3DEC0).withValues(alpha: 0.26),
              const Color(0xFFE2C090).withValues(alpha: 0.32),
              const Color(0xFFC89B5B).withValues(alpha: 0.36),
            ]
          : [
              const Color(0xFFFAF0DF).withValues(alpha: 0.54),
              const Color(0xFFF2DFC0).withValues(alpha: 0.50),
              const Color(0xFFE6CBA0).withValues(alpha: 0.54),
            ];
  }
}

List<Color> _backplateGradientColors(WalletLeatherFinish f, bool isDark) {
  switch (f) {
    case WalletLeatherFinish.ocean:
      return isDark
          ? [
              T.teal.withValues(alpha: 0.22),
              T.sky.withValues(alpha: 0.28),
            ]
          : [
              const Color(0xFFA7F3E8).withValues(alpha: 0.38),
              const Color(0xFFBAE6FD).withValues(alpha: 0.42),
            ];
    case WalletLeatherFinish.obsidian:
      return isDark
          ? [
              const Color(0xFF475569).withValues(alpha: 0.24),
              const Color(0xFF334155).withValues(alpha: 0.30),
            ]
          : [
              const Color(0xFFF8FAFC).withValues(alpha: 0.44),
              const Color(0xFFCBD5E1).withValues(alpha: 0.44),
            ];
    case WalletLeatherFinish.brown:
      return isDark
          ? [
              const Color(0xFF9C7254).withValues(alpha: 0.24),
              const Color(0xFF7C563C).withValues(alpha: 0.30),
            ]
          : [
              const Color(0xFFF5E6DA).withValues(alpha: 0.42),
              const Color(0xFFD6B49B).withValues(alpha: 0.46),
            ];
    case WalletLeatherFinish.blue:
      return isDark
          ? [
              const Color(0xFF38BDF8).withValues(alpha: 0.22),
              const Color(0xFF2563EB).withValues(alpha: 0.28),
            ]
          : [
              const Color(0xFFE0F2FE).withValues(alpha: 0.42),
              const Color(0xFF93C5FD).withValues(alpha: 0.46),
            ];
    case WalletLeatherFinish.tan:
      return isDark
          ? [
              const Color(0xFFC89B5B).withValues(alpha: 0.22),
              const Color(0xFFA3793E).withValues(alpha: 0.28),
            ]
          : [
              const Color(0xFFFEF3C7).withValues(alpha: 0.40),
              const Color(0xFFE6CBA0).withValues(alpha: 0.46),
            ];
  }
}

class _MagSafePocketClipper extends CustomClipper<Path> {
  const _MagSafePocketClipper();

  @override
  Path getClip(Size size) {
    final sx = size.width / 454.0;
    final sy = size.height / 248.0;
    final m = Matrix4.diagonal3Values(sx, sy, 1.0);
    return _ShipbitsLeatherPainter._cachedPocketPath.transform(m.storage);
  }

  @override
  bool shouldReclip(_MagSafePocketClipper oldClipper) => false;
}

class _MagSafeShadowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 454.0;
    final sy = size.height / 248.0;
    canvas.save();
    canvas.scale(sx, sy);
    canvas.drawShadow(
      _ShipbitsLeatherPainter._cachedPocketPath,
      const Color(0x1E0B2438),
      12,
      true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MagSafeShadowPainter oldDelegate) => false;
}

class _ShipbitsLeatherPainter extends CustomPainter {
  final bool front;
  final WalletLeatherFinish finish;
  final bool isDark;
  final double frostVeilBoost;

  _ShipbitsLeatherPainter({
    required this.front,
    required this.finish,
    required this.isDark,
    this.frostVeilBoost = 0.0,
  });

  static final Path _cachedBackPath = _buildBackPath();
  static final Path _cachedPocketPath = _buildPocketPath();
  static final Path _cachedBackSeamDashed =
      _prebuildDashedPath(_buildBackSeamPath(), 7.5, 6.0);
  static final Path _cachedPocketSeamDashed =
      _prebuildDashedPath(_buildPocketSeamPath(), 7.5, 6.0);

  @override
  void paint(Canvas canvas, Size size) {
    final vw = front ? 454.0 : 442.0;
    final vh = front ? 248.0 : 326.0;
    final sx = size.width / vw;
    final sy = size.height / vh;

    canvas.save();
    canvas.scale(sx, sy);

    final outline = front ? _cachedPocketPath : _cachedBackPath;
    final dashedSeam = front ? _cachedPocketSeamDashed : _cachedBackSeamDashed;
    final rawColors = front
        ? _pocketGradientColors(finish, isDark)
        : _backplateGradientColors(finish, isDark);
    final colors = (front && frostVeilBoost > 0.001)
        ? [
            for (final c in rawColors)
              c.withValues(
                alpha: (c.a + 0.22 * frostVeilBoost).clamp(0.0, 0.84),
              ),
          ]
        : rawColors;

    if (!front) {
      canvas.drawShadow(outline, const Color(0x1A0B2438), 10, true);
    }

    // Airy, genuinely translucent frosted glass surface so underlying cards blur cleanly
    final glassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
        stops: front ? const [0.0, 0.50, 1.0] : const [0.0, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, vw, vh));
    canvas.drawPath(outline, glassPaint);

    // Subtle specular glass highlight along the rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.36 : 0.88),
          Colors.white.withValues(alpha: isDark ? 0.14 : 0.38),
          Colors.white.withValues(alpha: isDark ? 0.08 : 0.20),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, vw, vh));
    canvas.drawPath(outline, rimPaint);

    // Whisper-subtle dashed perimeter stitch
    canvas.drawPath(
      dashedSeam,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: isDark ? 0.18 : 0.36),
    );

    canvas.restore();
  }

  static Path _prebuildDashedPath(
    Path path,
    double dashLength,
    double gapLength,
  ) {
    final result = Path();
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = math.min(dist + dashLength, metric.length);
        result.addPath(metric.extractPath(dist, end), Offset.zero);
        dist = end + gapLength;
      }
    }
    return result;
  }

  static Path _buildBackPath() => Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 3, 436, 320),
        const Radius.circular(42),
      ),
    );

  static Path _buildBackSeamPath() => Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 14, 414, 298),
        const Radius.circular(32),
      ),
    );

  static Path _buildPocketPath() => Path()
    ..moveTo(6, 36)
    ..quadraticBezierTo(6, 8, 36, 8)
    ..lineTo(148, 8)
    ..cubicTo(176, 8, 184, 34, 227, 34)
    ..cubicTo(270, 34, 278, 8, 306, 8)
    ..lineTo(418, 8)
    ..quadraticBezierTo(448, 8, 448, 36)
    ..lineTo(444, 202)
    ..quadraticBezierTo(442, 244, 400, 244)
    ..lineTo(54, 244)
    ..quadraticBezierTo(12, 244, 10, 202)
    ..close();

  static Path _buildPocketSeamPath() => Path()
    ..moveTo(16, 40)
    ..quadraticBezierTo(16, 18, 38, 18)
    ..lineTo(144, 18)
    ..cubicTo(172, 18, 182, 44, 227, 44)
    ..cubicTo(272, 44, 282, 18, 310, 18)
    ..lineTo(416, 18)
    ..quadraticBezierTo(438, 18, 438, 40)
    ..lineTo(434, 199)
    ..quadraticBezierTo(432, 234, 398, 234)
    ..lineTo(56, 234)
    ..quadraticBezierTo(22, 234, 20, 199)
    ..close();

  @override
  bool shouldRepaint(_ShipbitsLeatherPainter old) =>
      old.front != front ||
      old.finish != finish ||
      old.isDark != isDark ||
      (old.frostVeilBoost - frostVeilBoost).abs() > 0.002;
}
