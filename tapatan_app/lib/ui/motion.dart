import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Shared Hero tag uniting the JCOP4 3D card across Auth, Unlock, and Home Pocket.
const String kHeroCardTag = 'tapat-hero-card';

/// 3D bank/arc shuttle used by Flutter Hero flights for [TapatCard3D].
Widget buildCardHeroFlightShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final toHero = toHeroContext.widget as Hero;
  final fromBox = fromHeroContext.findRenderObject() as RenderBox?;
  final toBox = toHeroContext.findRenderObject() as RenderBox?;
  final targetSize =
      (toBox != null && toBox.hasSize && !toBox.size.isEmpty)
          ? toBox.size
          : (fromBox != null && fromBox.hasSize && !fromBox.size.isEmpty)
              ? fromBox.size
              : const Size(320, 202);
  final dir = flightDirection == HeroFlightDirection.push ? 1.0 : -1.0;

  return Material(
    type: MaterialType.transparency,
    child: AnimatedBuilder(
      animation: animation,
      builder: (_, child) {
        final t = Curves.easeInOutCubic.transform(animation.value);
        final arc = math.sin(t * math.pi);
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..scaleByDouble(1.0 + arc * 0.055, 1.0 + arc * 0.055, 1.0, 1.0)
          ..rotateX(-arc * 0.14)
          ..rotateY(arc * 0.22 * dir);

        return Transform(
          alignment: Alignment.center,
          transform: m,
          child: child,
        );
      },
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: targetSize.width,
          height: targetSize.height,
          child: toHero.child,
        ),
      ),
    ),
  );
}

/// Primary route transition used when unlocking into or locking out of the wallet,
/// giving the 3D Hero card time to glide cleanly into its destination pocket.
class CardFlightPageRoute<R> extends PageRouteBuilder<R> {
  CardFlightPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 480),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (_, animation, secondaryAnimation, child) {
            const expCurve = Cubic(0.16, 1.0, 0.3, 1.0);
            final enter = CurvedAnimation(
              parent: animation,
              curve: expCurve,
              reverseCurve: Curves.easeInCubic,
            );
            final exitFade = Tween<double>(begin: 1.0, end: 0.94).animate(
              CurvedAnimation(
                parent: secondaryAnimation,
                curve: expCurve,
              ),
            );
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
              ),
              child: ScaleTransition(
                scale: exitFade,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.03),
                    end: Offset.zero,
                  ).animate(enter),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.975, end: 1.0).animate(enter),
                    child: RepaintBoundary(child: child),
                  ),
                ),
              ),
            );
          },
        );
}

/// Crisp horizontal slide-and-fade route for secondary utility screens.
class SlideRevealPageRoute<R> extends PageRouteBuilder<R> {
  SlideRevealPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 320),
          reverseTransitionDuration: const Duration(milliseconds: 240),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (_, animation, _, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: const Cubic(0.16, 1.0, 0.3, 1.0),
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
              ),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.075, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.98, end: 1.0).animate(curved),
                  child: RepaintBoundary(child: child),
                ),
              ),
            );
          },
        );
}

/// Directional horizontal slide + fade switcher that disables [Hero] tags on
/// exiting children so shared card Heroes never collide mid-transition.
class DirectionalSwitcher extends StatelessWidget {
  final Widget child;
  final int direction;
  final Duration duration;
  final double slideOffset;
  final AlignmentGeometry alignment;
  final bool disableHeroOnExit;

  const DirectionalSwitcher({
    super.key,
    required this.child,
    this.direction = 1,
    this.duration = const Duration(milliseconds: 260),
    this.slideOffset = 0.06,
    this.alignment = Alignment.topCenter,
    this.disableHeroOnExit = true,
  });

  @override
  Widget build(BuildContext context) {
    final targetKey = child.key;
    final dir = direction >= 0 ? 1.0 : -1.0;

    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: Duration(
        milliseconds: math.max(160, (duration.inMilliseconds * 0.80).round()),
      ),
      switchInCurve: const Cubic(0.16, 1.0, 0.3, 1.0),
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: alignment,
          children: [
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        );
      },
      transitionBuilder: (node, animation) {
        final isIncoming = targetKey != null
            ? node.key == targetKey
            : identical(node, child);
        final sign = isIncoming ? dir : -dir;
        final slide = Tween<Offset>(
          begin: Offset(slideOffset * sign, 0),
          end: Offset.zero,
        ).animate(animation);
        final scale = Tween<double>(
          begin: isIncoming ? 0.985 : 0.99,
          end: 1.0,
        ).animate(animation);

        final transformed = FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: slide,
            child: ScaleTransition(
              scale: scale,
              child: RepaintBoundary(child: node),
            ),
          ),
        );

        if (!isIncoming && disableHeroOnExit) {
          return HeroMode(enabled: false, child: transformed);
        }
        return transformed;
      },
      child: child,
    );
  }
}

