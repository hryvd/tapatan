import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Vector CustomPainter for the signature `@`-key glyph of `tap@tan`.
/// Mirrors viewBox "-2 -2 58 92" from `TapatanBrand.tsx`.
class TapatanKeyGlyph extends StatelessWidget {
  final double width;
  final double height;
  final Color color;
  final Color? toothHighlight;

  const TapatanKeyGlyph({
    super.key,
    required this.width,
    required this.height,
    this.color = T.ink,
    this.toothHighlight,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _TapatanKeyPainter(
          color: color,
          toothColor: toothHighlight ?? color,
        ),
      ),
    );
  }
}

class _TapatanKeyPainter extends CustomPainter {
  final Color color;
  final Color toothColor;

  _TapatanKeyPainter({required this.color, required this.toothColor});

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

    // 3 asymmetric bitting teeth rows
    const teeth = [
      Rect.fromLTWH(16.5, 60.5, 12.6, 6.2),
      Rect.fromLTWH(31.5, 60.5, 14.5, 6.2),
      Rect.fromLTWH(12.0, 69.5, 17.1, 6.2),
      Rect.fromLTWH(31.5, 69.5, 10.2, 6.2),
      Rect.fromLTWH(19.0, 78.5, 10.1, 6.2),
      Rect.fromLTWH(31.5, 78.5, 12.2, 6.2),
    ];
    for (final r in teeth) {
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(0.8)), toothPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TapatanKeyPainter old) =>
      old.color != color || old.toothColor != toothColor;
}

enum TapatanLogoSize { xs, sm, md, lg }

/// Staggered `tap@tan` lockup, optionally paired with animated NFC arcs.
class TapatanLogo extends StatefulWidget {
  final TapatanLogoSize size;
  final Color color;
  final Color? accent;
  final bool withWaves;
  final bool wavesActive;

