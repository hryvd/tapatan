import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Canonical 6 key bitting teeth rects in `_TapatanKeyPainter` (`-2 -2 58 92` viewBox),
/// shared with [SplashIntro] so the 6 left-behind rectangles morph seamlessly into
/// the 6 Philippine Tapatan dots of the safe-unlock wheel.
const List<Rect> _kKeyTeethRects = [
  Rect.fromLTWH(16.5, 60.5, 12.6, 6.2),
  Rect.fromLTWH(31.5, 60.5, 14.5, 6.2),
  Rect.fromLTWH(12.0, 69.5, 17.1, 6.2),
  Rect.fromLTWH(31.5, 69.5, 10.2, 6.2),
  Rect.fromLTWH(19.0, 78.5, 10.1, 6.2),
  Rect.fromLTWH(31.5, 78.5, 12.2, 6.2),
];

/// Vector CustomPainter for the signature `@`-key glyph of `tap@tan`.
/// Mirrors viewBox "-2 -2 58 92" from `TapatanBrand.tsx`.
class TapatanKeyGlyph extends StatelessWidget {
  final double width;
  final double height;
  final Color? color;
  final Color? toothHighlight;
  final double teethOpacity;

  const TapatanKeyGlyph({
    super.key,
    required this.width,
    required this.height,
    this.color,
    this.toothHighlight,
    this.teethOpacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? T.ink;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _TapatanKeyPainter(
          color: resolved,
          toothColor: toothHighlight ?? resolved,
          teethOpacity: teethOpacity,
        ),
      ),
    );
  }
}

class _TapatanKeyPainter extends CustomPainter {
  final Color color;
  final Color toothColor;
  final double teethOpacity;

  _TapatanKeyPainter({
    required this.color,
    required this.toothColor,
    required this.teethOpacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 58.0;
    final sy = size.height / 92.0;
    final s = math.min(sx, sy);
    final dx = (size.width - 58.0 * s) / 2.0 + 2.0 * s;
    final dy = (size.height - 92.0 * s) / 2.0 + 2.0 * s;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(s, s);

    final mainPaint = Paint()..color = color;
    final toothPaint = Paint()..color = toothColor;

    // Outer @ ring + inner bowl (even-odd hole cutout matching the SVG compound path)
    final outer = Path()
      ..moveTo(27, 5)
      ..cubicTo(14.85, 5, 5, 14.85, 5, 27)
      ..cubicTo(5, 37.8, 12.8, 46.75, 23.1, 48.62)
      ..lineTo(23.1, 57)
      ..lineTo(29.1, 57)
      ..lineTo(29.1, 45.4)
      ..cubicTo(29.1, 43.7, 27.9, 42.3, 26.2, 42.08)
      ..cubicTo(17.4, 40.96, 11.4, 34.48, 11.4, 27)
      ..cubicTo(11.4, 18.38, 18.38, 11.4, 27, 11.4)
      ..cubicTo(35.62, 11.4, 42.6, 18.38, 42.6, 27)
      ..cubicTo(42.6, 32.3, 40.25, 36.2, 37.55, 36.2)
      ..cubicTo(36.05, 36.2, 35.3, 35.1, 35.3, 32.9)
      ..lineTo(35.3, 18.2)
      ..lineTo(29.4, 18.2)
      ..lineTo(29.4, 20.5)
      ..cubicTo(27.8, 18.65, 25.4, 17.6, 22.65, 17.6)
      ..cubicTo(17.2, 17.6, 13.4, 21.8, 13.4, 27.3)
      ..cubicTo(13.4, 32.8, 17.2, 37, 22.65, 37)
      ..cubicTo(25.5, 37, 27.9, 35.85, 29.55, 33.9)
      ..cubicTo(30.45, 38.8, 33.5, 41.8, 37.8, 41.8)
      ..cubicTo(44.55, 41.8, 49, 35.6, 49, 27)
      ..cubicTo(49, 14.85, 39.15, 5, 27, 5)
      ..close();

    final innerHole = Path()
      ..moveTo(23.9, 31.35)
      ..cubicTo(21.25, 31.35, 19.3, 29.55, 19.3, 27.3)
      ..cubicTo(19.3, 25.05, 21.25, 23.25, 23.9, 23.25)
      ..cubicTo(26.55, 23.25, 28.5, 25.05, 28.5, 27.3)
      ..cubicTo(28.5, 29.55, 26.55, 31.35, 23.9, 31.35)
      ..close();

    final ringPath = Path.combine(PathOperation.difference, outer, innerHole);
    canvas.drawPath(ringPath, mainPaint);

    // Right twin stem
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(31.5, 45.5, 6, 11.5), const Radius.circular(0.6)),
      mainPaint,
    );

