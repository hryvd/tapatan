import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../utils/lucide_icons.dart';
import 'motion.dart';
import 'tapatan_brand.dart';
import 'tokens.dart';

/// 3D studio camera angle & zoom for card-building stages.
class CardCameraPose {
  final double rotateX;
  final double rotateY;
  final double rotateZ;
  final double scale;
  final double dx;
  final double dy;

  static const zero = CardCameraPose(rotateX: 0, rotateY: 0);

  const CardCameraPose({
    required this.rotateX,
    required this.rotateY,
    this.rotateZ = 0,
    this.scale = 1,
    this.dx = 0,
    this.dy = 0,
  });

  static CardCameraPose lerp(CardCameraPose a, CardCameraPose b, double t) =>
      CardCameraPose(
        rotateX: lerpDouble(a.rotateX, b.rotateX, t) ?? b.rotateX,
        rotateY: lerpDouble(a.rotateY, b.rotateY, t) ?? b.rotateY,
        rotateZ: lerpDouble(a.rotateZ, b.rotateZ, t) ?? b.rotateZ,
        scale: lerpDouble(a.scale, b.scale, t) ?? b.scale,
        dx: lerpDouble(a.dx, b.dx, t) ?? b.dx,
        dy: lerpDouble(a.dy, b.dy, t) ?? b.dy,
      );

  @override
  bool operator ==(Object other) =>
      other is CardCameraPose &&
      other.rotateX == rotateX &&
      other.rotateY == rotateY &&
      other.rotateZ == rotateZ &&
      other.scale == scale &&
      other.dx == dx &&
      other.dy == dy;

  @override
  int get hashCode => Object.hash(rotateX, rotateY, rotateZ, scale, dx, dy);
}

/// Centralized 3D Obsidian JCOP4 Hardware Card — matches `TapatCard3D.tsx`.
class TapatCard3D extends StatefulWidget {
  final String handle;
  final int forgedPads;
  final int litPads;
  final bool chipError;
  final bool nfcActive;
  final bool armed;
  final bool? hardwareInteraction;
  final double? scanBeamProgress;
  final double? scanPulseProgress;
  final bool scanSuccess;
  final String? badge;
  final String? cardNumber;
  final String? holder;
  final bool interactive;
  final bool gyro;
  final bool floating;
  final CardCameraPose? cameraPose;
  final bool compact;
  final bool frozen;
  final Offset? externalTilt;
  final String? heroTag;
  final VoidCallback? onTap;

  const TapatCard3D({
    super.key,
    this.handle = '@maria',
    this.forgedPads = 6,
    this.litPads = 0,
    this.chipError = false,
    this.nfcActive = false,
    this.armed = false,
    this.hardwareInteraction,
    this.scanBeamProgress,
    this.scanPulseProgress,
    this.scanSuccess = false,
    this.badge,
    this.cardNumber,
    this.holder,
    this.interactive = true,
    this.gyro = false,
    this.floating = false,
    this.cameraPose,
    this.compact = false,
    this.frozen = false,
    this.externalTilt,
    this.heroTag,
    this.onTap,
  });

  @override
  State<TapatCard3D> createState() => _TapatCard3DState();
}

class _TapatCard3DState extends State<TapatCard3D> with TickerProviderStateMixin {
  Offset _pointer = Offset.zero;
  Offset _releasePointer = Offset.zero;
  bool _pointerActive = false;
  Offset _gyroTilt = Offset.zero;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  DateTime _lastGyro = DateTime.fromMillisecondsSinceEpoch(0);

  late final AnimationController _floatCtrl;
  late final AnimationController _shakeCtrl;
  late final AnimationController _poseCtrl;
  late final AnimationController _armedCtrl;
  late final AnimationController _pointerReturnCtrl;

