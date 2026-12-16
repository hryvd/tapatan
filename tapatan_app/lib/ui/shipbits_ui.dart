import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import 'shipbits_icons.dart';
import 'tokens.dart';

/// 1. Shipbits GooTabs: Two-spring capsule indicator whose leading & trailing
/// ends stretch with a subtle waist curve as selection travels across tabs.
class ShipbitsGooTabs extends StatefulWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final List<MonoIconName>? icons;
  final double height;
  final Color? trackColor;
  final Color? pillColor;
  final Color? activeTextColor;
  final Color? inactiveTextColor;

  const ShipbitsGooTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.icons,
    this.height = 40,
    this.trackColor,
    this.pillColor,
    this.activeTextColor,
    this.inactiveTextColor,
  });

  @override
  State<ShipbitsGooTabs> createState() => _ShipbitsGooTabsState();
}

class _ShipbitsGooTabsState extends State<ShipbitsGooTabs>
    with TickerProviderStateMixin {
  late final AnimationController _headCtrl;
  late final AnimationController _tailCtrl;
  Timer? _tailTimer;

  @override
  void initState() {
    super.initState();
    final initial = widget.selectedIndex.toDouble();
    _headCtrl = AnimationController.unbounded(vsync: this, value: initial);
    _tailCtrl = AnimationController.unbounded(vsync: this, value: initial);
  }

  @override
  void didUpdateWidget(ShipbitsGooTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _animateTo(widget.selectedIndex.toDouble());
    }
  }

  void _animateTo(double target) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _tailTimer?.cancel();
    _tailTimer = null;

    if (reduce) {
      _headCtrl.value = target;
      _tailCtrl.value = target;
      return;
    }

    const headSpring = SpringDescription(mass: 1.0, stiffness: 520, damping: 42);
    const tailSpring = SpringDescription(mass: 1.0, stiffness: 310, damping: 32);

    _headCtrl.animateWith(
      SpringSimulation(headSpring, _headCtrl.value, target, 0),
    );
    _tailTimer = Timer(const Duration(milliseconds: 52), () {
      if (!mounted) return;
      _tailCtrl.animateWith(
        SpringSimulation(tailSpring, _tailCtrl.value, target, 0),
      );
    });
  }

  @override
  void dispose() {
    _tailTimer?.cancel();
    _tailTimer = null;
    _headCtrl.dispose();
    _tailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = math.max(1, widget.labels.length);
    final trackCol = widget.trackColor ?? T.trackBg;
    final pillCol = widget.pillColor ?? Colors.white;
    final activeTextCol = widget.activeTextColor ?? T.ink;
    final inactiveTextCol = widget.inactiveTextColor ?? T.inkMuted;

    return Container(
      height: widget.height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackCol,
        borderRadius: BorderRadius.circular(widget.height / 2),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final innerW = constraints.maxWidth.isFinite ? constraints.maxWidth : 300.0;
          final innerH = widget.height - 8;
          final segW = innerW / n;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_headCtrl, _tailCtrl]),
                  builder: (_, _) => CustomPaint(
                    painter: _GooCapsulePainter(
                      headIndex: _headCtrl.value,
                      tailIndex: _tailCtrl.value,
                      segmentWidth: segW,
                      capsuleHeight: innerH,
                      color: pillCol,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < widget.labels.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == widget.selectedIndex,
                        button: true,
                        label: widget.labels[i],
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onChanged(i),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (widget.icons != null &&
                                        i < widget.icons!.length) ...[
                                      ShipbitsMonoIcon(
                                        name: widget.icons![i],
                                        size: 14,
                                        active: i == widget.selectedIndex,
                                        primaryColor: i == widget.selectedIndex
                                            ? T.teal
                                            : inactiveTextCol,
                                        accentColor: i == widget.selectedIndex
                                            ? T.tealMint
                                            : inactiveTextCol.withValues(alpha: 0.65),
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                    AnimatedDefaultTextStyle(
                                      duration: const Duration(milliseconds: 180),
                                      style: T.text(
                                        12.5,
                                        w: i == widget.selectedIndex
                                            ? T.w700
                                            : T.w600,
                                        color: i == widget.selectedIndex
                                            ? activeTextCol
                                            : inactiveTextCol,
                                      ),
                                      child: Text(widget.labels[i]),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GooCapsulePainter extends CustomPainter {
  final double headIndex;
  final double tailIndex;
  final double segmentWidth;
  final double capsuleHeight;
  final Color color;

  _GooCapsulePainter({
    required this.headIndex,
    required this.tailIndex,
    required this.segmentWidth,
    required this.capsuleHeight,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final h = capsuleHeight;
    final r = h / 2.0;
    final headPx = headIndex * segmentWidth;
    final tailPx = tailIndex * segmentWidth;
    final left = math.min(headPx, tailPx) + r;
    final right = math.max(headPx, tailPx) + math.max(r, segmentWidth - r);
    final mid = (left + right) / 2.0;
    final dist = (headPx - tailPx).abs();
    final waist = (h * 0.28) * (1.0 - math.exp(-dist / 48.0));
    final reach = (right - left) * 0.26;

    final path = Path()
      ..moveTo(left, 0)
      ..cubicTo(left + reach, 0, mid - reach, waist, mid, waist)
      ..cubicTo(mid + reach, waist, right - reach, 0, right, 0)
      ..arcToPoint(
        Offset(right, h),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..cubicTo(right - reach, h, mid + reach, h - waist, mid, h - waist)
      ..cubicTo(mid - reach, h - waist, left + reach, h, left, h)
      ..arcToPoint(
        Offset(left, 0),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..close();

    canvas.drawShadow(path, const Color(0x280B1220), 6, true);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_GooCapsulePainter old) =>
      old.headIndex != headIndex ||
      old.tailIndex != tailIndex ||
      old.segmentWidth != segmentWidth ||
      old.capsuleHeight != capsuleHeight ||
      old.color != color;
}

/// 2. Shipbits RollingNumber: Per-digit vertical wheel reel using tabular figures.
/// Exposes one clean accessible reading while rolling changed digits smoothly.
class ShipbitsRollingNumber extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Duration duration;

  const ShipbitsRollingNumber({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(milliseconds: 420),
  });

  @override
  Widget build(BuildContext context) {
    final tabularStyle = style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final chars = text.split('');
    final lineHeight = (style.height ?? 1.15) * (style.fontSize ?? 16.0);

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < chars.length; i++)
              _DigitOrGlyph(
                key: ValueKey('pos-${chars.length - i}-${chars[i].codeUnitAt(0) >= 48 && chars[i].codeUnitAt(0) <= 57 ? 'd' : chars[i]}'),
                char: chars[i],
                style: tabularStyle,
                slotHeight: lineHeight,
                duration: duration,
              ),
          ],
        ),
      ),
    );
  }
}

class _DigitOrGlyph extends StatefulWidget {
  final String char;
  final TextStyle style;
  final double slotHeight;
  final Duration duration;

  const _DigitOrGlyph({
    super.key,
    required this.char,
    required this.style,
    required this.slotHeight,
    required this.duration,
  });

  @override
  State<_DigitOrGlyph> createState() => _DigitOrGlyphState();
}

class _DigitOrGlyphState extends State<_DigitOrGlyph>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late double _fromDigit;
  late double _toDigit;

  bool get _isDigit {
    final code = widget.char.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }

  int get _digitVal => _isDigit ? (widget.char.codeUnitAt(0) - 48) : 0;

  @override
  void initState() {
    super.initState();
    _fromDigit = _digitVal.toDouble();
    _toDigit = _digitVal.toDouble();
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(_DigitOrGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDigit) return;
    final next = _digitVal.toDouble();
    if (next == _toDigit) return;

    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final cur = (_fromDigit + (_toDigit - _fromDigit) * _ctrl.value) % 10.0;
    _fromDigit = cur;
    _toDigit = next < cur ? next + 10.0 : next;
    if (reduce) {
      _fromDigit = next;
      _toDigit = next;
      _ctrl.value = 1.0;
    } else {
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDigit) {
      return SizedBox(
        height: widget.slotHeight,
        child: Center(child: Text(widget.char, style: widget.style)),
      );
    }

    return SizedBox(
      height: widget.slotHeight,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) {
            final t = const Cubic(0.24, 0.72, 0.2, 1.0).transform(_ctrl.value);
            final cur = _fromDigit + (_toDigit - _fromDigit) * t;
            final wrapped = cur % 10.0;
            final base = wrapped.floor() % 10;
            final next = (base + 1) % 10;
            final frac = wrapped - wrapped.floor();

            return Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, -frac * widget.slotHeight),
                  child: Text('$base', style: widget.style),
                ),
                if (frac > 0.001)
                  Transform.translate(
                    offset: Offset(0, (1.0 - frac) * widget.slotHeight),
                    child: Text('$next', style: widget.style),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 3. Shipbits SmoothAccordion: Interruption-safe height reveal that reverses
/// cleanly from any mid-flight pose without jumping.
class ShipbitsSmoothAccordion extends StatelessWidget {
  final bool expanded;
  final Widget child;
  final Duration duration;

  const ShipbitsSmoothAccordion({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = const Duration(milliseconds: 280),
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dur = reduce ? Duration.zero : duration;
    return ClipRect(
      child: AnimatedSize(
        duration: dur,
        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
        alignment: Alignment.topCenter,
        child: AnimatedOpacity(
          duration: reduce
              ? Duration.zero
              : Duration(milliseconds: math.max(140, (duration.inMilliseconds * 0.75).round())),
          curve: Curves.easeOutCubic,
          opacity: expanded ? 1.0 : 0.0,
          child: expanded ? child : const SizedBox(width: double.infinity, height: 0),
        ),
      ),
    );
  }
}

/// 4. Shipbits StorageMeter: Segmented capacity bar with interactive legend chips
/// and smooth accordion detail disclosure.
class MeterSegment {
  final String label;
  final double value;
  final Color color;
  final String? detail;

  const MeterSegment({
    required this.label,
    required this.value,
    required this.color,
    this.detail,
  });
}

class ShipbitsStorageMeter extends StatefulWidget {
  final List<MeterSegment> segments;
  final double capacity;
  final String Function(double value)? formatValue;
  final String? caption;

  const ShipbitsStorageMeter({
    super.key,
    required this.segments,
    required this.capacity,
    this.formatValue,
    this.caption,
  });

  @override
  State<ShipbitsStorageMeter> createState() => _ShipbitsStorageMeterState();
}

class _ShipbitsStorageMeterState extends State<ShipbitsStorageMeter> {
  int? _openIdx;

  String _fmt(double v) =>
      widget.formatValue != null ? widget.formatValue!(v) : v.toStringAsFixed(0);

  @override
  Widget build(BuildContext context) {
    final nonZero = <int>[
      for (var i = 0; i < widget.segments.length; i++)
        if (widget.segments[i].value > 0) i,
    ];
    final safeCap = widget.capacity > 0
        ? widget.capacity
        : widget.segments.fold<double>(0, (s, e) => s + e.value);
    final totalUsed = widget.segments.fold<double>(0, (s, e) => s + e.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.caption != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(widget.caption!, style: T.text(11.5, w: T.w600, color: T.inkMuted)),
              ShipbitsRollingNumber(
                text: _fmt(totalUsed),
                style: T.text(13, w: T.w800, color: T.ink),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 12,
            color: T.trackBg,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxW = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : 280.0;
                final gapTotal = math.max(0, nonZero.length - 1) * 2.5;
                final avail = math.max(0.0, maxW - gapTotal);
                return Row(
                  children: [
                    for (var k = 0; k < nonZero.length; k++) ...[
                      if (k > 0) const SizedBox(width: 2.5),
                      Builder(builder: (_) {
                        final idx = nonZero[k];
                        final seg = widget.segments[idx];
                        final frac = safeCap > 0
                            ? (seg.value / safeCap).clamp(0.04, 1.0)
                            : 0.0;
                        final segW = math.max(6.0, avail * frac);
                        final selected = _openIdx == idx;
                        return Semantics(
                          button: true,
                          label: '${seg.label}: ${_fmt(seg.value)}',
                          child: GestureDetector(
                            onTap: () => setState(
                              () => _openIdx = selected ? null : idx,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 280),
                              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                              width: segW,
                              height: 12,
                              decoration: BoxDecoration(
                                color: selected
                                    ? seg.color
                                    : (_openIdx == null
                                        ? seg.color
                                        : seg.color.withValues(alpha: 0.48)),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final idx in nonZero)
              GestureDetector(
                onTap: () => setState(
                  () => _openIdx = _openIdx == idx ? null : idx,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _openIdx == idx ? Colors.white : T.inputFill,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: _openIdx == idx ? T.pillShadow : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: widget.segments[idx].color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.segments[idx].label,
                        style: T.text(11, w: T.w700, color: T.ink),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        ShipbitsSmoothAccordion(
          expanded: _openIdx != null && _openIdx! < widget.segments.length,
          child: _openIdx != null && _openIdx! < widget.segments.length
              ? Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: T.op(Colors.white, 0.78),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: T.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: widget.segments[_openIdx!].color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.segments[_openIdx!].label,
                              style: T.text(12.5, w: T.w700),
                            ),
                            if (widget.segments[_openIdx!].detail != null)
                              Text(
                                widget.segments[_openIdx!].detail!,
                                style: T.text(11, color: T.inkSubtle),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        _fmt(widget.segments[_openIdx!].value),
                        style: T.text(13, w: T.w800),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// 5. Shipbits WordRoll: Vertical clipped word-swap transition with capped stagger.
class ShipbitsWordRoll extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Duration duration;

  const ShipbitsWordRoll({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(milliseconds: 280),
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: reduce ? Duration.zero : duration,
        switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.centerLeft,
          children: [
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        ),
        transitionBuilder: (child, anim) {
          final isIncoming = child.key == ValueKey(text);
          final offsetY = isIncoming
              ? Tween<Offset>(
                  begin: const Offset(0, 0.65),
                  end: Offset.zero,
                ).animate(anim)
              : Tween<Offset>(
                  begin: const Offset(0, -0.65),
                  end: Offset.zero,
                ).animate(anim);
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(position: offsetY, child: child),
          );
        },
        child: Text(
          text,
          key: ValueKey(text),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
  }
}

/// 6. Shipbits ConfettiBurst: Physics-based particle burst (skipped in reduced motion).
void showShipbitsConfetti(BuildContext context) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: _ShipbitsConfettiOverlay(
        onComplete: () {
          if (entry.mounted) entry.remove();
        },
      ),
    ),
  );
  overlay.insert(entry);
}

class _ConfettiPiece {
  final double vx;
  final double vy;
  final double size;
  final double flutter;
  final double spin;
  final double drag;
  final double fall;
  final int shape;
  final Color color;

  const _ConfettiPiece({
    required this.vx,
    required this.vy,
    required this.size,
    required this.flutter,
    required this.spin,
    required this.drag,
    required this.fall,
    required this.shape,
    required this.color,
  });
}

class _ShipbitsConfettiOverlay extends StatefulWidget {
  final VoidCallback onComplete;

  const _ShipbitsConfettiOverlay({required this.onComplete});

  @override
  State<_ShipbitsConfettiOverlay> createState() =>
      _ShipbitsConfettiOverlayState();
}

class _ShipbitsConfettiOverlayState extends State<_ShipbitsConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_ConfettiPiece> _pieces;
  double _elapsedSec = 0.0;

  static const _inks = [
    T.tealBright,
    T.skyLight,
    Color(0xFFF5D061),
    T.tealMint,
    Color(0xFF60A5FA),
    Color(0xFFFDE68A),
  ];

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    const count = 42;
    _pieces = List.generate(count, (i) {
      final angle = ((i + rng.nextDouble()) * 2.0 * math.pi) / count;
      final dist = (78.0 + 130.0 * math.sqrt(rng.nextDouble()));
      return _ConfettiPiece(
        vx: math.cos(angle) * dist,
        vy: math.sin(angle) * dist - 22.0,
        size: 4.0 + rng.nextDouble() * 4.5,
        flutter: angle * 2.0 + rng.nextDouble(),
        spin: 4.0 + rng.nextDouble() * 9.0,
        drag: 6.0 + rng.nextDouble() * 9.0,
        fall: 38.0 + rng.nextDouble() * 42.0,
        shape: rng.nextInt(3),
        color: _inks[rng.nextInt(_inks.length)],
      );
    });
    _ticker = createTicker((elapsed) {
      _elapsedSec = elapsed.inMicroseconds / 1e6;
      if (_elapsedSec >= 2.2) {
        _ticker.stop();
        widget.onComplete();
        return;
      }
      if (mounted) setState(() {});
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: MediaQuery.sizeOf(context),
      painter: _ConfettiPainter(pieces: _pieces, t: _elapsedSec),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiPiece> pieces;
  final double t;

  _ConfettiPainter({required this.pieces, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 2.2) return;
    final origin = Offset(size.width * 0.5, size.height * 0.42);
    final fadeOut = ((2.2 - t) / 0.75).clamp(0.0, 1.0);

    for (final p in pieces) {
      final travel = 1.0 - math.exp(-p.drag * t);
      final spin = p.flutter + t * p.spin;
      final x = origin.dx + p.vx * travel + math.sin(spin * 0.55) * 11.0 * travel;
      final y = origin.dy + p.vy * travel + p.fall * t * (1.0 + t * 0.35);
      final face = math.cos(spin);
      final alpha = fadeOut * (0.72 + 0.28 * face.abs());
      if (alpha <= 0.01) continue;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(spin * 0.67);
      canvas.scale(p.size, p.size * face);
      final paint = Paint()..color = p.color.withValues(alpha: alpha);
      if (p.shape == 0) {
        canvas.drawRect(const Rect.fromLTWH(-0.48, -0.48, 0.96, 0.96), paint);
      } else if (p.shape == 1) {
        canvas.drawCircle(Offset.zero, 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-0.55, -0.28, 1.1, 0.56),
            const Radius.circular(0.2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