    // 3 asymmetric bitting teeth rows (optional opacity so SplashIntro can morph them seamlessly)
    if (teethOpacity > 0.001) {
      final actualToothPaint = teethOpacity >= 0.999
          ? toothPaint
          : (Paint()
            ..color = toothColor.withValues(
              alpha: toothColor.a * teethOpacity.clamp(0.0, 1.0),
            ));
      for (final r in _kKeyTeethRects) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(0.8)),
          actualToothPaint,
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TapatanKeyPainter old) =>
      old.color != color ||
      old.toothColor != toothColor ||
      old.teethOpacity != teethOpacity;
}

enum TapatanLogoSize { xs, sm, md, lg }

/// Staggered `tap@tan` lockup, optionally paired with animated NFC arcs.
class TapatanLogo extends StatefulWidget {
  final TapatanLogoSize size;
  final Color? color;
  final Color? accent;
  final bool withWaves;
  final bool wavesActive;

  const TapatanLogo({
    super.key,
    this.size = TapatanLogoSize.md,
    this.color,
    this.accent,
    this.withWaves = false,
    this.wavesActive = false,
  });

  @override
  State<TapatanLogo> createState() => _TapatanLogoState();
}

class _TapatanLogoState extends State<TapatanLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.withWaves && widget.wavesActive) {
      _waveCtrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(TapatanLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    final want = widget.withWaves && widget.wavesActive;
    if (want && !_waveCtrl.isAnimating) {
      _waveCtrl.repeat(reverse: true);
    } else if (!want && _waveCtrl.isAnimating) {
      _waveCtrl.stop();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  ({
    double text,
    double keyW,
    double keyH,
    double tanTop,
    double gap,
    double waveW,
    double waveH,
    double waveGap,
  }) get _dims {
    switch (widget.size) {
      case TapatanLogoSize.xs:
        return (text: 11, keyW: 13, keyH: 21, tanTop: 6, gap: 0.5, waveW: 22, waveH: 13, waveGap: 2);
      case TapatanLogoSize.sm:
        return (text: 17, keyW: 19, keyH: 30, tanTop: 9, gap: 1, waveW: 30, waveH: 17, waveGap: 3);
      case TapatanLogoSize.md:
        return (text: 23, keyW: 25, keyH: 40, tanTop: 13, gap: 1, waveW: 38, waveH: 22, waveGap: 4);
      case TapatanLogoSize.lg:
        return (text: 34, keyW: 36, keyH: 58, tanTop: 19, gap: 2, waveW: 50, waveH: 29, waveGap: 5);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _dims;
    final baseColor = widget.color ?? T.ink;
    final activeText = widget.wavesActive ? T.tealBright : baseColor;
    final keyColor = widget.accent ?? activeText;
    final toothHighlight = widget.wavesActive ? T.tealMint : keyColor;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.withWaves) ...[
          AnimatedBuilder(
            animation: _waveCtrl,
            builder: (_, _) => CustomPaint(
              size: Size(d.waveW, d.waveH),
              painter: _NfcWavesPainter(
                baseColor: baseColor,
                active: widget.wavesActive,
                progress: _waveCtrl.value,
              ),
            ),
          ),
          SizedBox(height: d.waveGap),
        ],
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('tap', style: T.brand(d.text, color: activeText)),
            SizedBox(width: math.max(0, d.gap - 1)),
            TapatanKeyGlyph(
              width: d.keyW,
              height: d.keyH,
              color: keyColor,
              toothHighlight: toothHighlight,
            ),
            SizedBox(width: math.max(0, d.gap - 1)),
            Padding(
              padding: EdgeInsets.only(top: d.tanTop),
              child: Text('tan', style: T.brand(d.text, color: activeText)),
            ),
          ],
        ),
      ],
    );
  }
}

