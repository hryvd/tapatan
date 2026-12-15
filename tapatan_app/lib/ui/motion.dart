import 'dart:math' as math;

import 'package:flutter/material.dart';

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
class CardFlightPageRoute<T> extends PageRouteBuilder<T> {
  CardFlightPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 560),
          reverseTransitionDuration: const Duration(milliseconds: 440),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (_, animation, secondaryAnimation, child) {
            final enter = CurvedAnimation(
              parent: animation,
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              reverseCurve: Curves.easeInCubic,
            );
            final exitFade = Tween<double>(begin: 1.0, end: 0.92).animate(
              CurvedAnimation(
                parent: secondaryAnimation,
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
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
                    scale: Tween<double>(begin: 0.97, end: 1.0).animate(enter),
                    child: child,
                  ),
                ),
              ),
            );
          },
        );
}

/// Crisp horizontal slide-and-fade route for secondary utility screens.
class SlideRevealPageRoute<T> extends PageRouteBuilder<T> {
  SlideRevealPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 380),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (_, animation, _, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
              ),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.08, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.975, end: 1.0).animate(curved),
                  child: child,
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
      switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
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
              child: node,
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
