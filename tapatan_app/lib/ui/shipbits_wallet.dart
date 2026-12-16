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

/// Interactive frosted MagSafe sleeve wallet shared across Home (single large
/// hero card) and Cards (smooth shrink-into-orbit multi-card wheel) with real
/// blurred translucent glass pocket overlay.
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
    this.showLeatherPicker = true,
    this.singleCardHero = false,
    this.animateFromHero = false,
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

  double _dragAccumDx = 0;

  static const _wheelSpring = SpringDescription(
    mass: 0.85,
    stiffness: 320,
    damping: 30,
  );

  static const _liftSpring = SpringDescription(
    mass: 0.9,
    stiffness: 290,
    damping: 26,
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
      duration: const Duration(milliseconds: 480),
      value: widget.animateFromHero ? 0.0 : 1.0,
    );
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
    if (!oldWidget.animateFromHero && widget.animateFromHero) {
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduce) {
        _morphCtrl.value = 1.0;
      } else {
        _morphCtrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _wheelCtrl.dispose();
    _liftCtrl.dispose();
    _morphCtrl.dispose();
    super.dispose();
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
    if (safeIdx == currentIdx || widget.singleCardHero) {
      widget.onTapSelected?.call();
      return;
    }
    final targetVal = _wheelCtrl.value +
        _shortestDelta(_wheelCtrl.value, safeIdx, len);
    _drive(_wheelCtrl, targetVal, _wheelSpring);
    widget.onSelectCard(safeIdx);
  }

  void _onHorizontalDragStart(DragStartDetails _) {
    if (widget.cards.length <= 1 || widget.singleCardHero) return;
    _wheelCtrl.stop();
    _dragAccumDx = 0;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails d, double availW) {
    final len = widget.cards.length;
    if (len <= 1 || widget.singleCardHero) return;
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
    if (len <= 1 || widget.singleCardHero) return;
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

  @override
  Widget build(BuildContext context) {
    final rawCards = widget.cards;
    if (rawCards.isEmpty) {
      return const SizedBox.shrink();
    }

    final rawSelected = widget.selectedIndex.clamp(0, rawCards.length - 1);
    final cards = widget.singleCardHero
        ? [rawCards[rawSelected]]
        : rawCards;
    final safeSelected = widget.singleCardHero ? 0 : rawSelected;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 340.0;
        final n = cards.length;
        final isHeroSingle = widget.singleCardHero || n == 1;

        final pocketW = isHeroSingle
            ? math.min(324.0, availW * 0.98)
            : math.min(314.0, availW * 0.96);
        final pocketH = pocketW * 0.50;
        final backW = pocketW * 0.97;
        final backH = pocketW * 0.69;

        final cardW = widget.singleCardHero
            ? math.min(availW * 0.90, 304.0)
            : (n == 1
                ? math.min(availW * 0.86, 286.0)
                : math.min(availW * 0.56, 186.0));
        final cardH = cardW / 1.586;

        final maxFocusH = cardH * (n > 1 ? 1.12 : 1.0);
        final stageH = math.max(
          backH + 22.0,
          pocketH * 0.68 + maxFocusH + (widget.armed ? 28.0 : 18.0),
        );

        final stepAngle = n <= 1
            ? 0.0
            : (n == 2
                ? 0.58
                : (n == 3
                    ? 0.54
                    : (1.56 / math.min(n, 5)).clamp(0.38, 0.46)));
        final arcRadiusX = math.min(availW * 0.58, 200.0);
        final arcDropY = math.min(availW * 0.22, 68.0);

        return Column(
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
                  animation:
                      Listenable.merge([_wheelCtrl, _liftCtrl, _morphCtrl]),
                  builder: (context, _) {
                    final wheelPos =
                        widget.singleCardHero ? 0.0 : _wheelCtrl.value;
                    final liftT = _liftCtrl.value.clamp(0.0, 1.15);
                    final morphRaw =
                        const Cubic(0.22, 1.0, 0.36, 1.0).transform(
                      _morphCtrl.value.clamp(0.0, 1.0),
                    );
                    final isShrinkToOrbit =
                        !widget.singleCardHero && n > 1 && widget.animateFromHero;
                    final morphT = isShrinkToOrbit ? morphRaw : 1.0;

                    final visibleEntries = <({
                      int index,
                      double rel,
                      double absRel,
                    })>[];
                    for (var i = 0; i < n; i++) {
                      final rel = _relativeDelta(i, wheelPos, n);
                      final absRel = rel.abs();
                      if (absRel <= 2.45) {
                        visibleEntries.add(
                          (index: i, rel: rel, absRel: absRel),
                        );
                      }
                    }

                    // Render furthest-around-the-arc cards first, active centered card last (on top)
                    visibleEntries.sort((a, b) => b.absRel.compareTo(a.absRel));

                    return Stack(
                      alignment: Alignment.bottomCenter,
                      clipBehavior: Clip.none,
                      children: [
                        // 1. Backplate of frosted MagSafe sleeve (RepaintBoundary cached)
                        Positioned(
                          bottom: 4,
                          child: RepaintBoundary(
                            child: SizedBox(
                              width: backW,
                              height: backH,
                              child: CustomPaint(
                                isComplex: true,
                                painter: _ShipbitsLeatherPainter(
                                  front: false,
                                  finish: _effectiveLeather,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 2. Card(s) in single hero view or shrinking into circular multi-card orbit
                        for (final entry in visibleEntries)
                          Builder(builder: (_) {
                            final i = entry.index;
                            final rel = entry.rel;
                            final dist = entry.absRel;
                            final item = cards[i];

                            final theta = rel * stepAngle * morphT;
                            final dx = math.sin(theta) * arcRadiusX * morphT;
                            final circDrop =
                                (1.0 - math.cos(theta)) * arcDropY * morphT;
                            final rotZ = theta * 0.62;
                            final focusFrac = (1.0 - dist).clamp(0.0, 1.0);
                            final homeHeroRatio =
                                (math.min(availW * 0.90, 304.0) / cardW)
                                    .clamp(1.0, 1.48);
                            final shrinkScale = isShrinkToOrbit
                                ? lerpDouble(homeHeroRatio, 1.0, morphT)!
                                : (widget.singleCardHero &&
                                        widget.animateFromHero
                                    ? lerpDouble(0.92, 1.0, morphRaw)!
                                    : 1.0);
                            final orbitScale = n > 1
                                ? ((1.0 - dist * 0.14).clamp(0.68, 1.0) +
                                    focusFrac * 0.08)
                                : 1.0;
                            final scale =
                                focusFrac > 0.5 ? orbitScale * shrinkScale : orbitScale;
                            final focusLift = focusFrac *
                                (widget.singleCardHero
                                    ? (16.0 + 18.0 * liftT)
                                    : (12.0 + 18.0 * liftT));
                            final bottom =
                                (pocketH * 0.66 + focusLift - circDrop)
                                    .clamp(pocketH * 0.28, stageH - 20.0);
                            final baseOpacity = dist <= 1.55
                                ? 1.0
                                : (1.0 - (dist - 1.55) * 0.65).clamp(0.0, 1.0);
                            final siblingFade = isShrinkToOrbit &&
                                    i != safeSelected
                                ? morphT.clamp(0.0, 1.0)
                                : 1.0;
                            final opacity = baseOpacity * siblingFade;
                            final isCentered = i == safeSelected && dist < 0.35;

                            return Positioned(
                              bottom: bottom,
                              left: (availW - cardW) / 2.0 + dx,
                              child: Opacity(
                                opacity: opacity,
                                child: Transform.rotate(
                                  angle: rotZ,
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
                                          child: RepaintBoundary(
                                            child: Container(
                                              width: cardW,
                                              height: cardH,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: isCentered
                                                        ? T.op(T.teal, 0.22)
                                                        : const Color(0x28091424),
                                                    blurRadius:
                                                        isCentered ? 18 : 10,
                                                    offset: const Offset(0, 8),
                                                  ),
                                                ],
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.contain,
                                                child: SizedBox(
                                                  width: 280,
                                                  height: 176.5,
                                                  child: item.builder(context),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),

                        // 3. Light frosted translucent blurred MagSafe front sleeve
                        Positioned(
                          bottom: 0,
                          child: SizedBox(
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
                                IgnorePointer(
                                  child: ClipPath(
                                    clipper: const _MagSafePocketClipper(),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: 20,
                                        sigmaY: 20,
                                      ),
                                      child: RepaintBoundary(
                                        child: CustomPaint(
                                          isComplex: true,
                                          painter: _ShipbitsLeatherPainter(
                                            front: true,
                                            finish: _effectiveLeather,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.pocketOverlay != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        20, 26, 20, 14),
                                    child: widget.pocketOverlay!,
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
                                n > 1 && !widget.singleCardHero
                                    ? 'Swipe or tap a card along the arc ($n)'
                                    : 'Tap card to activate & pay',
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
                                  color: _finishBaseColor(f),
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
      },
    );
  }
}

Color _finishBaseColor(WalletLeatherFinish f) => switch (f) {
      WalletLeatherFinish.ocean => const Color(0xFFCDE9EE),
      WalletLeatherFinish.obsidian => const Color(0xFFD6DEE8),
      WalletLeatherFinish.brown => const Color(0xFFE5D4C6),
      WalletLeatherFinish.blue => const Color(0xFFCCE1FA),
      WalletLeatherFinish.tan => const Color(0xFFEEE1CA),
    };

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
      const Color(0x280B2438),
      14,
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

  _ShipbitsLeatherPainter({
    required this.front,
    required this.finish,
  });

  // Statically cached geometry & dashed seams avoid per-frame PathMetric allocations.
  static final Path _cachedBackPath = _buildBackPath();
  static final Path _cachedPocketPath = _buildPocketPath();
  static final Path _cachedBackSeamDashed =
      _prebuildDashedPath(_buildBackSeamPath(), 7.5, 6.0);
  static final Path _cachedPocketSeamDashed =
      _prebuildDashedPath(_buildPocketSeamPath(), 7.5, 6.0);

  Color _tint(Color base, double lightPercent) {
    if (lightPercent > 0) {
      return Color.lerp(base, Colors.white, lightPercent.clamp(0.0, 1.0))!;
    }
    return Color.lerp(base, Colors.black, (-lightPercent).clamp(0.0, 1.0))!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final vw = front ? 454.0 : 442.0;
    final vh = front ? 248.0 : 326.0;
    final sx = size.width / vw;
    final sy = size.height / vh;

    canvas.save();
    canvas.scale(sx, sy);

    final base = _finishBaseColor(finish);
    final outline = front ? _cachedPocketPath : _cachedBackPath;
    final dashedSeam = front ? _cachedPocketSeamDashed : _cachedBackSeamDashed;

    if (!front) {
      canvas.drawShadow(outline, const Color(0x220B2438), 14, true);
    }

    // Translucent light frosted Ceramic / MagSafe body so cards blur smoothly underneath
    final glassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: front
            ? [
                _tint(base, 0.56).withValues(alpha: 0.72),
                base.withValues(alpha: 0.76),
                _tint(base, -0.06).withValues(alpha: 0.80),
              ]
            : [
                _tint(base, 0.48).withValues(alpha: 0.86),
                base.withValues(alpha: 0.90),
                _tint(base, -0.08).withValues(alpha: 0.92),
              ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, vw, vh));
    canvas.drawPath(outline, glassPaint);

    // Subtle light specular top edge without harsh stroke
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.84),
          Colors.white.withValues(alpha: 0.28),
          _tint(base, -0.22).withValues(alpha: 0.20),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, vw, vh));
    canvas.drawPath(outline, rimPaint);

    // Whisper-subtle dashed MagSafe perimeter saddle stitch
    canvas.drawPath(
      dashedSeam,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round
        ..color = _tint(base, -0.24).withValues(alpha: 0.24),
    );

    // Faint embossed MagSafe alignment silhouette in lower-center of front sleeve
    if (front) {
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = Colors.white.withValues(alpha: 0.34);
      canvas.drawCircle(const Offset(227, 134), 34, ringPaint);
      canvas.drawLine(
        const Offset(227, 178),
        const Offset(227, 198),
        ringPaint..strokeCap = StrokeCap.round,
      );
    }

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

  /// Clean Apple MagSafe wallet sleeve contour with a gentle concave thumb-notch dip at top center.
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
      old.front != front || old.finish != finish;
}
