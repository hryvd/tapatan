import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Shipbits Mono animated icon set (24×24 two-tone vector geometry + motion).
///
/// Faithfully ports Shipbits' `MonoIcon` geometry and `mono-icon-motion.ts`
/// spring/pulse keyframes natively to Flutter without runtime SVG overhead.
enum MonoIconName {
  home,
  wallet,
  package,
  layers,
  user,
  lock,
  key,
  bell,
  send,
  settings,
  touch,
  search,
  clock,
  trash,
  clipboard,
  camera,
  compass,
  tag,
  work,
  database,
  plug,
  bookmark,
  archive,
}

class ShipbitsMonoIcon extends StatefulWidget {
  final MonoIconName name;
  final double size;
  final bool active;
  final int trigger;
  final Color? primaryColor;
  final Color? accentColor;
  final bool animateOnActive;
  final bool monochrome;
  final String? semanticLabel;

  const ShipbitsMonoIcon({
    super.key,
    required this.name,
    this.size = 22,
    this.active = false,
    this.trigger = 0,
    this.primaryColor,
    this.accentColor,
    this.animateOnActive = true,
    this.monochrome = false,
    this.semanticLabel,
  });

  @override
  State<ShipbitsMonoIcon> createState() => _ShipbitsMonoIconState();
}

class _ShipbitsMonoIconState extends State<ShipbitsMonoIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  static int _durationMsFor(MonoIconName name) {
    switch (name) {
      case MonoIconName.home:
        return 340;
      case MonoIconName.wallet:
      case MonoIconName.clipboard:
      case MonoIconName.trash:
      case MonoIconName.send:
      case MonoIconName.key:
        return 820;
      case MonoIconName.bookmark:
      case MonoIconName.camera:
      case MonoIconName.plug:
        return 760;
      case MonoIconName.tag:
      case MonoIconName.archive:
      case MonoIconName.lock:
      case MonoIconName.user:
      case MonoIconName.touch:
      case MonoIconName.clock:
        return 880;
      case MonoIconName.package:
      case MonoIconName.layers:
      case MonoIconName.work:
      case MonoIconName.database:
      case MonoIconName.settings:
        return 940;
      case MonoIconName.bell:
      case MonoIconName.compass:
      case MonoIconName.search:
        return 980;
    }
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _durationMsFor(widget.name)),
      value: widget.name == MonoIconName.home && widget.active ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(ShipbitsMonoIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name) {
      _ctrl.duration = Duration(milliseconds: _durationMsFor(widget.name));
      _ctrl.value = widget.name == MonoIconName.home && widget.active ? 1.0 : 0.0;
    }
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (widget.name == MonoIconName.home) {
      if (widget.active != oldWidget.active || widget.trigger != oldWidget.trigger) {
        if (reduce) {
          _ctrl.value = widget.active ? 1.0 : 0.0;
        } else if (widget.active) {
          _ctrl.animateTo(
            1.0,
            duration: const Duration(milliseconds: 340),
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          );
        } else {
          _ctrl.animateTo(
            0.0,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          );
        }
      }
      return;
    }

    final becameActive = widget.animateOnActive && widget.active && !oldWidget.active;
    final triggered = widget.trigger != oldWidget.trigger;
    if (becameActive || triggered) {
      if (reduce) {
        _ctrl.value = 0.0;
      } else {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final primary = widget.primaryColor ??
        (active ? T.teal : const Color(0xFF526273));
    final accent = widget.accentColor ??
        (active ? T.tealMint : const Color(0xFF9FB0C2));

    final child = AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _MonoIconPainter(
          name: widget.name,
          progress: _ctrl.value,
          primary: primary,
          accent: accent,
          monochrome: widget.monochrome,
        ),
      ),
    );

    if (widget.semanticLabel != null) {
      return Semantics(label: widget.semanticLabel, child: child);
    }
    return ExcludeSemantics(child: child);
  }
}

class _MonoIconPainter extends CustomPainter {
  final MonoIconName name;
  final double progress;
  final Color primary;
  final Color accent;
  final bool monochrome;

  static final Map<String, Path> _pathCache = {};

  _MonoIconPainter({
    required this.name,
    required this.progress,
    required this.primary,
    required this.accent,
    this.monochrome = false,
  });

  static double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  static double _easeBetween(double t, double start, double end) {
    final v = _clamp01((t - start) / (end - start));
    return v * v * (3.0 - 2.0 * v);
  }

  static double _pulse(
    double t,
    double start,
    double peak,
    double release,
    double end,
  ) =>
      _easeBetween(t, start, peak) * (1.0 - _easeBetween(t, release, end));

  static double _cycleAmount(double rawT) {
    final t = rawT >= 1.0 ? 0.0 : _clamp01(rawT);
    return _pulse(t, 0.04, 0.40, 0.53, 0.96);
  }

  Paint _fill(Color color, [double opacity = 1.0]) => Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = true
    ..color = opacity >= 1.0 ? color : color.withValues(alpha: color.a * opacity);

  Paint _cutoutFill([double opacity = 1.0]) => Paint()
    ..blendMode = BlendMode.clear
    ..style = PaintingStyle.fill
    ..isAntiAlias = true
    ..color = Colors.black.withValues(alpha: opacity);

  Paint _cutoutStroke(double strokeWidth) => Paint()
    ..blendMode = BlendMode.clear
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true
    ..color = Colors.black;

  Paint _stroke(Color color, double strokeWidth, [double opacity = 1.0]) =>
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true
        ..color =
            opacity >= 1.0 ? color : color.withValues(alpha: color.a * opacity);

  Path _svg(String d, [PathFillType fillType = PathFillType.nonZero]) {
    final key = '${fillType.index}:$d';
    return _pathCache.putIfAbsent(key, () => _parseSvgPath(d, fillType));
  }

  void _translate(Canvas canvas, double dx, double dy, void Function() draw) {
    if (dx == 0 && dy == 0) {
      draw();
      return;
    }
    canvas.save();
    canvas.translate(dx, dy);
    draw();
    canvas.restore();
  }

  void _rotateAt(
    Canvas canvas,
    double deg,
    double cx,
    double cy,
    void Function() draw,
  ) {
    if (deg == 0) {
      draw();
      return;
    }
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(deg * math.pi / 180.0);
    canvas.translate(-cx, -cy);
    draw();
    canvas.restore();
  }

  void _scaleAt(
    Canvas canvas,
    double sx,
    double sy,
    double cx,
    double cy,
    void Function() draw,
  ) {
    if (sx == 1.0 && sy == 1.0) {
      draw();
      return;
    }
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(sx, sy);
    canvas.translate(-cx, -cy);
    draw();
    canvas.restore();
  }