/// Lightweight rounded layout placeholders shown immediately when switching
/// tabs so the previous heavy screen unmounts right away and the incoming
/// page fades in smoothly over matching skeleton geometry.
class TabPageSkeleton extends StatefulWidget {
  final int tabIndex;

  const TabPageSkeleton({super.key, required this.tabIndex});

  @override
  State<TabPageSkeleton> createState() => _TabPageSkeletonState();
}

class _TabPageSkeletonState extends State<TabPageSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Widget _box({
    double? width,
    required double height,
    double radius = 20,
  }) {
    final fill = T.isDark
        ? const Color(0xFF172739)
        : const Color(0xFFD6E7F3);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  List<Widget> _sectionsForTab() {
    switch (widget.tabIndex) {
      case 0: // Home
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _box(width: 112, height: 22, radius: 11),
                  const SizedBox(height: 6),
                  _box(width: 138, height: 13, radius: 7),
                ],
              ),
              Row(
                children: [
                  _box(width: 32, height: 32, radius: 16),
                  const SizedBox(width: 8),
                  _box(width: 36, height: 36, radius: 18),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _box(width: 146, height: 28, radius: 99),
              _box(width: 72, height: 18, radius: 9),
            ],
          ),
          const SizedBox(height: 12),
          _box(height: 248, radius: 28),
          const SizedBox(height: 12),
          Center(child: _box(width: 170, height: 18, radius: 9)),
          const SizedBox(height: 16),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _box(height: 82, radius: 22)),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _box(height: 112, radius: 24)),
              const SizedBox(width: 12),
              Expanded(child: _box(height: 112, radius: 24)),
            ],
          ),
          const SizedBox(height: 16),
          _box(height: 140, radius: 24),
        ];
      case 1: // Cards
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _box(width: 96, height: 14, radius: 7),
                  const SizedBox(height: 6),
                  _box(width: 156, height: 24, radius: 12),
                ],
              ),
              Row(
                children: [
                  _box(width: 82, height: 36, radius: 99),
                  const SizedBox(width: 6),
                  _box(width: 36, height: 36, radius: 18),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _box(height: 256, radius: 26),
          const SizedBox(height: 14),
          _box(height: 68, radius: 26),
          const SizedBox(height: 16),
          _box(height: 96, radius: 26),
          const SizedBox(height: 14),
          _box(height: 64, radius: 26),
        ];
      case 2: // Sar-E
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _box(width: 170, height: 22, radius: 11),
                  const SizedBox(height: 6),
                  _box(width: 96, height: 13, radius: 7),
                ],
              ),
              _box(width: 44, height: 44, radius: 22),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _box(height: 44, radius: 99)),
              const SizedBox(width: 8),
              _box(width: 112, height: 44, radius: 99),
            ],
          ),
          const SizedBox(height: 12),
          _box(height: 40, radius: 99),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _box(height: 176, radius: 24)),
              const SizedBox(width: 12),
              Expanded(child: _box(height: 176, radius: 24)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _box(height: 176, radius: 24)),
              const SizedBox(width: 12),
              Expanded(child: _box(height: 176, radius: 24)),
            ],
          ),
        ];
      case 3: // Analytics
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _box(width: 116, height: 26, radius: 12),
                  const SizedBox(height: 6),
                  _box(width: 164, height: 13, radius: 7),
                ],
              ),
              _box(width: 40, height: 40, radius: 20),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _box(height: 34, radius: 99)),
              const SizedBox(width: 8),
              Expanded(child: _box(height: 34, radius: 99)),
              const SizedBox(width: 8),
              Expanded(child: _box(height: 34, radius: 99)),
            ],
          ),
          const SizedBox(height: 10),
          _box(height: 40, radius: 99),
          const SizedBox(height: 16),
          _box(height: 210, radius: 26),
          const SizedBox(height: 14),
          _box(height: 150, radius: 24),
        ];
      default: // Profile
        return [
          _box(width: 108, height: 26, radius: 12),
          const SizedBox(height: 14),
          _box(height: 98, radius: 26),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _box(height: 68, radius: 22)),
              const SizedBox(width: 10),
              Expanded(child: _box(height: 68, radius: 22)),
            ],
          ),
          const SizedBox(height: 14),
          _box(height: 46, radius: 99),
          const SizedBox(height: 14),
          _box(height: 136, radius: 26),
          const SizedBox(height: 16),
          _box(height: 48, radius: 99),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _pulseCtrl,
        builder: (_, child) => Opacity(
          opacity: 0.56 + 0.34 * Curves.easeInOut.transform(_pulseCtrl.value),
          child: child,
        ),
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 112),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _sectionsForTab(),
          ),
        ),
      ),
    );
  }
}

