import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tapat_card_3d.dart';
import 'tokens.dart';

/// Visual lifecycle state for [CardNfcScanStage].
enum CardScanState { idle, scanning, verifying, success, retry }

/// Automatic NFC scanning stage whose contactless waves, scanner sweep, and status
/// emanate directly from the 3D obsidian card rather than a plain circle.
class CardNfcScanStage extends StatefulWidget {
  final CardScanState state;
  final String handle;
  final String? holder;
  final String? cardNumber;
  final String? badge;
  final int litPads;
  final bool compact;
  final double maxCardWidth;
  final String? statusLabel;
  final int retrySecondsLeft;
  final VoidCallback? onTapCard;

  const CardNfcScanStage({
    super.key,
    required this.state,
    this.handle = '@tapat',
    this.holder,
    this.cardNumber,
    this.badge,
    this.litPads = 6,
    this.compact = false,
    this.maxCardWidth = 276,
    this.statusLabel,
    this.retrySecondsLeft = 0,
    this.onTapCard,
  });

  @override
  State<CardNfcScanStage> createState() => _CardNfcScanStageState();
}

class _CardNfcScanStageState extends State<CardNfcScanStage>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final AnimationController _beamCtrl;
  late final AnimationController _liftCtrl;
  late final AnimationController _shakeCtrl;

  static const _curveSmooth = Cubic(0.22, 1.0, 0.36, 1.0);

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _beamCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1750),
    );
    _liftCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.state == CardScanState.success ? 1.0 : 0.0,
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _syncLoops();
  }

  void _syncLoops() {
    final active = widget.state == CardScanState.scanning ||
        widget.state == CardScanState.verifying;
    final beamSpeedMs =
        widget.state == CardScanState.verifying ? 1150 : 1750;

    if (active) {
      if (_beamCtrl.duration?.inMilliseconds != beamSpeedMs) {
        _beamCtrl.duration = Duration(milliseconds: beamSpeedMs);
      }
      if (!_pulseCtrl.isAnimating) _pulseCtrl.repeat();
      if (!_beamCtrl.isAnimating) _beamCtrl.repeat();
    } else if (widget.state == CardScanState.retry) {
      if (!_pulseCtrl.isAnimating) _pulseCtrl.repeat();
      _beamCtrl.stop();
    } else {
      _pulseCtrl.stop();
      _beamCtrl.stop();
    }

    if (widget.state == CardScanState.success) {
      _liftCtrl.forward();
    } else {
      _liftCtrl.reverse();
    }
  }

  @override
  void didUpdateWidget(CardNfcScanStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      if (widget.state == CardScanState.retry) {
        _shakeCtrl.forward(from: 0);
      }
      _syncLoops();
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _beamCtrl.dispose();
    _liftCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRetry = widget.state == CardScanState.retry;
    final isSuccess = widget.state == CardScanState.success;
    final isVerifying = widget.state == CardScanState.verifying;
    final isScanning = widget.state == CardScanState.scanning;
    final activeField = isScanning || isVerifying;
    final radius = widget.compact ? 20.0 : 26.0;

    final effectiveBadge = widget.badge ??
        switch (widget.state) {
          CardScanState.idle => 'READY TO SCAN',
          CardScanState.scanning => 'SCANNING CARD',
          CardScanState.verifying => 'VERIFYING',
          CardScanState.success => 'VERIFIED',
          CardScanState.retry => 'TRY AGAIN',
        };

    final pose = switch (widget.state) {
      CardScanState.idle => const CardCameraPose(rotateX: 4, rotateY: -4),
      CardScanState.scanning => const CardCameraPose(rotateX: 5, rotateY: 0, scale: 1.01),
      CardScanState.verifying => const CardCameraPose(rotateX: 2, rotateY: 4, scale: 1.02),
      CardScanState.success => const CardCameraPose(rotateX: -3, rotateY: 0, scale: 1.03, dy: -6),
      CardScanState.retry => const CardCameraPose(rotateX: 2, rotateY: 0, scale: 0.99),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : widget.maxCardWidth + 40.0;
        final cardW = math.min(widget.maxCardWidth, math.max(190.0, availW - 36.0));
        final cardH = cardW / 1.586;
        final fieldH = cardH + (widget.compact ? 42.0 : 54.0);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: availW,
              height: fieldH,
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _pulseCtrl,
                  _beamCtrl,
                  _liftCtrl,
                  _shakeCtrl,
                ]),
                builder: (_, child) {
                  final shakeDx = _shakeCtrl.isAnimating
                      ? math.sin(_shakeCtrl.value * math.pi * 5.0) *
                          6.0 *
                          (1.0 - _shakeCtrl.value)
                      : 0.0;
                  final liftT = _curveSmooth.transform(_liftCtrl.value);
                  final floatDy = activeField
                      ? math.sin(_pulseCtrl.value * math.pi * 2.0) * 3.0
                      : 0.0;

                  return Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      // Perspective RF harmonic waves radiating out from the card itself
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _CardRfFieldPainter(
                              state: widget.state,
                              progress: _pulseCtrl.value,
                              liftT: liftT,
                              cardSize: Size(cardW, cardH),
                            ),
                          ),
                        ),
                      ),

                      // 3D Obsidian Card + internal diagonal scan shimmer sweep
                      Transform.translate(
                        offset: Offset(shakeDx, floatDy - 4.0 * liftT),
                        child: SizedBox(
                          width: cardW,
                          height: cardH,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              child!,
                              if (activeField || isSuccess)
                                IgnorePointer(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(radius),
                                    child: CustomPaint(
                                      painter: _CardScanBeamPainter(
                                        state: widget.state,
                                        beamProgress: _beamCtrl.value,
                                        pulseProgress: _pulseCtrl.value,
                                        compact: widget.compact,
                                      ),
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
                child: TapatCard3D(
                  handle: widget.handle,
                  holder: widget.holder,
                  cardNumber: widget.cardNumber,
                  compact: widget.compact,
                  litPads: isRetry ? 0 : widget.litPads,
                  chipError: isRetry,
                  nfcActive: activeField || isSuccess,
                  armed: isVerifying || isSuccess,
                  badge: effectiveBadge,
                  interactive: false,
                  cameraPose: pose,
                  onTap: widget.onTapCard,
                ),
              ),
            ),
            if (widget.statusLabel != null && widget.statusLabel!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: T.text(
                    12.5,
                    w: T.w600,
                    color: isRetry
                        ? const Color(0xFFE11D48)
                        : isSuccess
                            ? T.tealPressed
                            : T.inkMuted,
                    height: 1.35,
                  ),
                  child: Text(
                    widget.statusLabel!,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
            if (isRetry && widget.retrySecondsLeft > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x1AE11D48),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Scanning again in ${widget.retrySecondsLeft}s',
                  style: T.text(11.5, w: T.w700, color: const Color(0xFFBE123C)),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CardRfFieldPainter extends CustomPainter {
  final CardScanState state;
  final double progress;
  final double liftT;
  final Size cardSize;

  _CardRfFieldPainter({
    required this.state,
    required this.progress,
    required this.liftT,
    required this.cardSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final baseR = cardSize.width * 0.42;

    if (state == CardScanState.idle) {
      // Soft grounded aura beneath the resting card
      final aura = Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18)
        ..color = T.op(T.sky, 0.14);
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: cardSize.width * 0.88,
          height: cardSize.height * 0.72,
        ),
        aura,
      );
      return;
    }

    if (state == CardScanState.success) {
      final glowPaint = Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22)
        ..color = T.op(T.tealBright, 0.24 * (0.5 + 0.5 * liftT));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: cardSize.width + 16,
            height: cardSize.height + 16,
          ),
          const Radius.circular(32),
        ),
        glowPaint,
      );
      return;
    }

    final isRetry = state == CardScanState.retry;
    final isVerifying = state == CardScanState.verifying;
    final primaryCol = isRetry
        ? const Color(0xFFFB7185)
        : isVerifying
            ? T.tealBright
            : T.tealMint;
    final secondaryCol = isRetry ? const Color(0xFFF59E0B) : T.skyLight;

    // 3 perspective-squashed concentric RF wave rings emanating out from card edge
    final waveCount = isRetry ? 2 : 3;
    for (var i = 0; i < waveCount; i++) {
      final t = (progress + i / waveCount) % 1.0;
      final eased = Curves.easeOut.transform(t);
      final alpha = (1.0 - eased) * (isRetry ? 0.34 : (isVerifying ? 0.46 : 0.38));
      if (alpha <= 0.01) continue;

      final expandW = cardSize.width * (0.94 + 0.32 * eased);
      final expandH = cardSize.height * (0.94 + 0.40 * eased);
      final col = Color.lerp(primaryCol, secondaryCol, eased)!;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 + (1.0 - eased) * 1.2
        ..color = col.withValues(alpha: alpha);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: expandW, height: expandH),
          Radius.circular(24.0 + 14.0 * eased),
        ),
        paint,
      );
    }

    // Contactless antenna emitter arcs pulsing from top-right edge of the card
    final emitter = Offset(
      center.dx + cardSize.width * 0.38,
      center.dy - cardSize.height * 0.28,
    );
    for (var k = 0; k < 3; k++) {
      final p = ((progress * 1.4 - k * 0.22) % 1.0 + 1.0) % 1.0;
      final opacity = math.sin(p * math.pi).clamp(0.0, 1.0) * (isRetry ? 0.30 : 0.55);
      final arcR = (14.0 + k * 10.0) + baseR * 0.06 * p;
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(secondaryCol, primaryCol, k / 2.0)!
            .withValues(alpha: opacity);

      canvas.drawArc(
        Rect.fromCircle(center: emitter, radius: arcR),
        -1.25,
        1.15,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_CardRfFieldPainter old) =>
      old.state != state ||
      old.progress != progress ||
      old.liftT != liftT ||
      old.cardSize != cardSize;
}