  late CardCameraPose _fromPose;
  late CardCameraPose _toPose;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _poseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );
    _armedCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.armed ? 1.0 : 0.0,
    );
    _pointerReturnCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1.0,
    );
    _fromPose = widget.cameraPose ?? CardCameraPose.zero;
    _toPose = widget.cameraPose ?? CardCameraPose.zero;
    if (widget.floating) {
      _floatCtrl.repeat(reverse: true);
    }
    if (widget.gyro) {
      _startGyro();
    }
  }

  static const _curveSmooth = Cubic(0.22, 1.0, 0.36, 1.0);

  CardCameraPose _currentPose() {
    final t = _curveSmooth.transform(_poseCtrl.value);
    return CardCameraPose.lerp(_fromPose, _toPose, t);
  }

  void _startGyro() {
    runZonedGuarded(() {
      _accelSub = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 80),
      ).listen((e) {
        if (!mounted || !widget.gyro || _pointerActive) return;
        final now = DateTime.now();
        if (now.difference(_lastGyro).inMilliseconds < 65) return;
        _lastGyro = now;
        final gx = (e.x / 9.8).clamp(-1.0, 1.0);
        final gy = ((e.y - 4.5) / 9.8).clamp(-1.0, 1.0);
        final raw = Offset(gx * 0.75, gy * 0.75);
        final next = Offset.lerp(_gyroTilt, raw, 0.28)!;
        if ((next - _gyroTilt).distance > 0.015) {
          setState(() => _gyroTilt = next);
        }
      }, onError: (_) {}, cancelOnError: true);
    }, (_, _) {});
  }

  @override
  void didUpdateWidget(TapatCard3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.floating && !_floatCtrl.isAnimating) {
      _floatCtrl.repeat(reverse: true);
    } else if (!widget.floating && _floatCtrl.isAnimating) {
      _floatCtrl.stop();
    }
    if (widget.chipError && !oldWidget.chipError) {
      _shakeCtrl.forward(from: 0);
    }
    final nextPose = widget.cameraPose ?? CardCameraPose.zero;
    if (nextPose != _toPose) {
      _fromPose = _currentPose();
      _toPose = nextPose;
      _poseCtrl.forward(from: 0);
    }
    if (widget.armed != oldWidget.armed) {
      if (widget.armed) {
        _armedCtrl.forward();
      } else {
        _armedCtrl.reverse();
      }
    }
    if (widget.gyro != oldWidget.gyro) {
      if (widget.gyro) {
        _startGyro();
      } else {
        final sub = _accelSub;
        _accelSub = null;
        if (sub != null) {
          unawaited(sub.cancel().catchError((_) {}));
        }
        _gyroTilt = Offset.zero;
      }
    }
  }

  @override
  void dispose() {
    final sub = _accelSub;
    _accelSub = null;
    if (sub != null) {
      unawaited(sub.cancel().catchError((_) {}));
    }
    _floatCtrl.dispose();
    _shakeCtrl.dispose();
    _poseCtrl.dispose();
    _armedCtrl.dispose();
    _pointerReturnCtrl.dispose();
    super.dispose();
  }

  void _onPointerMove(Offset localPos, Size boxSize) {
    if (!widget.interactive || boxSize.width <= 0 || boxSize.height <= 0) return;
    _pointerReturnCtrl.stop();
    final nx = ((localPos.dx / boxSize.width) - 0.5) * 2.0;
    final ny = ((localPos.dy / boxSize.height) - 0.5) * 2.0;
    setState(() {
      _pointer = Offset(nx.clamp(-1.0, 1.0), ny.clamp(-1.0, 1.0));
      _pointerActive = true;
    });
  }

  void _onPointerRelease() {
    if (!_pointerActive && _pointer == Offset.zero) return;
    setState(() {
      _releasePointer = _pointer;
      _pointer = Offset.zero;
      _pointerActive = false;
    });
    _pointerReturnCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.compact ? 20.0 : 26.0;
    final pad = widget.compact ? 16.0 : 20.0;
    final activeWave = widget.nfcActive || widget.armed;
    final isHardware = widget.hardwareInteraction ?? activeWave;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 288.0;
        final boxH = boxW / 1.586;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onPanDown: widget.interactive
              ? (d) => _onPointerMove(d.localPosition, Size(boxW, boxH))
              : null,
          onPanUpdate: widget.interactive
              ? (d) => _onPointerMove(d.localPosition, Size(boxW, boxH))
              : null,
          onPanEnd: widget.interactive ? (_) => _onPointerRelease() : null,
          onPanCancel: widget.interactive ? _onPointerRelease : null,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _floatCtrl,
              _shakeCtrl,
              _poseCtrl,
              _armedCtrl,
              _pointerReturnCtrl,
            ]),
            builder: (context, _) {
              final hasCustomPose = widget.cameraPose != null || _poseCtrl.isAnimating;
              final pose = _currentPose();
              final armedT = _curveSmooth.transform(_armedCtrl.value);
              final returning = _pointerReturnCtrl.isAnimating && !_pointerActive;
              final springPointer = returning
                  ? Offset.lerp(
                      _releasePointer,
                      Offset.zero,
                      Curves.easeOutBack.transform(_pointerReturnCtrl.value),
                    )!
                  : Offset.zero;

              double tiltX = 0;
              double tiltY = 0;
              double rxDeg = -4.0 * armedT;
              double ryDeg = 0.0;
              double rzDeg = 0.0;
              double sc = 1.0;
              double dx = 0.0;
              double dy = 0.0;

              if (widget.externalTilt != null) {
                tiltX = widget.externalTilt!.dx;
                tiltY = widget.externalTilt!.dy;
                rxDeg = -tiltY * 12.0;
                ryDeg = tiltX * 15.0;
              } else if (_pointerActive || returning) {
                final p = _pointerActive ? _pointer : springPointer;
                tiltX = p.dx;
                tiltY = p.dy;
                rxDeg = -tiltY * 12.0;
                ryDeg = tiltX * 15.0;
              } else if (hasCustomPose) {
                rxDeg = pose.rotateX;
                ryDeg = pose.rotateY;
                rzDeg = pose.rotateZ;
                sc = pose.scale;
                dx = pose.dx;
                dy = pose.dy;
                tiltX = -pose.rotateY / 35.0;
                tiltY = pose.rotateX / 35.0;
              } else if (widget.gyro) {
                tiltX = _gyroTilt.dx;
                tiltY = _gyroTilt.dy;
                rxDeg = -tiltY * 12.0;
                ryDeg = tiltX * 15.0;
              } else if (widget.floating) {
                final v = Curves.easeInOut.transform(_floatCtrl.value);
                ryDeg = -8.0 + 16.0 * v;
                rxDeg = 4.0 - 8.0 * v;
                tiltX = ryDeg / 18.0;
                tiltY = -rxDeg / 18.0;
              }

              final shakeX = widget.chipError || _shakeCtrl.isAnimating
                  ? math.sin(_shakeCtrl.value * math.pi * 6.0) * 7.0 * (1.0 - _shakeCtrl.value)
                  : 0.0;

              final m = Matrix4.identity()
                ..setEntry(3, 2, 0.00095)
                ..translateByDouble(dx + shakeX, dy, 0.0, 1.0)
                ..scaleByDouble(sc, sc, 1.0, 1.0)
                ..rotateX(rxDeg * math.pi / 180.0)
                ..rotateY(ryDeg * math.pi / 180.0)
                ..rotateZ(rzDeg * math.pi / 180.0);

              final sheenX = (tiltX * 0.72).clamp(-0.9, 0.9);
              final sheenY = (tiltY * 0.72).clamp(-0.9, 0.9);

              final borderCol = Color.lerp(
                T.white(.12),
                isHardware
                    ? const Color(0x66F5D061)
                    : T.op(T.tealLight, .34),
                armedT,
              )!;

              Widget cardSurface = AspectRatio(
                aspectRatio: 1.586,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    gradient: const RadialGradient(
                      center: Alignment(-0.7, -0.9),
                      radius: 1.45,
                      colors: [Color(0xFF1A273B), Color(0xFF0B111C), Color(0xFF05080E)],
                      stops: [0.0, 0.48, 1.0],
                    ),
                    border: Border.all(
                      color: borderCol,
                      width: 1.0,
                    ),
                    boxShadow: [
                      if (armedT > 0.02)
                        BoxShadow(
                          color: T.op(T.teal, 0.34 * armedT),
                          blurRadius: 42,
                          spreadRadius: -12,
                          offset: const Offset(0, 22),
                        ),
                      const BoxShadow(
                        color: Color.fromRGBO(9, 20, 36, .42),
                        blurRadius: 38,
                        spreadRadius: -14,
                        offset: Offset(0, 20),
                      ),
                      const BoxShadow(
                        color: Color.fromRGBO(9, 20, 36, .26),
                        blurRadius: 14,
                        spreadRadius: -6,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius - 0.5),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                          // Dynamic specular holographic sweep
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(sheenX, sheenY),
                                radius: 1.05,
                                colors: [
                                  activeWave
                                      ? (isHardware
                                          ? const Color(0x2EF5D061)
                                          : T.op(T.tealMint, .22))
                                      : const Color.fromRGBO(186, 230, 253, .14),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          // Diagonal brushed anodized sheen
                          const Opacity(
                            opacity: 0.35,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment(-0.9, -0.7),
                                  end: Alignment(0.9, 0.7),
                                  colors: [
                                    Colors.transparent,
                                    Color.fromRGBO(255, 255, 255, .06),
                                    Color.fromRGBO(56, 189, 248, .06),
                                    Colors.transparent,
                                  ],
                                  stops: [0.2, 0.46, 0.52, 0.72],
                                ),
                              ),
                            ),
                          ),
                          // Geometric NFC antenna watermark circles
                          Positioned(
                            right: widget.compact ? -20 : -32,
                            bottom: widget.compact ? -28 : -40,
                            child: Container(
                              width: widget.compact ? 112 : 176,
                              height: widget.compact ? 112 : 176,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color.fromRGBO(125, 211, 252, .06)),
                              ),
                            ),
                          ),
                          Positioned(
                            right: widget.compact ? -4 : -8,
                            bottom: widget.compact ? -12 : -16,
                            child: Container(
                              width: widget.compact ? 80 : 128,
                              height: widget.compact ? 80 : 128,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color.fromRGBO(94, 234, 212, .07)),
                              ),
                            ),
                          ),
                          // Curved glass top-bevel highlight
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color.fromRGBO(255, 255, 255, .10),
                                  Color.fromRGBO(255, 255, 255, .025),
                                  Colors.transparent,
                                ],
                                stops: [0.0, 0.12, 0.28],
                              ),
                            ),
                          ),
                          // Top 1px specular rim
                          Positioned(
                            left: 32,
                            right: 32,
                            top: 0,
                            height: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    activeWave
                                        ? (isHardware
                                            ? const Color(0x99FDE68A)
                                            : T.op(T.tealLight, .65))
                                        : T.white(.35),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Card Interior Content
                          Padding(
                            padding: EdgeInsets.all(pad),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Top Row: @handle + badge + NFC logo
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.handle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: T.text(
                                              widget.compact ? 14 : 17,
                                              w: T.w700,
                                              color: Colors.white,
                                              ls: -0.34,
                                              height: 1.05,
                                            ),
                                          ),
                                          if (widget.badge != null) ...[
                                            const SizedBox(height: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(999),
                                                color: widget.armed
                                                    ? T.op(T.tealBright, .25)
                                                    : T.white(.10),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (widget.armed) ...[
                                                    Container(
                                                      width: 6,
                                                      height: 6,
                                                      decoration: const BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: T.tealMint,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                  ],
                                                  Flexible(
                                                    child: Text(
                                                      widget.badge!,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: T.mono(
                                                        8.5,
                                                        w: T.w700,
                                                        color: widget.armed ? T.tealLight : const Color(0xD9BAE6FD),
                                                        ls: 0.7,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TapatanLogo(
                                      size: TapatanLogoSize.xs,
                                      color: Colors.white,
                                      withWaves: true,
                                      wavesActive: activeWave,
                                    ),
                                  ],
                                ),

                                // Middle Row: 2x3 Interactive 6-Pad EMV Smart-Card Chip + Armed Telemetry
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    _SixPadEmvChip(
                                      compact: widget.compact,
                                      forgedPads: widget.forgedPads,
                                      litPads: widget.litPads,
                                      hardwareInteraction: isHardware,
                                      chipError: widget.chipError,
                                      scanPulseProgress: widget.scanPulseProgress,
                                    ),
                                    if (widget.armed && !widget.compact)
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            'READY TO TAP',
                                            style: T.mono(8.5, w: T.w700, color: T.tealLight, ls: 1.2),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'ISO 14443-4',
                                            style: T.mono(9.5, color: T.white(.60)),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),

                                // Bottom Row: Optional PAN/holder or spacer
                                if (widget.cardNumber != null || widget.holder != null)
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (widget.cardNumber != null)
                                              Text(
                                                widget.cardNumber!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: T.mono(
                                                  widget.compact ? 10.5 : 12,
                                                  color: T.white(.75),
                                                  ls: 1.5,
                                                ),
                                              ),
                                            if (widget.holder != null) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                widget.holder!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: T.text(9.5, w: T.w600, color: T.white(.50), ls: 0.8),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'JCOP4',
                                        style: T.mono(8, w: T.w600, color: const Color(0xA67DD3FC), ls: 1.2),
                                      ),
                                    ],
                                  )
                                else
                                  const SizedBox(height: 8),
                              ],
                            ),
                          ),

                          // In-Card Scan Beam / Completion Sheen (locked inside card 3D transform)
                          if (widget.scanBeamProgress != null || widget.scanSuccess)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _TapatScanOverlayPainter(
                                    beamProgress: widget.scanBeamProgress ?? 0.0,
                                    hardwareInteraction: isHardware,
                                    scanSuccess: widget.scanSuccess,
                                  ),
                                ),
                              ),
                            ),

                          // Frozen Sky Frost Overlay
                          if (widget.frozen)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(radius),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0x73FFFFFF),
                                        Color(0x30BAE6FD),
                                        Color(0x66FFFFFF),
                                      ],
                                    ),
                                  ),
                                  child: Center(
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: T.white(.88),
                                        boxShadow: T.pillShadow,
                                      ),
                                      child: const Icon(LucideIcons.lock, size: 20, color: T.skyDeep),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );

              if (widget.heroTag != null) {
                cardSurface = Hero(
                  tag: widget.heroTag!,
                  flightShuttleBuilder: buildCardHeroFlightShuttle,
                  child: cardSurface,
                );
              }

              return Transform(
                alignment: Alignment.center,
                transform: m,
                child: cardSurface,
              );
            },
          ),
        );
      },
    );
  }
}