  void _matrix2D(
    Canvas canvas,
    double a,
    double b,
    double c,
    double d,
    double e,
    double f,
    void Function() draw,
  ) {
    canvas.save();
    final m = Matrix4.identity()
      ..setEntry(0, 0, a)
      ..setEntry(1, 0, b)
      ..setEntry(0, 1, c)
      ..setEntry(1, 1, d)
      ..setEntry(0, 3, e)
      ..setEntry(1, 3, f);
    canvas.transform(m.storage);
    draw();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (monochrome) {
      canvas.saveLayer(Offset.zero & size, Paint());
    }
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final t = progress >= 1.0 ? 0.0 : _clamp01(progress);
    final effectiveAccent = monochrome ? primary : accent;

    if (monochrome) {
      switch (name) {
        case MonoIconName.home:
          _paintHomeMonochrome(canvas);
          break;
        case MonoIconName.wallet:
          _paintWalletMonochrome(canvas);
          break;
        case MonoIconName.package:
          _paintPackageMonochrome(canvas);
          break;
        case MonoIconName.layers:
          _paintLayersMonochrome(canvas, t);
          break;
        case MonoIconName.user:
          _paintUserMonochrome(canvas, t);
          break;
        default:
          _paintWithColors(canvas, t, primary, effectiveAccent);
          break;
      }
    } else {
      _paintWithColors(canvas, t, primary, accent);
    }

    canvas.restore();
    if (monochrome) {
      canvas.restore();
    }
  }

  void _paintWithColors(Canvas canvas, double t, Color pri, Color acc) {
    switch (name) {
      case MonoIconName.home:
        _paintHome(canvas, _clamp01(progress));
        break;
      case MonoIconName.wallet:
        _paintWallet(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.package:
        _paintPackage(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.layers:
        _paintLayers(canvas, t);
        break;
      case MonoIconName.user:
        _paintUser(canvas, t);
        break;
      case MonoIconName.lock:
        _paintLock(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.key:
        _paintKey(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.bell:
        _paintBell(canvas, t);
        break;
      case MonoIconName.send:
        _paintSend(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.settings:
        _paintSettings(canvas, t);
        break;
      case MonoIconName.touch:
        _paintTouch(canvas, t);
        break;
      case MonoIconName.search:
        _paintSearch(canvas, t);
        break;
      case MonoIconName.clock:
        _paintClock(canvas, t);
        break;
      case MonoIconName.trash:
        _paintTrash(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.clipboard:
        _paintClipboard(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.camera:
        _paintCamera(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.compass:
        _paintCompass(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.tag:
        _paintTag(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.work:
        _paintWork(canvas, t);
        break;
      case MonoIconName.database:
        _paintDatabase(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.plug:
        _paintPlug(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.bookmark:
        _paintBookmark(canvas, _cycleAmount(progress));
        break;
      case MonoIconName.archive:
        _paintArchive(canvas, _cycleAmount(progress));
        break;
    }
  }

  void _paintHomeMonochrome(Canvas canvas) {
    canvas.drawPath(
      _svg(
        'M4 10.1495C4 9.43777 4.37827 8.77964 4.99328 8.42137L10.915 4.97175C11.5312 4.61278 12.292 4.60909 12.9116 4.96209L18.9899 8.42462C19.6144 8.78035 20 9.44376 20 10.1624V17C20 18.1046 19.1046 19 18 19H6C4.89543 19 4 18.1046 4 17V10.1495Z',
      ),
      _fill(primary),
    );
    _matrix2D(
      canvas,
      -0.838671,
      -0.544639,
      -0.544639,
      0.838671,
      21.8411,
      9.50193,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 12, 1.5),
          const Radius.circular(0.75),
        ),
        _fill(primary),
      ),
    );
    _matrix2D(
      canvas,
      0,
      -1,
      -1,
      0,
      18.6119,
      8.5,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 4.5, 1.5),
          const Radius.circular(0.75),
        ),
        _fill(primary),
      ),
    );
    _rotateAt(
      canvas,
      -33,
      2.14663,
      9.50193,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.14663, 9.50193, 12, 1.5),
          const Radius.circular(0.75),
        ),
        _fill(primary),
      ),
    );
    // Clean door cutout so solid single-color home remains unmistakable
    canvas.drawPath(
      _svg(
        'M9.55 13.15C9.55 11.7969 10.6469 10.7 12 10.7C13.3531 10.7 14.45 11.7969 14.45 13.15V19H9.55V13.15Z',
      ),
      _cutoutFill(),
    );
  }

  void _paintWalletMonochrome(Canvas canvas) {
    canvas.drawPath(
      _svg(
        'M3.15 7.25c.03-1.15.71-1.94 1.83-2.16l11.96-2.37c1.12-.22 2.16.66 2.16 1.8v5.26H3.15Z',
      ),
      _fill(primary),
    );
    canvas.drawPath(
      _svg(
        'M4.85 6.9h13.3a2.55 2.55 0 0 1 2.55 2.55v8.8a2.55 2.55 0 0 1-2.55 2.55H4.85a2.75 2.75 0 0 1-2.75-2.75v-8.4A2.75 2.75 0 0 1 4.85 6.9Z',
      ),
      _cutoutStroke(1.3),
    );
    canvas.drawPath(
      _svg(
        'M4.85 6.9h13.3a2.55 2.55 0 0 1 2.55 2.55v8.8a2.55 2.55 0 0 1-2.55 2.55H4.85a2.75 2.75 0 0 1-2.75-2.75v-8.4A2.75 2.75 0 0 1 4.85 6.9Z',
      ),
      _fill(primary),
    );
    canvas.drawPath(
      _svg(
        'M16.58 11.25h4.5c.48 0 .87.39.87.87v3.46c0 .48-.39.87-.87.87h-4.5a2.6 2.6 0 0 1 0-5.2Z',
      ),
      _fill(primary),
    );
    canvas.drawCircle(const Offset(17, 13.85), 1.05, _cutoutFill());
  }

  void _paintPackageMonochrome(Canvas canvas) {
    canvas.drawPath(
      _svg(
        'm11.15 2.55-8.03 4.1a1.5 1.5 0 0 0-.82 1.34v8.35c0 .6.34 1.15.88 1.42l8.05 4.04c.49.24 1.07.24 1.56 0l8.03-4.04c.54-.27.88-.82.88-1.42V8a1.5 1.5 0 0 0-.82-1.34l-8.03-4.1a1.88 1.88 0 0 0-1.7 0Z',
      ),
      _fill(primary),
    );
    canvas.drawPath(_svg('m3.3 7.1 8.7 4.45 8.7-4.45'), _cutoutStroke(1.2));
    canvas.drawPath(_svg('M12 11.55v9.8'), _cutoutStroke(1.2));
    canvas.drawPath(
      _svg('m14.52 3.4 2.72 1.39-9 4.59-2.72-1.39Z'),
      _cutoutFill(),
    );
  }

  void _paintLayersMonochrome(Canvas canvas, double t) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(11, 3, 2, 17),
        const Radius.circular(1),
      ),
      _fill(primary),
    );
    canvas.drawPath(
      _svg('M10 11L10 14L8.5 14C7.67157 14 7 13.3284 7 12.5C7 11.6716 7.67157 11 8.5 11L10 11Z'),
      _fill(primary),
    );
    canvas.drawPath(
      _svg('M10 15L10 18L4.5 18C3.67157 18 3 17.3284 3 16.5C3 15.6716 3.67157 15 4.5 15L10 15Z'),
      _fill(primary),
    );
    canvas.drawPath(
      _svg('M14 7L14 10L16.5 10C17.3284 10 18 9.32843 18 8.5C18 7.67157 17.3284 7 16.5 7L14 7Z'),
      _fill(primary),
    );
    canvas.drawPath(
      _svg('M14 11L14 14L20.5 14C21.3284 14 22 13.3284 22 12.5C22 11.6716 21.3284 11 20.5 11L14 11Z'),
      _fill(primary),
    );
    canvas.drawPath(
      _svg('M14 15L14 18L16.5 18C17.3284 18 18 17.3284 18 16.5C18 15.6716 17.3284 15 16.5 15L14 15Z'),
      _fill(primary),
    );
    canvas.drawPath(
      _svg('M10 7L10 10L5.5 10C4.67157 10 4 9.32843 4 8.5C4 7.67157 4.67157 7 5.5 7L10 7Z'),
      _fill(primary),
    );
  }