class _CardScanBeamPainter extends CustomPainter {
  final CardScanState state;
  final double beamProgress;
  final double pulseProgress;
  final bool compact;

  _CardScanBeamPainter({
    required this.state,
    required this.beamProgress,
    required this.pulseProgress,
    required this.compact,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (state == CardScanState.success) {
      // Soft top-edge emerald/teal completion sheen
      final sheen = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            T.op(T.tealMint, 0.22),
            Colors.transparent,
            T.op(T.skyLight, 0.14),
          ],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, sheen);
      return;
    }

    // Sweeping luminous beam gliding diagonally across card surface
    final sweep = -0.35 + beamProgress * 1.7;
    final beamColor = state == CardScanState.verifying ? T.tealMint : T.skyLight;
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(sweep - 0.35, -0.8),
        end: Alignment(sweep + 0.35, 0.8),
        colors: [
          Colors.transparent,
          beamColor.withValues(alpha: 0.08),
          T.tealMint.withValues(alpha: state == CardScanState.verifying ? 0.34 : 0.24),
          Colors.white.withValues(alpha: 0.22),
          beamColor.withValues(alpha: 0.08),
          Colors.transparent,
        ],
        stops: const [0.0, 0.28, 0.46, 0.50, 0.62, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, beamPaint);

    // Subtle chip beacon ring centered near the EMV chip
    final pad = compact ? 16.0 : 20.0;
    final chipW = compact ? 50.0 : 62.0;
    final chipH = compact ? 36.0 : 44.0;
    final chipCenter = Offset(pad + chipW * 0.5, size.height * 0.52);
    final pulse = 0.5 + 0.5 * math.sin(pulseProgress * math.pi * 2.0);
    final chipGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = T.tealMint.withValues(alpha: 0.18 + 0.22 * pulse);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: chipCenter,
          width: chipW + 8.0 + 4.0 * pulse,
          height: chipH + 8.0 + 4.0 * pulse,
        ),
        const Radius.circular(10),
      ),
      chipGlow,
    );
  }

  @override
  bool shouldRepaint(_CardScanBeamPainter old) =>
      old.state != state ||
      old.beamProgress != beamProgress ||
      old.pulseProgress != pulseProgress ||
      old.compact != compact;
}
