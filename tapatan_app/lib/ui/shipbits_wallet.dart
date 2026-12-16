import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'shipbits_icons.dart';
import 'tokens.dart';

enum WalletLeatherFinish {
  ocean,
  obsidian,
  brown,
  blue,
  tan,
}

enum ShipbitsWalletView {
  closed,
  open,
  inspecting,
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

/// Port of Shipbits' interactive `Wallet` component (`https://shipbits.dev/library/wallet`)
/// with authentic hinged stitched pocket, 2-card side-by-side fanned selection,
/// drag/tap inspection, multi-page paging, and tactile leather finishes.
class ShipbitsWallet extends StatefulWidget {
  final List<ShipbitsWalletItem> cards;
  final int selectedIndex;
  final ValueChanged<int> onSelectCard;
  final VoidCallback? onDoubleTapSelected;
  final ShipbitsWalletView initialView;
  final WalletLeatherFinish initialLeather;

  const ShipbitsWallet({
    super.key,
    required this.cards,
    required this.selectedIndex,
    required this.onSelectCard,
    this.onDoubleTapSelected,
    this.initialView = ShipbitsWalletView.open,
    this.initialLeather = WalletLeatherFinish.ocean,
  });

  @override
  State<ShipbitsWallet> createState() => _ShipbitsWalletState();
}

class _ShipbitsWalletState extends State<ShipbitsWallet>
    with TickerProviderStateMixin {
  static const int _visibleCount = 2;

  late ShipbitsWalletView _view;
  late int _inspectedLocalIdx;
  late int _pageStart;
  late WalletLeatherFinish _leather;

  /// `0.0` = closed, `1.0` = open/inspecting
  late final AnimationController _openCtrl;

  /// `0.0` = closed/open, `1.0` = inspecting selected card
  late final AnimationController _inspectCtrl;

  final Map<int, double> _cardDragY = {};

  static const _spring = SpringDescription(
    mass: 0.95,
    stiffness: 275,
    damping: 27,
  );

  @override
  void initState() {
    super.initState();
    _leather = widget.initialLeather;
    _view = widget.cards.isEmpty ? ShipbitsWalletView.closed : widget.initialView;
    _pageStart = _pageStartFor(widget.selectedIndex, widget.cards.length);
    _inspectedLocalIdx = (widget.selectedIndex - _pageStart).clamp(0, 1);

    _openCtrl = AnimationController.unbounded(
      vsync: this,
      value: _view == ShipbitsWalletView.closed ? 0.0 : 1.0,
    );
    _inspectCtrl = AnimationController.unbounded(
      vsync: this,
      value: _view == ShipbitsWalletView.inspecting ? 1.0 : 0.0,
    );
  }

  int _lastPage(int len) => math.max(0, len - _visibleCount);

  int _pageStartFor(int selected, int len) {
    if (len <= _visibleCount) return 0;
    final maxStart = _lastPage(len);
    return selected.clamp(0, maxStart);
  }

  @override
  void didUpdateWidget(ShipbitsWallet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.cards.length != widget.cards.length) {
      final len = widget.cards.length;
      if (len == 0) {
        _setView(ShipbitsWalletView.closed);
        return;
      }
      final safeIdx = widget.selectedIndex.clamp(0, len - 1);
      if (safeIdx < _pageStart || safeIdx >= _pageStart + _visibleCount) {
        _pageStart = _pageStartFor(safeIdx, len);
      }
      _inspectedLocalIdx = (safeIdx - _pageStart).clamp(0, _visibleCount - 1);
    }
  }

  @override
  void dispose() {
    _openCtrl.dispose();
    _inspectCtrl.dispose();
    super.dispose();
  }