/// Immediately swaps heavy outgoing tabs out for a lightweight [TabPageSkeleton],
/// then renders the incoming tab behind an opaque aurora-skeleton veil so its
/// first layout & blurred layers warm up cleanly before unveiling.
class ProgressiveTabStage extends StatefulWidget {
  final int tabIndex;
  final Widget Function(int tabIndex) builder;
  final Duration skeletonDelay;
  final Duration fadeDuration;

  const ProgressiveTabStage({
    super.key,
    required this.tabIndex,
    required this.builder,
    this.skeletonDelay = const Duration(milliseconds: 55),
    this.fadeDuration = const Duration(milliseconds: 220),
  });

  @override
  State<ProgressiveTabStage> createState() => _ProgressiveTabStageState();
}

class _ProgressiveTabStageState extends State<ProgressiveTabStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _veilCtrl;
  late final Animation<double> _veilOpacity;
  late int _activeTab;
  bool _showContent = true;
  int _switchGen = 0;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.tabIndex;
    _veilCtrl = AnimationController(
      vsync: this,
      duration: widget.fadeDuration,
      value: 0.0,
    );
    _veilOpacity = CurvedAnimation(
      parent: _veilCtrl,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(ProgressiveTabStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabIndex == widget.tabIndex) return;
    _delayTimer?.cancel();
    _activeTab = widget.tabIndex;
    final gen = ++_switchGen;

    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      setState(() {
        _showContent = true;
        _veilCtrl.value = 0.0;
      });
      return;
    }

    setState(() {
      _showContent = false;
      _veilCtrl.value = 1.0;
    });
    _delayTimer = Timer(widget.skeletonDelay, () {
      if (!mounted || gen != _switchGen) return;
      setState(() => _showContent = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || gen != _switchGen) return;
        _veilCtrl.reverse(from: 1.0);
      });
    });
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _veilCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showContent) {
      return TabPageSkeleton(
        key: ValueKey('tab-skeleton-$_activeTab'),
        tabIndex: _activeTab,
      );
    }

    final pageChild = RepaintBoundary(
      child: KeyedSubtree(
        key: ValueKey('tab-content-$_activeTab'),
        child: widget.builder(_activeTab),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        pageChild,
        AnimatedBuilder(
          animation: _veilCtrl,
          builder: (_, _) {
            if (_veilCtrl.value <= 0.001) return const SizedBox.shrink();
            return IgnorePointer(
              child: FadeTransition(
                opacity: _veilOpacity,
                child: _AuroraVeilBackdrop(
                  child: TabPageSkeleton(tabIndex: _activeTab),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _AuroraVeilBackdrop extends StatelessWidget {
  final Widget child;

  const _AuroraVeilBackdrop({required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = T.isDark;
    return ColoredBox(
      color: T.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.85, -0.88),
                radius: 0.95,
                colors: [
                  dark ? const Color(0x2838BDF8) : const Color(0x3338BDF8),
                  const Color(0x0038BDF8),
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.88, 0.72),
                radius: 0.90,
                colors: [
                  dark ? const Color(0x2214B8A6) : const Color(0x2814B8A6),
                  const Color(0x0014B8A6),
                ],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Shows a lightweight placeholder box briefly on mount, then progressively
/// fades and slides a lower section into view without timers.
class StaggerReveal extends StatefulWidget {
  final int index;
  final Widget child;
  final double placeholderHeight;
  final double placeholderRadius;
  final int stepMs;
  final int fadeMs;
  final double slideY;

  const StaggerReveal({
    super.key,
    required this.index,
    required this.child,
    this.placeholderHeight = 84,
    this.placeholderRadius = 22,
    this.stepMs = 36,
    this.fadeMs = 135,
    this.slideY = 8.0,
  });

  @override
  State<StaggerReveal> createState() => _StaggerRevealState();
}

class _StaggerRevealState extends State<StaggerReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final int _totalMs;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _totalMs = math.max(1, widget.index * widget.stepMs + widget.fadeMs);
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _totalMs),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce || widget.index <= 0) {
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
    final startFrac = (widget.index * widget.stepMs / _totalMs).clamp(0.0, 0.9);
    final fill = T.isDark
        ? const Color(0xFF172739)
        : const Color(0xFFD6E7F3);

    return AnimatedBuilder(
      animation: _ctrl,
      child: RepaintBoundary(child: widget.child),
      builder: (_, builtChild) {
        final v = _ctrl.value;
        if (v < startFrac) {
          return Container(
            height: widget.placeholderHeight,
            decoration: BoxDecoration(
              color: fill.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(widget.placeholderRadius),
            ),
          );
        }
        final rawT = ((v - startFrac) / (1.0 - startFrac)).clamp(0.0, 1.0);
        if (rawT >= 0.999) {
          return builtChild!;
        }
        final t = const Cubic(0.16, 1.0, 0.3, 1.0).transform(rawT);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, widget.slideY * (1.0 - t)),
            child: builtChild,
          ),
        );
      },
    );
  }
}