  const TapatanLogo({
    super.key,
    this.size = TapatanLogoSize.md,
    this.color = T.ink,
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
    final activeText = widget.wavesActive ? T.tealBright : widget.color;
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
                baseColor: widget.color,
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

/// Choreographed obsidian vault intro with continuous 60/120fps animation
/// that parts physically over the live UI underneath.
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

  static const _curveTurn = Cubic(0.22, 1.24, 0.36, 1.0);
  static const _curveSplit = Cubic(0.76, 0.0, 0.24, 1.0);
  static const _curveEase = Cubic(0.22, 1.0, 0.36, 1.0);

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2550),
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
    final splitT = _seg(_ctrl.value, 0.60, 0.96, _curveSplit);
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
            final seamX = w * 0.5 + 26.0;
            final leftBaseW = seamX + 0.75;
            final rightBaseW = math.max(0.0, w - seamX + 0.75);

            return ClipRect(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) {
                  final t = _ctrl.value;

                  final introFade = _seg(t, 0.00, 0.16, _curveEase);
                  final introScale = 0.90 + 0.10 * introFade;
                  final wordSpread = _seg(t, 0.16, 0.36, _curveEase);
                  final wordOpacity = (introFade * (1.0 - wordSpread)).clamp(0.0, 1.0);

                  final sheenT = _seg(t, 0.08, 0.32, Curves.easeInOut);

                  final keyBreathe = _seg(t, 0.14, 0.32, _curveEase);
                  final keyTurn = _seg(t, 0.28, 0.52, _curveTurn);
                  final keyAngle = -math.pi / 2.0 * keyTurn;
                  final keyExit = _seg(t, 0.58, 0.72, Curves.easeInCubic);
                  final keyOpacity = (introFade * (1.0 - keyExit)).clamp(0.0, 1.0);
                  final keyScale = (introScale + 0.10 * keyBreathe + 0.16 * keyExit);
                  final toothColor = Color.lerp(
                    Colors.white,
                    T.tealMint,
                    _seg(t, 0.26, 0.46, Curves.easeOut),
                  )!;

                  final shock1T = _seg(t, 0.32, 0.64, Curves.easeOutCubic);
                  final shock2T = _seg(t, 0.40, 0.72, Curves.easeOutCubic);

                  final auraGrow = _seg(t, 0.18, 0.56, _curveEase);
                  final auraOpacity = ((0.24 + 0.56 * auraGrow) * (1.0 - keyExit)).clamp(0.0, 1.0);

                  final beamGrow = _seg(t, 0.44, 0.68, _curveEase);
                  final beamFade = 1.0 - _seg(t, 0.62, 0.78, Curves.easeInCubic);
                  final beamAlpha = (beamGrow > 0 ? beamFade : 0.0).clamp(0.0, 1.0);

                  final splitT = _seg(t, 0.60, 0.96, _curveSplit);
                  final seamGlow = (_seg(t, 0.44, 0.62, Curves.easeOut) *
                          (1.0 - _seg(t, 0.74, 0.96, Curves.easeIn)))
                      .clamp(0.0, 1.0);

                  final captionOpacity =
                      (introFade * (1.0 - _seg(t, 0.56, 0.70, Curves.easeIn))).clamp(0.0, 1.0);

                  final leftX = -leftBaseW * 1.04 * splitT;
                  final rightX = (w - rightBaseW) + (rightBaseW * 1.04 * splitT);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Left anodized obsidian vault shutter
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: leftX,
                        width: leftBaseW,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF0E1828), T.obsidian, Color(0xFF04070D)],
                            ),
                          ),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Opacity(
                              opacity: seamGlow,
                              child: Container(
                                width: 3.0,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [T.skyLight, T.tealMint, T.sky],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: T.op(T.tealMint, .78),
                                      blurRadius: 16,
                                      spreadRadius: 1.5,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Right anodized obsidian vault shutter
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: rightX,
                        width: rightBaseW,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: [Color(0xFF0D1726), T.obsidian, Color(0xFF04070D)],
                            ),
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Opacity(
                              opacity: seamGlow,
                              child: Container(
                                width: 3.0,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [T.sky, T.tealMint, T.skyLight],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: T.op(T.skyLight, .78),
                                      blurRadius: 16,
                                      spreadRadius: 1.5,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Fine precision orbital compass rings + dual shockwave RF pulses
                      if (keyOpacity > 0.005)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _SplashOrbitPainter(
                                progress: t,
                                ringAlpha: (introFade * (1.0 - keyExit)).clamp(0.0, 1.0),
                                shock1T: shock1T,
                                shock2T: shock2T,
                              ),
                            ),
                          ),
                        ),

                      // Ambient volumetric teal/sky radial aurora glow
                      if (auraOpacity > 0.005)
                        Center(
                          child: Opacity(
                            opacity: auraOpacity,
                            child: Transform.scale(
                              scale: 0.90 + 0.42 * auraGrow,
                              child: Container(
                                width: 340,
                                height: 340,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      T.op(T.tealBright, .42),
                                      T.op(T.sky, .22),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Dual luminous plasma beams emitted along the key-cut seam
                      if (beamAlpha > 0.005)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              size: Size(w, h),
                              painter: _SplashBeamsPainter(
                                seamX: seamX,
                                centerY: h * 0.5,
                                extendT: beamGrow,
                                alpha: beamAlpha,
                              ),
                            ),
                          ),
                        ),

                      // Center choreographed `tap @ tan` lockup -> rotating @-key + glint sweep
                      if (keyOpacity > 0.005)
                        Center(
                          child: Opacity(
                            opacity: keyOpacity,
                            child: Transform.scale(
                              scale: keyScale,
                              child: ShaderMask(
                                blendMode: BlendMode.srcATop,
                                shaderCallback: (bounds) {
                                  final gx = -0.6 + 2.2 * sheenT;
                                  return LinearGradient(
                                    begin: Alignment(gx - 0.35, -0.7),
                                    end: Alignment(gx + 0.35, 0.7),
                                    colors: [
                                      Colors.white,
                                      if (sheenT > 0.02 && sheenT < 0.98)
                                        T.tealMint
                                      else
                                        Colors.white,
                                      Colors.white,
                                    ],
                                    stops: const [0.0, 0.5, 1.0],
                                  ).createShader(bounds);
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (wordOpacity > 0.005)
                                      Opacity(
                                        opacity: wordOpacity,
                                        child: Transform.translate(
                                          offset: Offset(-30.0 * wordSpread, 0),
                                          child: Text(
                                            'tap',
                                            style: T.brand(42, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    const SizedBox(width: 2),
                                    Transform.rotate(
                                      angle: keyAngle,
                                      child: TapatanKeyGlyph(
                                        width: 48,
                                        height: 78,
                                        color: Colors.white,
                                        toothHighlight: toothColor,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    if (wordOpacity > 0.005)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 24),
                                        child: Opacity(
                                          opacity: wordOpacity,
                                          child: Transform.translate(
                                            offset: Offset(30.0 * wordSpread, 0),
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

class _SplashOrbitPainter extends CustomPainter {
  final double progress;
  final double ringAlpha;
  final double shock1T;
  final double shock2T;

  _SplashOrbitPainter({
    required this.progress,
    required this.ringAlpha,
    required this.shock1T,
    required this.shock2T,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);

    if (ringAlpha > 0.01) {
      final r1Paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.07 * ringAlpha);
      final r2Paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = T.tealMint.withValues(alpha: 0.12 * ringAlpha);

      canvas.drawCircle(center, 96.0, r1Paint);
      canvas.drawCircle(center, 132.0, r2Paint);

      // Orbiting specular arc along inner compass circle
      final startA = progress * math.pi * 2.2 - 1.2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 96.0),
        startA,
        0.95,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = T.tealMint.withValues(alpha: 0.45 * ringAlpha),
      );
    }

    void drawShock(double st, Color color) {
      if (st <= 0.001 || st >= 0.999) return;
      final r = 42.0 + 175.0 * st;
      final a = (1.0 - st) * 0.55;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * (1.0 - st * 0.5)
          ..color = color.withValues(alpha: a),
      );
    }

    drawShock(shock1T, T.tealMint);
    drawShock(shock2T, T.skyLight);
  }

  @override
  bool shouldRepaint(_SplashOrbitPainter old) =>
      old.progress != progress ||
      old.ringAlpha != ringAlpha ||
      old.shock1T != shock1T ||
      old.shock2T != shock2T;
}

class _SplashBeamsPainter extends CustomPainter {
  final double seamX;
  final double centerY;
  final double extendT;
  final double alpha;

  _SplashBeamsPainter({
    required this.seamX,
    required this.centerY,
    required this.extendT,
    required this.alpha,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (extendT <= 0.001 || alpha <= 0.001) return;

    final upH = math.max(0.0, (centerY - 4.0) * extendT);
    final downH = math.max(0.0, (size.height - centerY - 2.0) * extendT);
    final coreW = 4.0 + 10.0 * extendT;
    final haloW = coreW * 2.4;

    void drawBeam(Rect coreRect, Rect haloRect, Alignment begin, Alignment end, Color edgeColor) {
      if (coreRect.height <= 0.5) return;
      final haloPaint = Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
        ..shader = LinearGradient(
          begin: begin,
          end: end,
          colors: [
            T.op(T.tealMint, 0.72 * alpha),
            T.op(edgeColor, 0.25 * alpha),
            Colors.transparent,
          ],
        ).createShader(haloRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(haloRect, const Radius.circular(99)),
        haloPaint,
      );

      final corePaint = Paint()
        ..shader = LinearGradient(
          begin: begin,
          end: end,
          colors: [
            T.op(T.tealLight, alpha),
            T.op(Colors.white, 0.96 * alpha),
            T.op(edgeColor, 0.85 * alpha),
          ],
        ).createShader(coreRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(coreRect, const Radius.circular(99)),
        corePaint,
      );
    }

    final upCore = Rect.fromLTWH(seamX - coreW / 2 - 2, centerY - 4.0 - upH, coreW, upH);
    final upHalo = Rect.fromLTWH(seamX - haloW / 2 - 2, centerY - 4.0 - upH, haloW, upH);
    drawBeam(upCore, upHalo, Alignment.bottomCenter, Alignment.topCenter, T.skyPale);

    final downCore = Rect.fromLTWH(seamX - coreW / 2 + 2, centerY + 2.0, coreW, downH);
    final downHalo = Rect.fromLTWH(seamX - haloW / 2 + 2, centerY + 2.0, haloW, downH);
    drawBeam(downCore, downHalo, Alignment.topCenter, Alignment.bottomCenter, T.tealPale);

    // Drifting luminous spark motes along the plasma beam seam
    final motePaint = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (var i = 0; i < 6; i++) {
      final frac = ((i + 1) / 7.0) * extendT;
      final dir = i.isEven ? -1.0 : 1.0;
      final y = centerY + dir * (dir < 0 ? upH : downH) * frac;
      final x = seamX + (dir < 0 ? -2.0 : 2.0) + math.sin(extendT * 6.0 + i) * 6.0;
      motePaint.color = (i.isEven ? T.tealMint : Colors.white)
          .withValues(alpha: 0.55 * alpha * (1.0 - frac * 0.4));
      canvas.drawCircle(Offset(x, y), 2.2 + (i % 3) * 0.8, motePaint);
    }
  }

  @override
  bool shouldRepaint(_SplashBeamsPainter old) =>
      old.seamX != seamX ||
      old.centerY != centerY ||
      old.extendT != extendT ||
      old.alpha != alpha;
}