  void _drive(AnimationController ctrl, double target) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      ctrl.value = target;
      return;
    }
    ctrl.animateWith(SpringSimulation(_spring, ctrl.value, target, 0));
  }

  void _setView(ShipbitsWalletView next, {int? inspectLocal}) {
    setState(() {
      _view = next;
      if (inspectLocal != null) {
        _inspectedLocalIdx = inspectLocal;
      }
    });
    switch (next) {
      case ShipbitsWalletView.closed:
        // Tuck card slightly ahead of closing the pocket (better-animations choreography).
        _drive(_inspectCtrl, 0.0);
        _drive(_openCtrl, 0.0);
        break;
      case ShipbitsWalletView.open:
        _drive(_openCtrl, 1.0);
        _drive(_inspectCtrl, 0.0);
        break;
      case ShipbitsWalletView.inspecting:
        _drive(_openCtrl, 1.0);
        _drive(_inspectCtrl, 1.0);
        break;
    }
  }

  void _togglePocket() {
    if (_view == ShipbitsWalletView.closed) {
      _setView(ShipbitsWalletView.open);
    } else {
      _setView(ShipbitsWalletView.closed);
    }
  }

  void _onCardTapped(int localIdx, int globalIdx) {
    if (_view == ShipbitsWalletView.closed) {
      _setView(ShipbitsWalletView.open);
      return;
    }
    if (_view == ShipbitsWalletView.inspecting &&
        _inspectedLocalIdx == localIdx) {
      _setView(ShipbitsWalletView.open);
      return;
    }
    widget.onSelectCard(globalIdx);
    _setView(ShipbitsWalletView.inspecting, inspectLocal: localIdx);
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    if (cards.isEmpty) {
      return const SizedBox.shrink();
    }

    final lastPage = _lastPage(cards.length);
    final start = _pageStart.clamp(0, lastPage);
    final visible = cards.sublist(
      start,
      math.min(cards.length, start + _visibleCount),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite ? constraints.maxWidth : 340.0;
        final baseW = math.min(278.0, availW * 0.84);
        final frameH = baseW * (412.0 / 454.0);
        final pocketH = baseW * (266.0 / 454.0);
        final backH = baseW * (344.0 / 442.0) * 0.88;

        // Sizing for cards inside pocket vs fanned out side-by-side
        final closedCardW = baseW * 0.86;
        final spreadCardW = visible.length == 2
            ? math.min(baseW * 0.56, (availW - 14.0) / 2.0)
            : math.min(baseW * 0.86, availW * 0.82);
        final inspectCardW = math.min(availW * 0.90, 294.0);

        final inspectCardH = inspectCardW / 1.586;
        final stageH = math.max(frameH + 26.0, inspectCardH + pocketH * 0.58);

        final open = _view != ShipbitsWalletView.closed;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: availW,
              height: stageH,
              child: AnimatedBuilder(
                animation: Listenable.merge([_openCtrl, _inspectCtrl]),
                builder: (context, _) {
                  final openT = _openCtrl.value.clamp(0.0, 1.15);
                  final inspectT = _inspectCtrl.value.clamp(0.0, 1.15);
                  final openClamped = openT.clamp(0.0, 1.0);
                  final inspectClamped = inspectT.clamp(0.0, 1.0);

                  // Front pocket tilts forward in 3D when open (-68.5 deg matches Shipbits).
                  final pocketAngle = (-68.5 * math.pi / 180.0) * openT;

                  // Shrink pocket width gently to frame centered cards smoothly when open.
                  final pocketScaleW = visible.length == 2
                      ? 1.0 - 0.14 * openClamped * (1.0 - inspectClamped)
                      : 1.0;

                  // Build cards list in painter stack order (selected/inspected on top).
                  final indices = List<int>.generate(visible.length, (i) => i);
                  indices.sort((a, b) {
                    final aSel = (_view == ShipbitsWalletView.inspecting &&
                            a == _inspectedLocalIdx) ||
                        (start + a == widget.selectedIndex);
                    final bSel = (_view == ShipbitsWalletView.inspecting &&
                            b == _inspectedLocalIdx) ||
                        (start + b == widget.selectedIndex);
                    if (aSel == bSel) return a.compareTo(b);
                    return aSel ? 1 : -1;
                  });

                  return Stack(
                    alignment: Alignment.bottomCenter,
                    clipBehavior: Clip.none,
                    children: [
                      // 1. Back leather lining
                      Positioned(
                        bottom: 4,
                        child: Transform.scale(
                          scaleX: pocketScaleW,
                          alignment: Alignment.bottomCenter,
                          child: SizedBox(
                            width: baseW * 0.975,
                            height: backH,
                            child: CustomPaint(
                              painter: _ShipbitsLeatherPainter(
                                front: false,
                                finish: _leather,
                                openFactor: openClamped,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 2. Payment cards (rendered behind front pocket in closed state,
                      // rising & fanning cleanly above pocket edge when open/inspecting).
                      for (final localIdx in indices)
                        Builder(builder: (_) {
                          final item = visible[localIdx];
                          final globalIdx = start + localIdx;
                          final isSelectedGlobal = globalIdx == widget.selectedIndex;
                          final isInspected = localIdx == _inspectedLocalIdx;

                          // Position math following Shipbits cardPosition():
                          // Closed: stacked inside pocket (idx 0 slightly higher, idx 1 lower)
                          final closedBottom =
                              pocketH * (localIdx == visible.length - 1 ? 0.34 : 0.44);
                          final closedDx = 0.0;

                          // Open: fanned left & right side-by-side cleanly inside availW
                          final spreadGap = 10.0;
                          final spreadDx = visible.length == 1
                              ? 0.0
                              : (localIdx == 0
                                  ? -(spreadCardW / 2 + spreadGap / 2)
                                  : (spreadCardW / 2 + spreadGap / 2));
                          final openBottom = pocketH * 0.50;

                          // Inspecting: focal card pops up & centers; sibling recesses smoothly
                          final targetDx = (spreadDx * openT) * (1.0 - inspectT) +
                              (isInspected ? 0.0 : spreadDx * 0.35 * inspectT);
                          final curW = _lerp3(
                            closedCardW,
                            spreadCardW,
                            isInspected ? inspectCardW : spreadCardW * 0.88,
                            openT,
                            inspectT,
                          );
                          final curH = curW / 1.586;
                          final targetBottom = _lerp3(
                                closedBottom,
                                openBottom,
                                isInspected
                                    ? math.max(pocketH * 0.56, stageH - curH - 8.0)
                                    : pocketH * 0.42,
                                openT,
                                inspectT,
                              ) -
                              (_cardDragY[localIdx] ?? 0.0);

                          final cardOpacity = (!isInspected && inspectClamped > 0.05)
                              ? (1.0 - inspectClamped * 0.92).clamp(0.0, 1.0)
                              : 1.0;

                          return Positioned(
                            bottom: targetBottom.clamp(6.0, stageH),
                            child: Transform.translate(
                              offset: Offset(
                                closedDx * (1.0 - openClamped) + targetDx,
                                0,
                              ),
                              child: Opacity(
                                opacity: cardOpacity,
                                child: IgnorePointer(
                                  ignoring: cardOpacity < 0.2,
                                  child: Semantics(
                                    button: true,
                                    selected: isSelectedGlobal,
                                    label: _view == ShipbitsWalletView.closed
                                        ? 'Open wallet with ${item.label}'
                                        : isInspected && _view == ShipbitsWalletView.inspecting
                                            ? 'Return ${item.label}'
                                            : 'Select ${item.label} ending in ${item.last4}',
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _onCardTapped(localIdx, globalIdx),
                                      onDoubleTap: isInspected &&
                                              _view == ShipbitsWalletView.inspecting
                                          ? widget.onDoubleTapSelected
                                          : null,
                                      onVerticalDragUpdate: (d) {
                                        if (_view == ShipbitsWalletView.closed) return;
                                        setState(() {
                                          final cur = (_cardDragY[localIdx] ?? 0.0) + d.delta.dy;
                                          _cardDragY[localIdx] = cur.clamp(-54.0, 54.0);
                                        });
                                      },
                                      onVerticalDragEnd: (_) {
                                        final dy = _cardDragY[localIdx] ?? 0.0;
                                        setState(() => _cardDragY[localIdx] = 0.0);
                                        if (dy < -18) {
                                          widget.onSelectCard(globalIdx);
                                          _setView(
                                            ShipbitsWalletView.inspecting,
                                            inspectLocal: localIdx,
                                          );
                                        } else if (dy > 18) {
                                          _setView(
                                            _view == ShipbitsWalletView.inspecting
                                                ? ShipbitsWalletView.open
                                                : ShipbitsWalletView.closed,
                                          );
                                        }
                                      },
                                      onVerticalDragCancel: () {
                                        if (_cardDragY[localIdx] != 0.0) {
                                          setState(() => _cardDragY[localIdx] = 0.0);
                                        }
                                      },
                                      child: Container(
                                        width: curW,
                                        height: curH,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(18),
                                          boxShadow: [
                                            BoxShadow(
                                              color: isSelectedGlobal
                                                  ? T.op(T.teal, 0.28)
                                                  : const Color(0x3D091424),
                                              blurRadius: isSelectedGlobal ? 20 : 12,
                                              offset: const Offset(0, 8),
                                            ),
                                          ],
                                        ),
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
                                            if (isSelectedGlobal &&
                                                _view == ShipbitsWalletView.open)
                                              Positioned(
                                                top: 8,
                                                right: 8,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 7, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xB309131F),
                                                    borderRadius: BorderRadius.circular(99),
                                                  ),
                                                  child: Text(
                                                    'ACTIVE',
                                                    style: T.mono(
                                                      8.5,
                                                      w: T.w700,
                                                      color: T.tealMint,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),

                      // 3. Hinged Front Leather Pocket + Clasp Pill + Prev/Next Buttons
                      Positioned(
                        bottom: 0,
                        child: SizedBox(
                          width: baseW * pocketScaleW,
                          height: pocketH,
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              IgnorePointer(
                                child: Transform(
                                  alignment: Alignment.bottomCenter,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.0018)
                                    ..rotateX(pocketAngle),
                                  child: CustomPaint(
                                    size: Size(baseW * pocketScaleW, pocketH),
                                    painter: _ShipbitsLeatherPainter(
                                      front: true,
                                      finish: _leather,
                                      openFactor: openClamped,
                                    ),
                                  ),
                                ),
                              ),

                              // Hit target constrained strictly to visible folded leather footprint + clasp pill
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: open ? pocketH * 0.46 : pocketH,
                                child: Semantics(
                                  button: true,
                                  toggled: open,
                                  label: open ? 'Close wallet' : 'Open wallet',
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _togglePocket,
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              ),

                              // Frosted floating Open/Close toggle pill (visual mirrors pocket state)
                              Positioned(
                                top: pocketH * (0.48 + 0.24 * openClamped),
                                child: IgnorePointer(
                                  child: ExcludeSemantics(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(99),
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 13, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: const Color(0x78070D16),
                                            borderRadius: BorderRadius.circular(99),
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.36),
                                              width: 0.9,
                                            ),
                                            boxShadow: const [
                                              BoxShadow(
                                                color: Color(0x40050A14),
                                                blurRadius: 10,
                                                offset: Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              AnimatedSwitcher(
                                                duration: const Duration(milliseconds: 180),
                                                child: Text(
                                                  open ? 'close' : 'open',
                                                  key: ValueKey(open ? 'close' : 'open'),
                                                  style: T.text(
                                                    12,
                                                    w: T.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              AnimatedRotation(
                                                turns: open ? 0.5 : 0.0,
                                                duration: const Duration(milliseconds: 260),
                                                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                                                child: const Icon(
                                                  Icons.arrow_outward_rounded,
                                                  size: 13,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Paging controls when > 2 cards and wallet is open
                              if (open && lastPage > 0)
                                Positioned(
                                  bottom: 10,
                                  left: 12,
                                  right: 12,
                                  child: Opacity(
                                    opacity: openClamped,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _WalletPageBtn(
                                          icon: Icons.chevron_left_rounded,
                                          label: 'Previous cards',
                                          enabled: start > 0,
                                          onTap: () {
                                            setState(() {
                                              _pageStart = (start - 1).clamp(0, lastPage);
                                              _view = ShipbitsWalletView.open;
                                            });
                                            _drive(_inspectCtrl, 0.0);
                                          },
                                        ),
                                        _WalletPageBtn(
                                          icon: Icons.chevron_right_rounded,
                                          label: 'Next cards',
                                          enabled: start < lastPage,
                                          onTap: () {
                                            setState(() {
                                              _pageStart = (start + 1).clamp(0, lastPage);
                                              _view = ShipbitsWalletView.open;
                                            });
                                            _drive(_inspectCtrl, 0.0);
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 10),
            // Hint & Leather Finish Picker Strip
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      ShipbitsMonoIcon(
                        name: MonoIconName.wallet,
                        size: 14,
                        active: _view != ShipbitsWalletView.closed,
                        primaryColor: T.teal,
                        accentColor: T.tealMint,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _view == ShipbitsWalletView.closed
                              ? 'Tap wallet to fan out cards'
                              : _view == ShipbitsWalletView.open
                                  ? 'Tap or drag a card up to select'
                                  : 'Tap card or pull down to browse wallet',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.text(11.5, w: T.w600, color: T.inkMuted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final f in WalletLeatherFinish.values)
                      Semantics(
                        button: true,
                        selected: _leather == f,
                        label: '${f.name} wallet leather',
                        child: GestureDetector(
                          onTap: () => setState(() => _leather = f),
                          child: Container(
                            width: 18,
                            height: 18,
                            margin: const EdgeInsets.only(left: 5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _finishBaseColor(f),
                              border: Border.all(
                                color: _leather == f ? T.teal : Colors.white,
                                width: _leather == f ? 2.0 : 1.2,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x260F172A),
                                  blurRadius: 4,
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
            ),
          ],
        );
      },
    );
  }

  double _lerp3(double closedV, double openV, double inspectV, double openT, double inspectT) {
    final base = closedV + (openV - closedV) * openT;
    return base + (inspectV - base) * inspectT;
  }
}

class _WalletPageBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _WalletPageBtn({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: enabled ? 0.34 : 0.14),
          ),
          child: Icon(
            icon,
            size: 22,
            color: Colors.white.withValues(alpha: enabled ? 1.0 : 0.32),
          ),
        ),
      ),
    );
  }
}

Color _finishBaseColor(WalletLeatherFinish f) => switch (f) {
      WalletLeatherFinish.ocean => const Color(0xFF0E6472),
      WalletLeatherFinish.obsidian => const Color(0xFF283244),
      WalletLeatherFinish.brown => const Color(0xFF723E3A),
      WalletLeatherFinish.blue => const Color(0xFF477EE6),
      WalletLeatherFinish.tan => const Color(0xFFC97538),
    };

class _ShipbitsLeatherPainter extends CustomPainter {
  final bool front;
  final WalletLeatherFinish finish;
  final double openFactor;

  _ShipbitsLeatherPainter({
    required this.front,
    required this.finish,
    required this.openFactor,
  });

  Color _tint(Color base, double lightPercent) {
    if (lightPercent > 0) {
      return Color.lerp(base, Colors.white, lightPercent.clamp(0.0, 1.0))!;
    }
    return Color.lerp(base, Colors.black, (-lightPercent).clamp(0.0, 1.0))!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final vw = front ? 454.0 : 442.0;
    final vh = front ? 266.0 : 344.0;
    final sx = size.width / vw;
    final sy = size.height / vh;

    canvas.save();
    canvas.scale(sx, sy);

    final base = _finishBaseColor(finish);
    final darken = front ? (openFactor * 0.16) : 0.0;
    final effectiveBase = darken > 0
        ? Color.lerp(base, Colors.black, darken)!
        : base;

    final outline = front ? _pocketPath() : _backPath();
    final seam = front ? _seamPath() : _backSeamPath();

    // Soft cast shadow behind leather panel
    canvas.drawShadow(outline, const Color(0x52091424), front ? 12 : 16, true);

    // 1. Leather hide fill (Radial gradient top-left to bottom-right)
    final hidePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.86, -0.96),
        radius: 1.65,
        colors: [
          _tint(effectiveBase, front ? 0.16 : 0.04),
          effectiveBase,
          _tint(effectiveBase, front ? -0.22 : -0.40),
        ],
        stops: const [0.0, 0.46, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, vw, vh));
    canvas.drawPath(outline, hidePaint);

    // 2. Dark burnished leather edge stroke
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: const Alignment(-0.4, 1.0),
        colors: [
          _tint(effectiveBase, -0.38),
          _tint(effectiveBase, -0.14),
          _tint(effectiveBase, -0.56),
        ],
        stops: const [0.0, 0.42, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, vw, vh));
    canvas.drawPath(outline, edgePaint);

    // 3. Top specular leather rim bevel
    canvas.save();
    canvas.translate(0, 1);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomLeft,
        colors: [
          _tint(effectiveBase, 0.80).withValues(alpha: 0.50),
          _tint(effectiveBase, 0.60).withValues(alpha: 0.14),
          _tint(effectiveBase, -0.78).withValues(alpha: 0.44),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, vw, vh));
    canvas.drawPath(outline, rimPaint);
    canvas.restore();

    // 4. Stitched dashed saddle-seam
    final seamColor = _tint(base, 0.65).withValues(alpha: 0.56);
    _drawDashedPath(
      canvas,
      seam,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..color = seamColor,
      dashLength: 8.5,
      gapLength: 6.0,
    );

    // 5. Front embossed leather snap clasp
    if (front) {
      canvas.drawCircle(
        const Offset(227, 131),
        38.5,
        Paint()..color = _tint(base, 0.53).withValues(alpha: 0.28),
      );
      canvas.drawCircle(
        const Offset(227, 129),
        38.0,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, 0.2),
            radius: 0.72,
            colors: [
              _tint(effectiveBase, -0.25),
              _tint(effectiveBase, -0.34),
              _tint(effectiveBase, -0.56),
              _tint(effectiveBase, -0.68),
            ],
            stops: const [0.0, 0.76, 0.94, 1.0],
          ).createShader(Rect.fromCircle(center: const Offset(227, 129), radius: 38)),
      );
    }

    canvas.restore();
  }

  static void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint, {
    required double dashLength,
    required double gapLength,
  }) {
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = math.min(dist + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist = end + gapLength;
      }
    }
  }

  static Path _backPath() => Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 3, 436, 338),
        const Radius.circular(43),
      ),
    );

  static Path _backSeamPath() => Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 14, 414, 316),
        const Radius.circular(32),
      ),
    );

  static Path _pocketPath() => Path()
    ..moveTo(4, 77)
    ..quadraticBezierTo(3, 31, 49, 31)
    ..lineTo(113, 31)
    ..cubicTo(137, 31, 137, 3, 164, 3)
    ..lineTo(291, 3)
    ..cubicTo(318, 3, 318, 31, 342, 31)
    ..lineTo(406, 31)
    ..quadraticBezierTo(452, 31, 450, 77)
    ..lineTo(445, 218)
    ..quadraticBezierTo(443, 263, 398, 263)
    ..lineTo(55, 263)
    ..quadraticBezierTo(10, 263, 9, 218)
    ..close();

  static Path _seamPath() => Path()
    ..moveTo(16, 78)
    ..quadraticBezierTo(15, 44, 49, 44)
    ..lineTo(114, 44)
    ..cubicTo(143, 44, 144, 16, 165, 16)
    ..lineTo(290, 16)
    ..cubicTo(311, 16, 312, 44, 341, 44)
    ..lineTo(405, 44)
    ..quadraticBezierTo(439, 44, 438, 78)
    ..lineTo(433, 217)
    ..quadraticBezierTo(431, 251, 397, 251)
    ..lineTo(56, 251)
    ..quadraticBezierTo(22, 251, 21, 217)
    ..close();

  @override
  bool shouldRepaint(_ShipbitsLeatherPainter old) =>
      old.front != front ||
      old.finish != finish ||
      (old.openFactor - openFactor).abs() > 0.004;
}