class _TapatScanOverlayPainter extends CustomPainter {
  final double beamProgress;
  final bool hardwareInteraction;
  final bool scanSuccess;

  _TapatScanOverlayPainter({
    required this.beamProgress,
    required this.hardwareInteraction,
    required this.scanSuccess,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (scanSuccess) {
      final accent = hardwareInteraction ? const Color(0xFFF5D061) : T.tealMint;
      final sheen = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.22),
            Colors.transparent,
            T.tealMint.withValues(alpha: 0.14),
          ],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, sheen);
      return;
    }

    final sweep = -0.35 + beamProgress * 1.7;
    final beamAccent = hardwareInteraction ? const Color(0xFFFDE68A) : T.skyLight;
    final beamCore = hardwareInteraction ? const Color(0xFFF5D061) : T.tealMint;
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(sweep - 0.35, -0.8),
        end: Alignment(sweep + 0.35, 0.8),
        colors: [
          Colors.transparent,
          beamAccent.withValues(alpha: 0.08),
          beamCore.withValues(alpha: 0.24),
          Colors.white.withValues(alpha: 0.18),
          beamAccent.withValues(alpha: 0.08),
          Colors.transparent,
        ],
        stops: const [0.0, 0.28, 0.46, 0.50, 0.62, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, beamPaint);
  }

  @override
  bool shouldRepaint(_TapatScanOverlayPainter old) =>
      old.beamProgress != beamProgress ||
      old.hardwareInteraction != hardwareInteraction ||
      old.scanSuccess != scanSuccess;
}