  void _paintUserMonochrome(Canvas canvas, double t) {
    canvas.drawCircle(const Offset(12, 12), 10, _fill(primary));
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10)),
    );
    canvas.drawCircle(const Offset(12, 23.6), 8.2, _cutoutFill());
    canvas.restore();
    canvas.drawCircle(const Offset(12, 10), 3.75, _cutoutFill());
  }

  void _paintHome(Canvas canvas, double p) {
    final depth = 1.7 * p;
    final depthAlpha = _clamp01(p * 4.0);
    if (depthAlpha > 0.01) {
      final sidePath = Path()
        ..moveTo(20, 10.16)
        ..lineTo(20 + depth, 10.16)
        ..lineTo(20 + depth, 17)
        ..quadraticBezierTo(20 + depth, 19, 18 + depth, 19)
        ..lineTo(18, 19)
        ..quadraticBezierTo(20, 19, 20, 17)
        ..close();
      final roofDepth = Path()
        ..moveTo(12, 3.4)
        ..lineTo(12 + depth, 3.4)
        ..lineTo(21.3 + depth, 9.9)
        ..lineTo(21.3, 9.9)
        ..close();
      final sideCol = Color.lerp(primary, accent, 0.25)!;
      final roofCol = Color.lerp(primary, accent, 0.55)!;
      canvas.drawPath(sidePath, _fill(sideCol, depthAlpha));
      canvas.drawPath(roofDepth, _fill(roofCol, depthAlpha));
    }

    canvas.drawPath(
      _svg(
        'M4 10.1495C4 9.43777 4.37827 8.77964 4.99328 8.42137L10.915 4.97175C11.5312 4.61278 12.292 4.60909 12.9116 4.96209L18.9899 8.42462C19.6144 8.78035 20 9.44376 20 10.1624V17C20 18.1046 19.1046 19 18 19H6C4.89543 19 4 18.1046 4 17V10.1495Z',
      ),
      _fill(primary),
    );
    canvas.drawPath(
      _svg(
        'M9.25 12.9662C9.25 11.4474 10.4812 10.2162 12 10.2162C13.5188 10.2162 14.75 11.4474 14.75 12.9662V19H9.25V12.9662Z',
      ),
      _fill(accent),
    );
    _matrix2D(
      canvas,
      -0.838671,
      -0.544639,
      -0.544639,
      0.838671,
      21.8411,
      9.50193,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 12, 1.5),
          const Radius.circular(0.75),
        ),
        _fill(accent),
      ),
    );
    _matrix2D(
      canvas,
      0,
      -1,
      -1,
      0,
      18.6119,
      8.5,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 4.5, 1.5),
          const Radius.circular(0.75),
        ),
        _fill(accent),
      ),
    );
    _rotateAt(
      canvas,
      -33,
      2.14663,
      9.50193,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.14663, 9.50193, 12, 1.5),
          const Radius.circular(0.75),
        ),
        _fill(accent),
      ),
    );
  }

  void _paintWallet(Canvas canvas, double amount) {
    _translate(canvas, 0, -amount, () {
      canvas.drawPath(
        _svg(
          'M3.15 7.25c.03-1.15.71-1.94 1.83-2.16l11.96-2.37c1.12-.22 2.16.66 2.16 1.8v5.26H3.15Z',
        ),
        _fill(accent),
      );
    });
    canvas.drawPath(
      _svg(
        'M4.85 6.9h13.3a2.55 2.55 0 0 1 2.55 2.55v8.8a2.55 2.55 0 0 1-2.55 2.55H4.85a2.75 2.75 0 0 1-2.75-2.75v-8.4A2.75 2.75 0 0 1 4.85 6.9Z',
      ),
      _fill(primary),
    );
    _translate(canvas, 0.75 * amount, 0, () {
      canvas.drawPath(
        _svg(
          'M16.58 11.25h4.5c.48 0 .87.39.87.87v3.46c0 .48-.39.87-.87.87h-4.5a2.6 2.6 0 0 1 0-5.2Z',
        ),
        _fill(accent),
      );
      canvas.drawCircle(const Offset(17, 13.85), 0.95, _fill(primary));
    });
  }

  void _paintPackage(Canvas canvas, double amount) {
    canvas.drawPath(
      _svg(
        'm11.15 2.55-8.03 4.1a1.5 1.5 0 0 0-.82 1.34v8.35c0 .6.34 1.15.88 1.42l8.05 4.04c.49.24 1.07.24 1.56 0l8.03-4.04c.54-.27.88-.82.88-1.42V8a1.5 1.5 0 0 0-.82-1.34l-8.03-4.1a1.88 1.88 0 0 0-1.7 0Z',
      ),
      _fill(primary),
    );
    _rotateAt(canvas, -3.5 * amount, 3.4, 7.2, () {
      canvas.drawPath(
        _svg(
          'm11.15 2.55-7.9 4.03a.63.63 0 0 0 0 1.12l8.13 4.13c.39.19.85.19 1.24 0l8.13-4.13a.63.63 0 0 0 0-1.12l-7.9-4.03a1.88 1.88 0 0 0-1.7 0Z',
        ),
        _fill(accent),
      );
      canvas.drawPath(
        _svg('m14.52 3.4 2.72 1.39-9 4.59-2.72-1.39Z'),
        _fill(primary),
      );
      canvas.drawPath(
        _svg('m5.52 7.99 2.72 1.39v4.12l-1.34-1.25-1.38-.15Z'),
        _fill(accent),
      );
    });
    canvas.drawPath(_svg('M12 12.1v7.65'), _stroke(accent, 1.1));
  }

  void _paintLayers(Canvas canvas, double t) {
    final rearrange = _pulse(t, 0.15, 0.46, 0.57, 0.94);
    final follow = _pulse(t, 0.22, 0.53, 0.61, 1.0);
    final lift = _pulse(t, 0.0, 0.15, 0.65, 0.96);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(11, 3, 2, 17),
        const Radius.circular(1),
      ),
      _fill(accent),
    );

    _translate(
      canvas,
      -0.25 * lift,
      -4.0 * follow,
      () => canvas.drawPath(
        _svg('M10 11L10 14L8.5 14C7.67157 14 7 13.3284 7 12.5C7 11.6716 7.67157 11 8.5 11L10 11Z'),
        _fill(accent),
      ),
    );
    _translate(
      canvas,
      -0.5 * follow,
      0,
      () => canvas.drawPath(
        _svg('M10 15L10 18L4.5 18C3.67157 18 3 17.3284 3 16.5C3 15.6716 3.67157 15 4.5 15L10 15Z'),
        _fill(accent),
      ),
    );
    _translate(
      canvas,
      0.65 * lift,
      4.0 * follow,
      () => canvas.drawPath(
        _svg('M14 7L14 10L16.5 10C17.3284 10 18 9.32843 18 8.5C18 7.67157 17.3284 7 16.5 7L14 7Z'),
        _fill(primary),
      ),
    );
    _translate(
      canvas,
      0.35 * lift,
      4.0 * rearrange,
      () => canvas.drawPath(
        _svg('M14 11L14 14L20.5 14C21.3284 14 22 13.3284 22 12.5C22 11.6716 21.3284 11 20.5 11L14 11Z'),
        _fill(primary),
      ),
    );
    _translate(
      canvas,
      0.8 * lift,
      -8.0 * follow,
      () => canvas.drawPath(
        _svg('M14 15L14 18L16.5 18C17.3284 18 18 17.3284 18 16.5C18 15.6716 17.3284 15 16.5 15L14 15Z'),
        _fill(primary),
      ),
    );
    _translate(
      canvas,
      -0.65 * lift,
      4.0 * rearrange,
      () => canvas.drawPath(
        _svg('M10 7L10 10L5.5 10C4.67157 10 4 9.32843 4 8.5C4 7.67157 4.67157 7 5.5 7L10 7Z'),
        _fill(accent),
      ),
    );
  }

  void _paintUser(Canvas canvas, double t) {
    final glance = _pulse(t, 0.0, 0.25, 0.35, 0.70);
    final nod = _pulse(t, 0.32, 0.50, 0.50, 0.80);
    final follow = _pulse(t, 0.12, 0.37, 0.45, 0.90);

    canvas.drawCircle(const Offset(12, 12), 10, _fill(primary));

    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10)),
    );
    _translate(canvas, 0.35 * follow, -0.3 * follow, () {
      canvas.drawCircle(const Offset(12, 24), 9, _fill(accent));
    });
    canvas.restore();

    _translate(canvas, 0.9 * glance, -0.3 * glance + 0.7 * nod, () {
      canvas.drawCircle(const Offset(12, 10), 4, _fill(accent));
    });
  }

  void _paintLock(Canvas canvas, double amount) {
    _translate(
      canvas,
      0,
      -1.15 * amount,
      () => _rotateAt(canvas, -4.0 * amount, 7.15, 10.5, () {
        canvas.drawPath(
          _svg('M7.15 10.5V7.85a4.85 4.85 0 0 1 9.7 0v2.65'),
          _stroke(accent, 2.7),
        );
      }),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.75, 9.25, 16.5, 12.2),
        const Radius.circular(2.8),
      ),
      _fill(primary),
    );
    _rotateAt(canvas, 15.0 * amount, 12, 14.1, () {
      canvas.drawPath(
        _svg(
          'M13.9 14.1a1.9 1.9 0 1 0-2.96 1.58l-.36 2.02c-.06.36.21.68.57.68h1.7c.36 0 .63-.32.57-.68l-.36-2.02c.51-.34.84-.92.84-1.58Z',
        ),
        _fill(accent),
      );
    });
  }

  void _paintKey(Canvas canvas, double amount) {
    _translate(canvas, -0.9 * amount, 0.9 * amount, () {
      canvas.drawPath(
        _svg(
          'm12.95 9.2 3.05 3.05-8.2 8.2c-.31.31-.73.48-1.17.48H3.45a.8.8 0 0 1-.8-.8v-2.05c0-.42.17-.83.47-1.13l2.09-2.09h1.95v-1.95h1.95v-1.65Z',
        ),
        _fill(accent),
      );
    });
    _rotateAt(canvas, 4.0 * amount, 17.2, 6.65, () {
      canvas.drawPath(
        _svg(
          'M21.8 7.95a5.95 5.95 0 1 1-11.9 0 5.95 5.95 0 1 1 11.9 0Zm-2.95-1.3a1.65 1.65 0 1 0-3.3 0 1.65 1.65 0 1 0 3.3 0Z',
          PathFillType.evenOdd,
        ),
        _fill(primary),
      );
      canvas.drawPath(
        _svg(
          'M19.7 6.65a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0Zm-.85 0a1.65 1.65 0 1 0-3.3 0 1.65 1.65 0 1 0 3.3 0Z',
          PathFillType.evenOdd,
        ),
        _fill(accent),
      );
    });
  }

  void _paintBell(Canvas canvas, double t) {
    final envelope = _pulse(t, 0.0, 0.1, 0.1, 1.0);
    final swing = math.sin(t * math.pi * 5.0) * envelope;
    final clapper = math.sin(math.max(0.0, t - 0.05) * math.pi * 5.0) * envelope;
    final rimCol = Color.lerp(primary, accent, 0.85)!;

    canvas.drawPath(
      _svg(
        'M10 4C10 2.89543 10.8954 2 12 2C13.1046 2 14 2.89543 14 4V4.4C14 4.73137 13.7314 5 13.4 5H10.6C10.2686 5 10 4.73137 10 4.4V4Z',
      ),
      _fill(accent),
    );
    _rotateAt(canvas, 10.0 * swing, 12, 4, () {
      canvas.drawPath(
        _svg(
          'M6 10C6 6.68629 8.68629 4 12 4C15.3137 4 18 6.68629 18 10V16.4444C18 17.3036 17.3036 18 16.4444 18H7.55556C6.69645 18 6 17.3036 6 16.4444V10Z',
        ),
        _fill(primary),
      );
      canvas.drawPath(
        _svg(
          'M5 17C5 16.4477 5.44772 16 6 16H18C18.5523 16 19 16.4477 19 17C19 17.5523 18.5523 18 18 18H6C5.44772 18 5 17.5523 5 17Z',
        ),
        _fill(rimCol),
      );
    });
    _translate(
      canvas,
      -0.65 * clapper,
      0,
      () => _rotateAt(canvas, -12.0 * clapper, 12, 18, () {
        canvas.drawPath(
          _svg(
            'M9 19.3333C9 20.2538 9.74619 21 10.6667 21H13.3333C14.2538 21 15 20.2538 15 19.3333C15 19.1492 14.8508 19 14.6667 19H9.33333C9.14924 19 9 19.1492 9 19.3333Z',
          ),
          _fill(primary),
        );
      }),
    );
  }

  void _paintSend(Canvas canvas, double amount) {
    canvas.drawPath(
      _svg(
        'M2.7 10.05 20.55 2.8c.74-.3 1.41.29 1.23 1.06l-3.78 15.9c-.21.9-1.27 1.3-2.02.77l-4.63-3.29-2.5 3.03c-.45.55-1.33.27-1.38-.45l-.47-6.2-4.42-1.64c-.96-.36-.91-1.55.12-1.93Z',
      ),
      _fill(primary),
    );
    _rotateAt(canvas, -3.0 * amount, 18.92, 5.56, () {
      canvas.drawPath(
        _svg('m7.02 13.62 11.9-8.06-9.7 9.9-.5 4.99c-.46.32-1.12.02-1.16-.6Z'),
        _fill(accent),
      );
    });
    _rotateAt(canvas, 4.0 * amount, 20.22, 4.51, () {
      canvas.drawPath(
        _svg('m9.22 15.46 11-10.95-2.94 13.15c-.17.8-1.11 1.15-1.76.68Z'),
        _fill(accent),
      );
    });
  }

  void _paintSettings(Canvas canvas, double t) {
    final angle = 368.0 * _easeBetween(t, 0.0, 0.8) - 8.0 * _easeBetween(t, 0.8, 1.0);
    final squeeze = _pulse(t, 0.08, 0.3, 0.45, 0.7);
    final rebound = _pulse(t, 0.65, 0.8, 0.8, 1.0);
    final scale = 1.0 - 0.06 * squeeze + 0.02 * rebound;

    _rotateAt(canvas, angle, 12, 12, () {
      canvas.drawPath(
        _svg(
          'M9.41696 4.52619C10.5583 2.52624 13.4417 2.52624 14.583 4.52619C15.115 5.45828 16.1078 6.03149 17.181 6.02611C19.4837 6.01458 20.9254 8.51166 19.764 10.5001C19.2228 11.4268 19.2228 12.5732 19.764 13.4999C20.9254 15.4883 19.4837 17.9854 17.181 17.9739C16.1078 17.9685 15.115 18.5417 14.583 19.4738C13.4417 21.4738 10.5583 21.4738 9.41696 19.4738C8.88503 18.5417 7.89219 17.9685 6.81901 17.9739C4.51633 17.9854 3.07463 15.4883 4.23597 13.4999C4.77721 12.5732 4.77721 11.4268 4.23597 10.5001C3.07464 8.51166 4.51633 6.01458 6.81901 6.02611C7.89219 6.03149 8.88503 5.45828 9.41696 4.52619Z',
        ),
        _fill(primary),
      );
    });
    _scaleAt(canvas, scale, scale, 12, 12, () {
      canvas.drawCircle(const Offset(12, 12), 5, _fill(accent));
    });
    canvas.drawCircle(const Offset(12, 12), 2, _fill(primary));
  }

  void _paintTouch(Canvas canvas, double t) {
    final press = _pulse(t, 0.0, 0.18, 0.24, 0.50);
    final release = _pulse(t, 0.36, 0.56, 0.56, 0.80);
    final wave = _pulse(t, 0.16, 0.32, 0.40, 0.68);
    final echo = _pulse(t, 0.32, 0.48, 0.54, 0.90);

    canvas.drawPath(
      _svg(
        'M11.1063 12.3016C11.1063 10.6445 12.6892 9.44591 14.2842 9.89523L18.2842 11.0221C19.3619 11.3257 20.1063 12.3088 20.1063 13.4284V18.5C20.1063 19.8807 18.9871 21 17.6063 21H13.6063C12.2256 21 11.1063 19.8807 11.1063 18.5V12.3016Z',
      ),
      _fill(primary),
    );
    _scaleAt(
      canvas,
      1.0,
      1.0 - 0.045 * press + 0.01 * release,
      12.1063,
      21,
      () => canvas.drawPath(
        _svg(
          'M10.1063 5C10.1063 3.89543 11.0018 3 12.1063 3C13.2109 3 14.1063 3.89543 14.1063 5V21H12.1063C11.0018 21 10.1063 20.1046 10.1063 19V5Z',
        ),
        _fill(primary),
      ),
    );
    _rotateAt(
      canvas,
      -3.5 * press,
      12.1,
      21,
      () => canvas.drawPath(
        _svg(
          'M4.97953 13.2372C4.5216 12.2571 4.93438 11.0908 5.90691 10.6169C6.91459 10.1259 8.12857 10.5678 8.58492 11.5916L12.7785 21L9.87945 21C9.10272 21 8.39623 20.5503 8.06746 19.8466L4.97953 13.2372Z',
        ),
        _fill(primary),
      ),
    );
    _translate(
      canvas,
      0.25 * wave,
      -0.3 * wave,
      () => _scaleAt(
        canvas,
        1.0 + 0.14 * wave,
        1.0 + 0.14 * wave,
        12.1,
        4,
        () => canvas.drawPath(
          _svg('M13.1063 2C13.7107 2.15108 15.01 2.81586 15.3726 4.26627'),
          _stroke(accent, 1.25, 1.0 - 0.4 * press),
        ),
      ),
    );
    if (echo > 0.01) {
      _translate(
        canvas,
        0.7 * echo,
        -0.65 * echo,
        () => _scaleAt(
          canvas,
          1.0 + 0.2 * echo,
          1.0 + 0.2 * echo,
          12.1,
          4,
          () => canvas.drawPath(
            _svg('M13.1063 2C13.7107 2.15108 15.01 2.81586 15.3726 4.26627'),
            _stroke(accent, 1.15, 0.6 * echo),
          ),
        ),
      );
    }
  }

  void _paintSearch(Canvas canvas, double t) {
    final sweep = _easeBetween(t, 0.08, 0.85);
    final adjust = math.sin(t * math.pi * 2.0) * _pulse(t, 0.0, 0.12, 0.65, 1.0);

    _rotateAt(
      canvas,
      4.0 * adjust,
      13.7678,
      12,
      () => _rotateAt(
        canvas,
        45,
        13.7678,
        12,
        () => canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13.7678, 12, 10.0545, 2.5),
            const Radius.circular(1.25),
          ),
          _fill(primary),
        ),
      ),
    );
    canvas.drawCircle(const Offset(9.5, 9.5), 6.5, _fill(primary));
    canvas.drawCircle(const Offset(9.5, 9.5), 4.5, _fill(accent));

    final reflectAlpha = 0.55 * _pulse(t, 0.08, 0.20, 0.68, 0.92);
    if (reflectAlpha > 0.01) {
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: const Offset(9.5, 9.5), radius: 4.5)),
      );
      _translate(canvas, -8.0 + 16.0 * sweep, 0, () {
        canvas.drawPath(
          _svg('M6 14L11 5H13L8 14Z'),
          _fill(Colors.white, reflectAlpha),
        );
      });
      canvas.restore();
    }
  }

  void _paintClock(Canvas canvas, double t) {
    final press = _pulse(t, 0.0, 0.12, 0.15, 0.30);
    final sweep = 360.0 * _easeBetween(t, 0.16, 0.84);
    final click = _pulse(t, 0.80, 0.88, 0.88, 1.0);

    canvas.drawCircle(const Offset(12, 13.9153), 8.0847, _fill(primary));
    _rotateAt(
      canvas,
      sweep + 4.0 * click,
      12,
      13.9153,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(11.3892, 9.32711, 1.22165, 5.3698),
          const Radius.circular(0.610823),
        ),
        _fill(accent),
      ),
    );
    _rotateAt(
      canvas,
      12.0 * _pulse(t, 0.20, 0.62, 0.72, 1.0),
      12,
      13.9153,
      () => _rotateAt(
        canvas,
        134.469,
        15.8517,
        17.0907,
        () => canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(15.8517, 17.0907, 1.22165, 5.3973),
            const Radius.circular(0.610823),
          ),
          _fill(accent),
        ),
      ),
    );
    _translate(
      canvas,
      0,
      0.55 * press,
      () => canvas.drawPath(
        _svg(
          'M9.18408 3.79374C9.02349 3.09451 9.45299 2.40099 10.0466 2.40099H13.9534C14.547 2.40099 14.9765 3.09451 14.8159 3.79374L14.6226 4.6355C14.5391 4.99887 14.3117 5.27596 14.0287 5.38482C13.8585 5.45029 13.6711 5.4091 13.4945 5.36368C12.3672 5.07375 11.6339 5.0721 10.5069 5.36298C10.3293 5.4088 10.1409 5.45043 9.96992 5.38429C9.68755 5.27506 9.46072 4.99828 9.3774 4.6355L9.18408 3.79374Z',
        ),
        _fill(accent),
      ),
    );
    _translate(
      canvas,
      -0.22 * click,
      0.22 * click,
      () => canvas.drawPath(
        _svg(
          'M17.4147 6.29624C17.9969 5.7141 18.9407 5.7141 19.5229 6.29624C20.105 6.87838 20.105 7.82222 19.5229 8.40436L19.4007 8.5265C19.2346 8.69259 18.9543 8.6381 18.8448 8.43028C18.5071 7.78898 18.1129 7.39195 17.3669 6.9807C17.1643 6.86906 17.1172 6.59377 17.2807 6.43026L17.4147 6.29624Z',
        ),
        _fill(accent),
      ),
    );
  }

  void _paintTrash(Canvas canvas, double amount) {
    canvas.drawPath(
      _svg('M5.5 7.5h13l-.88 11.58a2.45 2.45 0 0 1-2.45 2.27H8.83a2.45 2.45 0 0 1-2.45-2.27Z'),
      _fill(primary),
    );
    canvas.drawPath(_svg('m9.5 10.8.4 6.75m4.6-6.75-.4 6.75'), _stroke(accent, 1.4));
    _rotateAt(canvas, -10.0 * amount, 4.5, 7.3, () {
      canvas.drawPath(
        _svg('M9 6V4.4c0-.87.7-1.57 1.57-1.57h2.86c.87 0 1.57.7 1.57 1.57V6'),
        _stroke(primary, 2.1),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.55, 5.55, 16.9, 2.6),
          const Radius.circular(1.3),
        ),
        _fill(accent),
      );
    });
  }

  void _paintClipboard(Canvas canvas, double amount) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.3, 4.3, 15.4, 17.2),
        const Radius.circular(2.6),
      ),
      _fill(primary),
    );
    _translate(
      canvas,
      0,
      -0.7 * amount,
      () => canvas.drawPath(
        _svg(
          'M9.5 3.7a2.58 2.58 0 0 1 5 0h1.25c.83 0 1.5.67 1.5 1.5V7a1 1 0 0 1-1 1h-8.5a1 1 0 0 1-1-1V5.2c0-.83.67-1.5 1.5-1.5ZM12.7 3.95a.7.7 0 1 0-1.4 0 .7.7 0 1 0 1.4 0Z',
          PathFillType.evenOdd,
        ),
        _fill(accent),
      ),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7.8, 11, 8.4, 1.9),
        const Radius.circular(0.95),
      ),
      _fill(accent),
    );
    _scaleAt(
      canvas,
      1.0 + 0.27 * amount,
      1.0,
      7.8,
      15.95,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(7.8, 15, 5.55, 1.9),
          const Radius.circular(0.95),
        ),
        _fill(accent),
      ),
    );
  }

  void _paintCamera(Canvas canvas, double amount) {
    _translate(
      canvas,
      0,
      0.7 * amount,
      () => canvas.drawPath(
        _svg(
          'M3 8.5v-.9a1.6 1.6 0 0 1 1.6-1.6h2.18l1.3-2a2.1 2.1 0 0 1 1.76-.95h4.02c.7 0 1.36.35 1.75.93L17 6h2.4A1.6 1.6 0 0 1 21 7.6v.9Z',
        ),
        _fill(accent),
      ),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1.8, 7.4, 20.4, 13.25),
        const Radius.circular(2.7),
      ),
      _fill(primary),
    );
    _scaleAt(canvas, 1.0 - 0.17 * amount, 1.0 - 0.17 * amount, 11.6, 13.8, () {
      canvas.drawCircle(const Offset(11.6, 13.8), 4.6, _fill(accent));
      canvas.drawCircle(const Offset(11.6, 13.8), 2.45, _fill(primary));
    });
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(17.5, 9.35, 2.5, 1.55),
        const Radius.circular(0.775),
      ),
      _fill(accent),
    );
  }

  void _paintCompass(Canvas canvas, double amount) {
    canvas.drawCircle(const Offset(12, 12), 10, _fill(primary));
    final tickPaint = _fill(accent, 1.0 - 0.35 * amount);
    canvas.drawCircle(const Offset(12, 4.8), 0.7, tickPaint);
    canvas.drawCircle(const Offset(12, 19.2), 0.7, tickPaint);
    _rotateAt(canvas, -26.0 * amount, 12, 12, () {
      canvas.drawPath(_svg('m16.8 6.3-1.95 7.91-7.65 3.49 1.95-7.91Z'), _fill(accent));
      canvas.drawPath(_svg('m8.97 15.66 1.29-4.26 2.86 2.26Z'), _fill(primary));
    });
    canvas.drawCircle(const Offset(12, 12), 0.87, _fill(primary));
  }

  void _paintTag(Canvas canvas, double amount) {
    _rotateAt(
      canvas,
      -8.0 * amount,
      7.25,
      7.25,
      () => canvas.drawPath(
        _svg(
          'M3 4.75A1.75 1.75 0 0 1 4.75 3h6.1c.91 0 1.78.36 2.43 1l7.6 7.6a2.35 2.35 0 0 1 0 3.32l-5.96 5.96a2.35 2.35 0 0 1-3.32 0L4 13.28a3.43 3.43 0 0 1-1-2.43ZM8.45 7.25a1.2 1.2 0 1 0-2.4 0 1.2 1.2 0 1 0 2.4 0Z',
          PathFillType.evenOdd,
        ),
        _fill(primary),
      ),
    );
    canvas.drawPath(
      _svg(
        'M9.8 7.25a2.55 2.55 0 1 1-5.1 0 2.55 2.55 0 1 1 5.1 0Zm-1.35 0a1.2 1.2 0 1 0-2.4 0 1.2 1.2 0 1 0 2.4 0Z',
        PathFillType.evenOdd,
      ),
      _fill(accent),
    );
    _rotateAt(
      canvas,
      -8.0 * amount,
      7.25,
      7.25,
      () => canvas.drawPath(_svg('m12.5 17.1 4.6-4.6'), _stroke(accent, 1.7)),
    );
  }

  void _paintWork(Canvas canvas, double t) {
    final lift = _pulse(t, 0.05, 0.24, 0.48, 0.80);
    final left = _pulse(t, 0.16, 0.34, 0.40, 0.70);
    final right = _pulse(t, 0.24, 0.42, 0.50, 0.80);
    final settle = _pulse(t, 0.58, 0.74, 0.74, 1.0);

    _translate(canvas, 0, -0.75 * lift, () {
      canvas.drawPath(
        _svg('M8.00057 4C7.44829 4 7 3.55228 7 3C7 2.44772 7.44829 2 8.00057 2H15.9994C16.5517 2 17 2.44772 17 3C17 3.55228 16.5517 4 15.9994 4H8.00057Z'),
        _fill(accent),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(7, 2, 2, 5), const Radius.circular(1)),
        _fill(accent),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(15, 2, 2, 5), const Radius.circular(1)),
        _fill(accent),
      );
    });
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(2, 6, 20, 15), const Radius.circular(2)),
      _fill(primary),
    );
    _translate(canvas, 0, 0.3 * settle, () {
      canvas.drawPath(
        _svg('M2 12H22V19C22 20.1046 21.1046 21 20 21H4C2.89543 21 2 20.1046 2 19V12Z'),
        _fill(accent),
      );
      _translate(
        canvas,
        0,
        -1.3 * left,
        () => _rotateAt(
          canvas,
          -8.0 * left,
          9,
          12,
          () => canvas.drawPath(
            _svg('M8 12H10V20C10 20.5523 9.55228 21 9 21C8.44772 21 8 20.5523 8 20V12Z'),
            _fill(primary),
          ),
        ),
      );
      _translate(
        canvas,
        0,
        -1.3 * right,
        () => _rotateAt(
          canvas,
          8.0 * right,
          15,
          12,
          () => canvas.drawPath(
            _svg('M14 12H16V20C16 20.5523 15.5523 21 15 21C14.4477 21 14 20.5523 14 20V12Z'),
            _fill(primary),
          ),
        ),
      );
    });
  }

  void _paintDatabase(Canvas canvas, double amount) {
    canvas.drawPath(
      _svg('M3.8 6.2h16.4v11.55c0 2.1-3.67 3.8-8.2 3.8s-8.2-1.7-8.2-3.8Z'),
      _fill(primary),
    );
    _translate(
      canvas,
      0,
      -0.6 * amount,
      () => canvas.drawPath(
        _svg('M3.8 10.1c1.81 1.48 5 2.25 8.2 2.25s6.39-.77 8.2-2.25v1.95c-1.86 1.39-4.99 2.12-8.2 2.12s-6.34-.73-8.2-2.12Z'),
        _fill(accent),
      ),
    );
    _translate(
      canvas,
      0,
      -0.3 * amount,
      () => canvas.drawPath(
        _svg('M3.8 14.55c1.81 1.48 5 2.25 8.2 2.25s6.39-.77 8.2-2.25v1.95c-1.86 1.39-4.99 2.12-8.2 2.12s-6.34-.73-8.2-2.12Z'),
        _fill(accent),
      ),
    );
    _translate(
      canvas,
      0,
      -0.95 * amount,
      () => canvas.drawOval(
        Rect.fromCenter(center: const Offset(12, 6.05), width: 16.4, height: 7.2),
        _fill(accent),
      ),
    );
  }

  void _paintPlug(Canvas canvas, double amount) {
    canvas.drawPath(
      _svg('M12 15.9v2.15a2.75 2.75 0 0 0 2.75 2.75h1.75'),
      _stroke(primary, 2.35),
    );
    _translate(canvas, 0, -0.85 * amount, () {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(7.8, 2.3, 2.15, 7.05), const Radius.circular(1.075)),
        _fill(accent),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(14.05, 2.3, 2.15, 7.05), const Radius.circular(1.075)),
        _fill(accent),
      );
    });
    canvas.drawPath(
      _svg('M5.55 7.65h12.9v3.95a6.45 6.45 0 0 1-12.9 0Z'),
      _fill(primary),
    );
    _translate(
      canvas,
      0,
      0.5 * amount,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(4.4, 7.15, 15.2, 2.55), const Radius.circular(1.275)),
        _fill(accent),
      ),
    );
  }

  void _paintBookmark(Canvas canvas, double amount) {
    canvas.drawPath(
      _svg('M4 5.75A3.25 3.25 0 0 1 7.25 2.5H12V7H5.25A1.25 1.25 0 0 1 4 5.75Z'),
      _fill(accent),
    );
    _scaleAt(
      canvas,
      1.0,
      1.0 + 0.06 * amount,
      13.25,
      3.0,
      () => canvas.drawPath(
        _svg('M7 5.5a3 3 0 0 1 3-3h6.5a3 3 0 0 1 3 3v14.8c0 .95-1.04 1.48-1.8.94l-4.45-3.15-4.45 3.15c-.76.54-1.8.01-1.8-.94Z'),
        _fill(primary),
      ),
    );
    _translate(
      canvas,
      0,
      0.22 * amount,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(10, 6.25, 6.5, 1.65), const Radius.circular(0.825)),
        _fill(accent),
      ),
    );
  }

  void _paintArchive(Canvas canvas, double amount) {
    canvas.drawPath(
      _svg('M3.65 7.65h16.7l-.95 10.9a2.45 2.45 0 0 1-2.44 2.23H7.04a2.45 2.45 0 0 1-2.44-2.23Z'),
      _fill(primary),
    );
    _translate(
      canvas,
      0,
      -amount,
      () => _rotateAt(
        canvas,
        -3.5 * amount,
        4.2,
        8.7,
        () => canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(2, 3.8, 20, 5.25), const Radius.circular(1.75)),
          _fill(accent),
        ),
      ),
    );
    _translate(
      canvas,
      0,
      0.65 * amount,
      () => canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(8.6, 11.8, 6.8, 2.05), const Radius.circular(1.025)),
        _fill(accent),
      ),
    );
  }

  @override
  bool shouldRepaint(_MonoIconPainter old) =>
      old.name != name ||
      old.progress != progress ||
      old.primary != primary ||
      old.accent != accent ||
      old.monochrome != monochrome;
}

