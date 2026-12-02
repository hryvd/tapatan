import 'dart:async';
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

/// Choreographed obsidian vault intro directly matching `SplashIntro` in `TapatanBrand.tsx`.
class SplashIntro extends StatefulWidget {
  final VoidCallback onDone;
  const SplashIntro({super.key, required this.onDone});

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

class _SplashIntroState extends State<SplashIntro> with SingleTickerProviderStateMixin {
  int _phase = 0;
  final List<Timer> _timers = [];
  late final AnimationController _beamCtrl;

  @override
  void initState() {
    super.initState();
    _beamCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _timers.addAll([
      Timer(const Duration(milliseconds: 480), () => _setPhase(1)),
      Timer(const Duration(milliseconds: 860), () => _setPhase(2)),
      Timer(const Duration(milliseconds: 1240), () {
        _setPhase(3);
        _beamCtrl.forward(from: 0);
      }),
      Timer(const Duration(milliseconds: 1700), () => _setPhase(4)),
      Timer(const Duration(milliseconds: 2340), () {
        if (mounted) widget.onDone();
      }),
    ]);
  }

  void _setPhase(int p) {
    if (!mounted) return;
    setState(() => _phase = p);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _beamCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDone,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final leftShutterW = w * 0.5 + 30.0;
          final rightShutterW = math.max(0.0, w * 0.5 - 25.0);

          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Left obsidian shutter
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 620),
                  curve: const Cubic(0.76, 0, 0.24, 1),
                  top: 0,
                  bottom: 0,
                  left: _phase >= 4 ? -leftShutterW * 1.08 : 0,
                  width: leftShutterW,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: T.obsidian),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _phase >= 3 ? 0.9 : 0.0,
                        child: Container(
                          width: 2,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [T.skyLight, T.tealMint, T.sky],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Right obsidian shutter
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 620),
                  curve: const Cubic(0.76, 0, 0.24, 1),
                  top: 0,
                  bottom: 0,
                  right: _phase >= 4 ? -rightShutterW * 1.08 : 0,
                  width: rightShutterW,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: T.obsidian),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _phase >= 3 ? 0.9 : 0.0,
                        child: Container(
                          width: 2,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [T.sky, T.tealMint, T.skyLight],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Seamless solid backdrop during phases 0..3
                if (_phase < 4) const ColoredBox(color: T.obsidian),

                // Centered ambient teal/blue glow
                if (_phase < 4)
                  Center(
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 450),
                      scale: _phase >= 2 ? 1.15 : 0.95,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 450),
                        opacity: _phase >= 2 ? 0.55 : 0.24,
                        child: Container(
                          width: 280,
                          height: 280,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                T.op(T.tealBright, .32),
                                T.op(T.skyDeep, .16),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Staggered vertical luminous beams from rotated key blade teeth (Phase 3)
                if (_phase == 3)
                  AnimatedBuilder(
                    animation: _beamCtrl,
                    builder: (_, _) {
                      final t = Curves.easeOutCubic.transform(_beamCtrl.value);
                      final beamW = 5.5 + 16.5 * t;
                      final upH = math.max(0.0, (h * 0.5 - 4.0) * t);
                      final downH = math.max(0.0, (h * 0.5 - 2.0) * t);
                      return Stack(
                        children: [
                          Positioned(
                            left: w * 0.5 + 25.0 - beamW / 2,
                            bottom: h * 0.5 + 4.0,
                            height: upH,
                            width: beamW,
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [T.tealLight, Colors.white, T.skyPale],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: w * 0.5 + 33.0 - beamW / 2,
                            top: h * 0.5 + 2.0,
                            height: downH,
                            width: beamW,
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [T.tealLight, Colors.white, T.tealPale],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                // Center choreographed logo -> key rotation
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: _phase >= 4 ? 0.0 : 1.0,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 220),
                    scale: _phase >= 4 ? 1.16 : 1.0,
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedSlide(
                            duration: const Duration(milliseconds: 340),
                            curve: Curves.easeOutCubic,
                            offset: _phase == 0 ? Offset.zero : const Offset(-0.45, 0),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 320),
                              opacity: _phase == 0 ? 1.0 : 0.0,
                              child: Text('tap', style: T.brand(42, color: Colors.white)),
                            ),
                          ),
                          const SizedBox(width: 2),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: 0.0,
                              end: _phase >= 2 ? -math.pi / 2.0 : 0.0,
                            ),
                            duration: const Duration(milliseconds: 360),
                            curve: Curves.easeOutBack,
                            builder: (_, angle, child) => Transform.rotate(
                              angle: angle,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 280),
                                scale: _phase == 1 ? 1.06 : 1.0,
                                child: child,
                              ),
                            ),
                            child: TapatanKeyGlyph(
                              width: 48,
                              height: 78,
                              color: Colors.white,
                              toothHighlight: _phase >= 2 ? T.tealLight : Colors.white,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Padding(
                            padding: const EdgeInsets.only(top: 24),
                            child: AnimatedSlide(
                              duration: const Duration(milliseconds: 340),
                              curve: Curves.easeOutCubic,
                              offset: _phase == 0 ? Offset.zero : const Offset(0.45, 0),
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 320),
                                opacity: _phase == 0 ? 1.0 : 0.0,
                                child: Text('tan', style: T.brand(42, color: Colors.white)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (_phase < 4)
                  Positioned(
                    bottom: 40,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Text(
                        'JCOP4 HARDWARE VAULT',
                        style: T.mono(10, w: T.w600, color: T.op(T.skyPale, .45), ls: 2.0),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