class _SixPadEmvChip extends StatelessWidget {
  final bool compact;
  final int forgedPads;
  final int litPads;
  final bool hardwareInteraction;
  final bool chipError;
  final double? scanPulseProgress;

  const _SixPadEmvChip({
    required this.compact,
    required this.forgedPads,
    required this.litPads,
    required this.hardwareInteraction,
    required this.chipError,
    this.scanPulseProgress,
  });

  @override
  Widget build(BuildContext context) {
    final w = compact ? 50.0 : 62.0;
    final h = compact ? 36.0 : 44.0;
    final outerR = compact ? 7.0 : 8.0;
    final cellW = (w - 8.0) / 3.0;
    final cellH = (h - 8.0) / 2.0;
    final pulse = scanPulseProgress != null
        ? 0.5 + 0.5 * math.sin(scanPulseProgress! * math.pi * 2.0)
        : 0.0;

    BorderRadius radiusFor(int idx) {
      final cr = Radius.circular(compact ? 5.0 : 6.0);
      return BorderRadius.only(
        topLeft: idx == 0 ? cr : Radius.zero,
        topRight: idx == 2 ? cr : Radius.zero,
        bottomLeft: idx == 3 ? cr : Radius.zero,
        bottomRight: idx == 5 ? cr : Radius.zero,
      );
    }

    // Strict palette separation:
    // - Error: rose-coral
    // - Hardware / NFC interaction: pure GOLD (never blue)
    // - Online / non-hardware interaction: pure OCEAN BLUE (never gold)
    final Color trayBg;
    final Color trayBorder;
    final Color trayGlow;
    if (chipError) {
      trayBg = const Color(0xFF281016);
      trayBorder = const Color(0x99FB7185);
      trayGlow = const Color(0x55FB7185);
    } else if (hardwareInteraction) {
      trayBg = const Color(0xFF1A150B);
      trayBorder = litPads > 0
          ? Color.lerp(
              const Color(0x99F5D061),
              const Color(0xF0FEF3C7),
              0.3 + 0.7 * pulse,
            )!
          : const Color(0x52F5D77A);
      trayGlow = litPads > 0
          ? Color.fromRGBO(245, 196, 66, 0.28 + 0.24 * pulse)
          : T.blk(.35);
    } else {
      trayBg = const Color(0xFF0A1626);
      trayBorder = litPads > 0
          ? const Color(0x9938BDF8)
          : const Color(0x4038BDF8);
      trayGlow = litPads > 0
          ? const Color(0x4D0EA5E9)
          : T.blk(.35);
    }

    final litGradient = chipError
        ? const [Color(0xFFFDA4AF), Color(0xFFFB7185)]
        : hardwareInteraction
            ? const [Color(0xFFFEF3C7), Color(0xFFF5D061), Color(0xFFD4A63A)]
            : const [Color(0xFFBAE6FD), Color(0xFF38BDF8), Color(0xFF0284C7)];

    final unlitGradient = chipError
        ? const [Color(0xFF2D141A), Color(0xFF1D0B10)]
        : hardwareInteraction
            ? const [Color(0xFF241D0F), Color(0xFF151007)]
            : const [Color(0xFF0F2138), Color(0xFF081322)];

    return Semantics(
      label:
          'PIN progress: $litPads of 6 digits · Hardware chip: $forgedPads ${hardwareInteraction ? "gold" : "blue"} pads forged, $litPads active',
      child: Container(
        width: w,
        height: h,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: trayBg,
          borderRadius: BorderRadius.circular(outerR),
          border: Border.all(
            color: trayBorder,
            width: 0.85,
          ),
          boxShadow: [
            BoxShadow(
              color: trayGlow,
              blurRadius: litPads > 0 || chipError ? (12 + 6 * pulse) : 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var row = 0; row < 2; row++)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var col = 0; col < 3; col++)
                    Builder(builder: (_) {
                      final idx = row * 3 + col;
                      final isForged = idx < forgedPads;
                      final isLit = isForged && idx < litPads;
                      final br = radiusFor(idx);
                      return ClipRRect(
                        borderRadius: br,
                        child: SizedBox(
                          width: cellW,
                          height: cellH,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: (chipError || isLit)
                                    ? litGradient
                                    : unlitGradient,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