/// Minimal SVG `d` path parser supporting M/m, L/l, H/h, V/v, C/c, S/s, Q/q, A/a, Z/z.
Path _parseSvgPath(String d, PathFillType fillType) {
  final path = Path()..fillType = fillType;
  var i = 0;
  final len = d.length;
  var cx = 0.0;
  var cy = 0.0;
  var sx = 0.0;
  var sy = 0.0;
  var prevCpX = 0.0;
  var prevCpY = 0.0;
  var lastWasCubic = false;
  var cmd = '';

  void skipWs() {
    while (i < len) {
      final c = d.codeUnitAt(i);
      if (c == 32 || c == 44 || c == 9 || c == 10 || c == 13) {
        i++;
      } else {
        break;
      }
    }
  }

  bool isCmdChar(int c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122);

  bool hasMoreNumbers() {
    skipWs();
    if (i >= len) return false;
    final c = d.codeUnitAt(i);
    return !isCmdChar(c);
  }

  double readNum() {
    skipWs();
    final start = i;
    if (i < len && (d.codeUnitAt(i) == 43 || d.codeUnitAt(i) == 45)) i++;
    while (i < len) {
      final c = d.codeUnitAt(i);
      if (c >= 48 && c <= 57) {
        i++;
      } else {
        break;
      }
    }
    if (i < len && d.codeUnitAt(i) == 46) {
      i++;
      while (i < len) {
        final c = d.codeUnitAt(i);
        if (c >= 48 && c <= 57) {
          i++;
        } else {
          break;
        }
      }
    }
    if (i < len && (d.codeUnitAt(i) == 101 || d.codeUnitAt(i) == 69)) {
      i++;
      if (i < len && (d.codeUnitAt(i) == 43 || d.codeUnitAt(i) == 45)) i++;
      while (i < len) {
        final c = d.codeUnitAt(i);
        if (c >= 48 && c <= 57) {
          i++;
        } else {
          break;
        }
      }
    }
    if (i == start) {
      i++;
      return 0.0;
    }
    return double.parse(d.substring(start, i));
  }

  bool readFlag() {
    skipWs();
    if (i < len && (d.codeUnitAt(i) == 48 || d.codeUnitAt(i) == 49)) {
      final res = d.codeUnitAt(i) == 49;
      i++;
      return res;
    }
    return readNum() != 0;
  }

  while (true) {
    skipWs();
    if (i >= len) break;
    final startI = i;
    final code = d.codeUnitAt(i);
    if (isCmdChar(code)) {
      cmd = d[i];
      i++;
    } else if (cmd.isEmpty) {
      break;
    }

    switch (cmd) {
      case 'M':
        cx = readNum();
        cy = readNum();
        path.moveTo(cx, cy);
        sx = cx;
        sy = cy;
        cmd = 'L';
        lastWasCubic = false;
        break;
      case 'm':
        cx += readNum();
        cy += readNum();
        path.moveTo(cx, cy);
        sx = cx;
        sy = cy;
        cmd = 'l';
        lastWasCubic = false;
        break;
      case 'L':
        while (hasMoreNumbers()) {
          cx = readNum();
          cy = readNum();
          path.lineTo(cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'l':
        while (hasMoreNumbers()) {
          cx += readNum();
          cy += readNum();
          path.lineTo(cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'H':
        while (hasMoreNumbers()) {
          cx = readNum();
          path.lineTo(cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'h':
        while (hasMoreNumbers()) {
          cx += readNum();
          path.lineTo(cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'V':
        while (hasMoreNumbers()) {
          cy = readNum();
          path.lineTo(cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'v':
        while (hasMoreNumbers()) {
          cy += readNum();
          path.lineTo(cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'C':
        while (hasMoreNumbers()) {
          final x1 = readNum();
          final y1 = readNum();
          final x2 = readNum();
          final y2 = readNum();
          cx = readNum();
          cy = readNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
          prevCpX = x2;
          prevCpY = y2;
          lastWasCubic = true;
        }
        break;
      case 'c':
        while (hasMoreNumbers()) {
          final x1 = cx + readNum();
          final y1 = cy + readNum();
          final x2 = cx + readNum();
          final y2 = cy + readNum();
          cx += readNum();
          cy += readNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
          prevCpX = x2;
          prevCpY = y2;
          lastWasCubic = true;
        }
        break;
      case 'S':
        while (hasMoreNumbers()) {
          final x1 = lastWasCubic ? (2.0 * cx - prevCpX) : cx;
          final y1 = lastWasCubic ? (2.0 * cy - prevCpY) : cy;
          final x2 = readNum();
          final y2 = readNum();
          cx = readNum();
          cy = readNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
          prevCpX = x2;
          prevCpY = y2;
          lastWasCubic = true;
        }
        break;
      case 's':
        while (hasMoreNumbers()) {
          final x1 = lastWasCubic ? (2.0 * cx - prevCpX) : cx;
          final y1 = lastWasCubic ? (2.0 * cy - prevCpY) : cy;
          final x2 = cx + readNum();
          final y2 = cy + readNum();
          cx += readNum();
          cy += readNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
          prevCpX = x2;
          prevCpY = y2;
          lastWasCubic = true;
        }
        break;
      case 'Q':
        while (hasMoreNumbers()) {
          final x1 = readNum();
          final y1 = readNum();
          cx = readNum();
          cy = readNum();
          path.quadraticBezierTo(x1, y1, cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'q':
        while (hasMoreNumbers()) {
          final x1 = cx + readNum();
          final y1 = cy + readNum();
          cx += readNum();
          cy += readNum();
          path.quadraticBezierTo(x1, y1, cx, cy);
        }
        lastWasCubic = false;
        break;
      case 'A':
        while (hasMoreNumbers()) {
          final rx = readNum();
          final ry = readNum();
          final rot = readNum();
          final largeArc = readFlag();
          final sweep = readFlag();
          cx = readNum();
          cy = readNum();
          path.arcToPoint(
            Offset(cx, cy),
            radius: Radius.elliptical(rx, ry),
            rotation: rot,
            largeArc: largeArc,
            clockwise: sweep,
          );
        }
        lastWasCubic = false;
        break;
      case 'a':
        while (hasMoreNumbers()) {
          final rx = readNum();
          final ry = readNum();
          final rot = readNum();
          final largeArc = readFlag();
          final sweep = readFlag();
          final nx = cx + readNum();
          final ny = cy + readNum();
          path.arcToPoint(
            Offset(nx, ny),
            radius: Radius.elliptical(rx, ry),
            rotation: rot,
            largeArc: largeArc,
            clockwise: sweep,
          );
          cx = nx;
          cy = ny;
        }
        lastWasCubic = false;
        break;
      case 'Z':
      case 'z':
        path.close();
        cx = sx;
        cy = sy;
        lastWasCubic = false;
        break;
      default:
        lastWasCubic = false;
        break;
    }

    if (i == startI) {
      i++;
    }
  }
  return path;
}