class _NfcWavesPainter extends CustomPainter {
  final Color baseColor;
  final bool active;
  final double progress;

  _NfcWavesPainter({required this.baseColor, required this.active, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 52.0;
    final sy = size.height / 33.0;
    final s = math.min(sx, sy);
    canvas.save();
    canvas.translate(4.0 * s, 5.0 * s);
    canvas.scale(s, s);

    for (var i = 0; i < 3; i++) {
      final phase = ((progress - i * 0.22) % 1.0).abs();
      final opacity = active ? (0.35 + 0.65 * math.sin(phase * math.pi).abs()) : 0.92;
      final strokeColor = active ? Color.lerp(T.sky, T.tealBright, phase)! : baseColor;
      final paint = Paint()
        ..color = strokeColor.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;

      final p = Path();
      if (i == 0) {
        p.moveTo(12, 22);
        p.cubicTo(17, 15.5, 28, 15.5, 33, 22);
      } else if (i == 1) {
        p.moveTo(7.5, 16.5);
        p.cubicTo(15, 7.5, 30, 7.5, 37.5, 16.5);
      } else {
        p.moveTo(3, 11);
        p.cubicTo(13, -0.5, 32, -0.5, 42, 11);
      }
      canvas.drawPath(p, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NfcWavesPainter old) =>
      old.active != active || old.baseColor != baseColor || (active && old.progress != progress);
}

/// Choreographed Version 2 Tapatan safe-unlock splash:
/// 1. `tap@tan` fades in, then `"tap"` / `"tan"` / `@` ring vanish leaving ONLY
///    the 6 key bitting rectangles.
/// 2. Those 6 rectangles morph into 6 glowing Philippine Tapatan game dots
///    (3 Teal Mint + 3 Sky Silver) over a subtle Tapatan 3x3 board trace.
/// 3. Spokes shoot inward connecting the 6 dots into a 6-spoke Asterisk (`*`)
///    machined safe handwheel with locking bolts.
/// 4. The Asterisk wheel turns to retract bolts and swings/parts armored vault
///    safe doors open over the live UI underneath.
class SplashIntro extends StatefulWidget {
  final VoidCallback onDone;
  final ValueChanged<double>? onRevealProgress;

  const SplashIntro({
    super.key,
    required this.onDone,
    this.onRevealProgress,
  });

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

class _SplashIntroState extends State<SplashIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _finished = false;
  double _lastReveal = -1;

  static const _curveTurn = Cubic(0.24, 1.18, 0.36, 1.0);
  static const _curveSplit = Cubic(0.76, 0.0, 0.24, 1.0);
  static const _curveEase = Cubic(0.16, 1.0, 0.3, 1.0);

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )
      ..addListener(_handleTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _finishOnce();
        }
      });
    _ctrl.forward();
  }

  double _seg(double t, double start, double end, [Curve curve = Curves.linear]) {
    if (t <= start) return 0.0;
    if (t >= end) return 1.0;
    final raw = ((t - start) / (end - start)).clamp(0.0, 1.0);
    return curve.transform(raw);
  }

  void _handleTick() {
    if (_finished || !mounted) return;
    final splitT = _seg(_ctrl.value, 0.70, 0.98, _curveSplit);
    if ((splitT - _lastReveal).abs() >= 0.002 || (splitT == 0 && _lastReveal != 0)) {
      _lastReveal = splitT;
      widget.onRevealProgress?.call(splitT);
    }
  }

  void _finishOnce() {
    if (_finished || !mounted) return;
    _finished = true;
    widget.onRevealProgress?.call(1.0);
    widget.onDone();
  }

  @override
  void dispose() {
    _ctrl.removeListener(_handleTick);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finishOnce,
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 390.0;
            final h = constraints.maxHeight.isFinite ? constraints.maxHeight : 844.0;
            final seamX = w * 0.5;
            final leftBaseW = seamX + 0.75;
            final rightBaseW = math.max(0.0, w - seamX + 0.75);

            return ClipRect(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) {
                  final t = _ctrl.value;

                  // Stage 1: Clean lockup fade/scale in
                  final introFade = _seg(t, 0.00, 0.14, _curveEase);
                  final introScale = 0.92 + 0.08 * introFade;

                  // Stage 2: "tap", "tan", and "@" ring disappear -> ONLY 6 rectangles stay
                  final wordsOut = _seg(t, 0.15, 0.28, _curveEase);
                  final wordOpacity =
                      (introFade * (1.0 - wordsOut)).clamp(0.0, 1.0);
                  final ringOut = _seg(t, 0.18, 0.30, Curves.easeInCubic);
                  final ringOpacity =
                      (introFade * (1.0 - ringOut)).clamp(0.0, 1.0);

                  // Stage 3: 6 rectangles morph into 6 Philippine Tapatan dots on subtle board
                  final morphDotsT = _seg(t, 0.24, 0.46, _curveEase);
                  final boardAlpha = (_seg(t, 0.26, 0.40, Curves.easeOut) *
                          (1.0 - _seg(t, 0.50, 0.62, Curves.easeIn)))
                      .clamp(0.0, 1.0);

                  // Stage 4: Spokes connect 6 dots into a centered 6-spoke Asterisk safe handwheel
                  final asteriskT = _seg(t, 0.40, 0.58, _curveEase);
                  final wheelRimT = _seg(t, 0.46, 0.60, _curveEase);

                  // Stage 5: Asterisk safe wheel rotates, bolts retract, pulse radiates
                  final wheelTurnT = _seg(t, 0.56, 0.74, _curveTurn);
                  final boltRetractT = _seg(t, 0.58, 0.72, Curves.easeOutCubic);
                  final shock1T = _seg(t, 0.58, 0.80, Curves.easeOutCubic);

                  // Stage 6: Wheel exits & hinged armored vault doors swing open
                  final wheelExit = _seg(t, 0.70, 0.84, Curves.easeInCubic);
                  final splitT = _seg(t, 0.70, 0.98, _curveSplit);
                  final mechanismAlpha =
                      (introFade * (1.0 - wheelExit)).clamp(0.0, 1.0);
                  final seamGlow = (_seg(t, 0.56, 0.72, Curves.easeOut) *
                          (1.0 - _seg(t, 0.80, 0.98, Curves.easeIn)))
                      .clamp(0.0, 1.0);

                  final auraGrow = _seg(t, 0.24, 0.68, _curveEase);
                  final auraOpacity = ((0.18 + 0.56 * auraGrow) * (1.0 - wheelExit))
                      .clamp(0.0, 1.0);
                  final captionOpacity =
                      (introFade * (1.0 - _seg(t, 0.64, 0.76, Curves.easeIn)))
                          .clamp(0.0, 1.0);

                  final leftX = -leftBaseW * 0.96 * splitT;
                  final rightX = (w - rightBaseW) + (rightBaseW * 0.96 * splitT);

                  final leftDoorTransform = Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(0.26 * splitT);
                  final rightDoorTransform = Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(-0.26 * splitT);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Left armored safe door swinging open from left hinge
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: leftX,
                        width: leftBaseW,
                        child: Transform(
                          alignment: Alignment.centerLeft,
                          transform: leftDoorTransform,
                          child: CustomPaint(
                            painter: _VaultDoorHalfPainter(
                              isLeft: true,
                              seamGlow: seamGlow,
                              doorProgress: splitT,
                            ),
                          ),
                        ),
                      ),

                      // Right armored safe door swinging open from right hinge
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: rightX,
                        width: rightBaseW,
                        child: Transform(
                          alignment: Alignment.centerRight,
                          transform: rightDoorTransform,
                          child: CustomPaint(
                            painter: _VaultDoorHalfPainter(
                              isLeft: false,
                              seamGlow: seamGlow,
                              doorProgress: splitT,
                            ),
                          ),
                        ),
                      ),

                      // Ambient volumetric teal/sky radial vault glow
                      if (auraOpacity > 0.005)
                        Center(
                          child: Opacity(
                            opacity: auraOpacity,
                            child: Transform.scale(
                              scale: 0.88 + 0.42 * auraGrow,
                              child: Container(
                                width: 320,
                                height: 320,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      T.op(T.tealBright, .34),
                                      T.op(T.sky, .18),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // 6 rectangles -> Tapatan dots -> 6-spoke Asterisk safe handwheel
                      if (mechanismAlpha > 0.005)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              size: Size(w, h),
                              painter: _TapatanSafeWheelPainter(
                                introScale: introScale,
                                alpha: mechanismAlpha,
                                morphDotsT: morphDotsT,
                                boardAlpha: boardAlpha,
                                asteriskT: asteriskT,
                                wheelRimT: wheelRimT,
                                wheelTurnT: wheelTurnT,
                                boltRetractT: boltRetractT,
                                shock1T: shock1T,
                                wheelExit: wheelExit,
                              ),
                            ),
                          ),
                        ),

                      // Centered tap@tan lockup (only "@"-ring+stem + flanking words;
                      // 6 bitting rectangles are painted cleanly below in _TapatanSafeWheelPainter)
                      if (ringOpacity > 0.005 || wordOpacity > 0.005)
                        Center(
                          child: Transform.scale(
                            scale: introScale,
                            child: SizedBox(
                              width: 48,
                              height: 78,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  if (wordOpacity > 0.005)
                                    Positioned(
                                      right: 50,
                                      top: 0,
                                      child: Opacity(
                                        opacity: wordOpacity,
                                        child: Transform.translate(
                                          offset: Offset(-26.0 * wordsOut, 0),
                                          child: Text(
                                            'tap',
                                            style: T.brand(42, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (ringOpacity > 0.005)
                                    Opacity(
                                      opacity: ringOpacity,
                                      child: const TapatanKeyGlyph(
                                        width: 48,
                                        height: 78,
                                        color: Colors.white,
                                        teethOpacity: 0.0,
                                      ),
                                    ),
                                  if (wordOpacity > 0.005)
                                    Positioned(
                                      left: 50,
                                      top: 24,
                                      child: Opacity(
                                        opacity: wordOpacity,
                                        child: Transform.translate(
                                          offset: Offset(26.0 * wordsOut, 0),
                                          child: Text(
                                            'tan',
                                            style: T.brand(42, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Minimal clean vault footer caption
                      if (captionOpacity > 0.005)
                        Positioned(
                          bottom: 42,
                          left: 0,
                          right: 0,
                          child: Opacity(
                            opacity: captionOpacity,
                            child: Center(
                              child: Text(
                                'TAPATAN',
                                style: T.mono(
                                  10,
                                  w: T.w700,
                                  color: T.op(T.skyPale, .48),
                                  ls: 3.6,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VaultDoorHalfPainter extends CustomPainter {
  final bool isLeft;
  final double seamGlow;
  final double doorProgress;

  _VaultDoorHalfPainter({
    required this.isLeft,
    required this.seamGlow,
    required this.doorProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: isLeft ? Alignment.topLeft : Alignment.topRight,
        end: isLeft ? Alignment.bottomRight : Alignment.bottomLeft,
        colors: const [Color(0xFF0E1828), T.obsidian, Color(0xFF04070D)],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Subtle circular vault bezel engraved around the center axis
    final axisX = isLeft ? size.width : 0.0;
    final center = Offset(axisX, size.height * 0.5);
    final ringFade = (1.0 - doorProgress * 0.55).clamp(0.0, 1.0);

    canvas.drawCircle(
      center,
      104.0,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.055 * ringFade),
    );
    canvas.drawCircle(
      center,
      122.0,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = T.tealMint.withValues(alpha: (0.06 + 0.14 * seamGlow) * ringFade),
    );

    // Brushed metallic seam bevel + glowing unlock line along center seam
    final seamX = isLeft ? size.width - 1.5 : 1.5;
    if (seamGlow > 0.01) {
      canvas.drawLine(
        Offset(seamX, 0),
        Offset(seamX, size.height),
        Paint()
          ..strokeWidth = 3.0
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              T.skyLight.withValues(alpha: 0.55 * seamGlow),
              T.tealMint.withValues(alpha: 0.92 * seamGlow),
              T.sky.withValues(alpha: 0.55 * seamGlow),
              Colors.transparent,
            ],
            stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
          ).createShader(rect),
      );
    } else {
      canvas.drawLine(
        Offset(seamX, 0),
        Offset(seamX, size.height),
        Paint()
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: 0.04),
      );
    }
  }

  @override
  bool shouldRepaint(_VaultDoorHalfPainter old) =>
      old.isLeft != isLeft ||
      old.seamGlow != seamGlow ||
      old.doorProgress != doorProgress;
}

class _TapatanSafeWheelPainter extends CustomPainter {
  final double introScale;
  final double alpha;
  final double morphDotsT;
  final double boardAlpha;
  final double asteriskT;
  final double wheelRimT;
  final double wheelTurnT;
  final double boltRetractT;
  final double shock1T;
  final double wheelExit;

  _TapatanSafeWheelPainter({
    required this.introScale,
    required this.alpha,
    required this.morphDotsT,
    required this.boardAlpha,
    required this.asteriskT,
    required this.wheelRimT,
    required this.wheelTurnT,
    required this.boltRetractT,
    required this.shock1T,
    required this.wheelExit,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (alpha <= 0.005) return;
    final center = size.center(Offset.zero);
    final wheelRadius = 66.0;
    final wheelScale = (1.0 + 0.14 * wheelExit);

    // 1. Subtle traditional Philippine Tapatan 3x3 board hairline behind the 6 dots
    if (boardAlpha > 0.01) {
      const half = 66.0;
      final boardRect = Rect.fromCenter(
        center: center,
        width: half * 2,
        height: half * 2,
      );
      final boardPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = T.skyLight.withValues(alpha: 0.22 * boardAlpha * alpha);
      canvas.drawRRect(
        RRect.fromRectAndRadius(boardRect, const Radius.circular(6)),
        boardPaint,
      );
      // Horizontal + vertical center cross + two diagonals
      canvas.drawLine(
        Offset(center.dx - half, center.dy),
        Offset(center.dx + half, center.dy),
        boardPaint,
      );
      canvas.drawLine(
        Offset(center.dx, center.dy - half),
        Offset(center.dx, center.dy + half),
        boardPaint,
      );
      canvas.drawLine(boardRect.topLeft, boardRect.bottomRight, boardPaint);
      canvas.drawLine(boardRect.topRight, boardRect.bottomLeft, boardPaint);

      final pipPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.18 * boardAlpha * alpha);
      for (var gx = -1; gx <= 1; gx++) {
        for (var gy = -1; gy <= 1; gy++) {
          canvas.drawCircle(
            Offset(center.dx + gx * half, center.dy + gy * half),
            2.1,
            pipPaint,
          );
        }
      }
    }

    // 2. Unlock radial shockwave emitted as wheel rotates to open safe
    if (shock1T > 0.001 && shock1T < 0.999) {
      final r = 56.0 + 165.0 * shock1T;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * (1.0 - shock1T * 0.5)
          ..color = T.tealMint.withValues(alpha: (1.0 - shock1T) * 0.55 * alpha),
      );
    }

    // Compute exact TapatanKeyGlyph rectangle coordinates (`48x78` centered at `center`)
    const glyphW = 48.0;
    const glyphH = 78.0;
    final sx = glyphW / 58.0;
    final sy = glyphH / 92.0;
    final s = math.min(sx, sy);
    final dx = (glyphW - 58.0 * s) / 2.0 + 2.0 * s;
    final dy = (glyphH - 92.0 * s) / 2.0 + 2.0 * s;
    final glyphTopLeft =
        Offset(center.dx - glyphW / 2.0, center.dy - glyphH / 2.0);

    // Alternating hexagonal vertices so 3 Teal + 3 Sky-White Tapatan dots alternate evenly
    const hexAngles = <double>[
      -math.pi / 2.0,
      -math.pi / 6.0,
      math.pi / 6.0,
      math.pi / 2.0,
      5.0 * math.pi / 6.0,
      7.0 * math.pi / 6.0,
    ];
    // Order matches left-column (0, 2, 4 -> teal) and right-column (1, 3, 5 -> sky-white)
    const vertexForRect = <int>[0, 1, 2, 3, 4, 5];

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(wheelScale);
    canvas.rotate(-2.0 * math.pi / 3.0 * wheelTurnT);
    canvas.translate(-center.dx, -center.dy);

    // 3. Machined circular safe handwheel ring, dial ticks & retracting locking bolts
    if (wheelRimT > 0.01) {
      final rimA = wheelRimT * alpha;
      canvas.drawCircle(
        center,
        wheelRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = T.tealMint.withValues(alpha: 0.42 * rimA),
      );
      canvas.drawCircle(
        center,
        wheelRadius + 16.0,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = Colors.white.withValues(alpha: 0.16 * rimA),
      );

      // 24 safe dial perimeter tick marks
      final tickPaint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.22 * rimA);
      for (var i = 0; i < 24; i++) {
        final a = i * (math.pi * 2.0 / 24.0);
        final innerR = wheelRadius + 12.0;
        final outerR = wheelRadius + (i % 4 == 0 ? 20.0 : 15.5);
        canvas.drawLine(
          center + Offset(math.cos(a) * innerR, math.sin(a) * innerR),
          center + Offset(math.cos(a) * outerR, math.sin(a) * outerR),
          tickPaint,
        );
      }

      // 6 outer locking bolts that retract inward as the wheel unlocks
      final boltShift = 18.0 * boltRetractT;
      final boltColor = Color.lerp(
        const Color(0xFFBAE6FD),
        T.tealMint,
        boltRetractT,
      )!
          .withValues(alpha: 0.72 * rimA);
      final boltPaint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.2
        ..color = boltColor;
      for (final a in hexAngles) {
        final r0 = wheelRadius + 24.0 - boltShift;
        final r1 = r0 + 14.0;
        canvas.drawLine(
          center + Offset(math.cos(a) * r0, math.sin(a) * r0),
          center + Offset(math.cos(a) * r1, math.sin(a) * r1),
          boltPaint,
        );
      }
    }

    // 4. 6-spoke Asterisk (`✳`) beams connecting the 6 Tapatan dots into the center hub
    if (asteriskT > 0.01) {
      for (var i = 0; i < 6; i++) {
        final a = hexAngles[i];
        final dotPos =
            center + Offset(math.cos(a) * wheelRadius, math.sin(a) * wheelRadius);
        final innerEnd = Offset.lerp(dotPos, center, asteriskT)!;
        final isTeal = i.isEven;
        final spokeColor =
            (isTeal ? T.tealMint : const Color(0xFFE0F2FE)).withValues(
          alpha: (0.78 * asteriskT * alpha).clamp(0.0, 1.0),
        );
        canvas.drawLine(
          dotPos,
          innerEnd,
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2.4
            ..color = spokeColor,
        );
      }

      // Center safe spindle & keyhole ring formed at the center of the asterisk
      final hubR = 13.0 * Curves.easeOutCubic.transform(asteriskT);
      canvas.drawCircle(
        center,
        hubR,
        Paint()..color = const Color(0xFF0E1D2F).withValues(alpha: alpha),
      );
      canvas.drawCircle(
        center,
        hubR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = T.tealMint.withValues(alpha: 0.90 * alpha),
      );
      canvas.drawCircle(
        center,
        4.2 * asteriskT,
        Paint()..color = Colors.white.withValues(alpha: 0.92 * alpha),
      );
    }

    // 5. The 6 bitting rectangles -> 6 Tapatan game dots
    for (var i = 0; i < _kKeyTeethRects.length; i++) {
      final rawR = _kKeyTeethRects[i];
      final rawLeft = glyphTopLeft.dx + dx + rawR.left * s;
      final rawTop = glyphTopLeft.dy + dy + rawR.top * s;
      final rawW = rawR.width * s * introScale;
      final rawH = rawR.height * s * introScale;
      final rawCenter =
          center + (Offset(rawLeft + rawR.width * s / 2.0, rawTop + rawR.height * s / 2.0) - center) * introScale;

      final vIdx = vertexForRect[i];
      final a = hexAngles[vIdx];
      final targetCenter =
          center + Offset(math.cos(a) * wheelRadius, math.sin(a) * wheelRadius);

      // Gentle sideways orbital arc during morph so pieces never collide through the key blade
      final delta = targetCenter - rawCenter;
      final perp = delta.distance > 1.0
          ? Offset(-delta.dy / delta.distance, delta.dx / delta.distance)
          : Offset.zero;
      final arcDirection = i.isEven ? -1.0 : 1.0;
      final ctrlPt = Offset.lerp(rawCenter, targetCenter, 0.5)! +
          perp * (20.0 * arcDirection);
      final omt = 1.0 - morphDotsT;
      final curCenter = Offset(
        omt * omt * rawCenter.dx +
            2 * omt * morphDotsT * ctrlPt.dx +
            morphDotsT * morphDotsT * targetCenter.dx,
        omt * omt * rawCenter.dy +
            2 * omt * morphDotsT * ctrlPt.dy +
            morphDotsT * morphDotsT * targetCenter.dy,
      );

      final curW = lerpDouble(rawW, 13.0, morphDotsT)!;
      final curH = lerpDouble(rawH, 13.0, morphDotsT)!;
      final curR = lerpDouble(0.8 * s * introScale, 6.5, morphDotsT)!;

      final isTealTeam = i.isEven;
      final teamColor = isTealTeam ? T.tealMint : const Color(0xFFE0F2FE);
      final fillColor = Color.lerp(Colors.white, teamColor, morphDotsT)!
          .withValues(alpha: alpha);

      if (morphDotsT > 0.15) {
        canvas.drawCircle(
          curCenter,
          10.5 * morphDotsT,
          Paint()
            ..color = teamColor.withValues(alpha: 0.22 * morphDotsT * alpha),
        );
      }

      final shape = RRect.fromRectAndRadius(
        Rect.fromCenter(center: curCenter, width: curW, height: curH),
        Radius.circular(curR),
      );
      canvas.drawRRect(shape, Paint()..color = fillColor);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TapatanSafeWheelPainter old) =>
      old.introScale != introScale ||
      old.alpha != alpha ||
      old.morphDotsT != morphDotsT ||
      old.boardAlpha != boardAlpha ||
      old.asteriskT != asteriskT ||
      old.wheelRimT != wheelRimT ||
      old.wheelTurnT != wheelTurnT ||
      old.boltRetractT != boltRetractT ||
      old.shock1T != shock1T ||
      old.wheelExit != wheelExit;
}
