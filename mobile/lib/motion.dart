import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

/// The app's one motion system. Three durations, two curves, two springs,
/// and one rule: when the phone asks for less motion, things appear with a
/// quick fade or not at all.
abstract final class Motion {
  /// Presses, ticks, small state changes.
  static const fast = Duration(milliseconds: 120);

  /// Things entering and leaving, chips, sheets' contents.
  static const base = Duration(milliseconds: 220);

  /// Pages, ink being drawn, the hero card.
  static const slow = Duration(milliseconds: 360);

  /// Between one list item and the next, on first load only.
  static const stagger = Duration(milliseconds: 35);

  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;

  /// A drag let go: quick, with the smallest overshoot.
  static const settle = SpringDescription(mass: 1, stiffness: 380, damping: 30);

  /// A card coming forward in the deck.
  static const soft = SpringDescription(mass: 1, stiffness: 260, damping: 24);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// [d], or nothing when motion is reduced.
  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}

/// Fades and lifts its child in, once, when it is first built. [index] sets
/// the place in a staggered list; rows past the eighth come in together.
class Appear extends StatelessWidget {
  final Widget child;
  final int index;
  final double rise;
  final bool enabled;
  final Duration delay;
  const Appear({
    super.key,
    required this.child,
    this.index = 0,
    this.rise = 10,
    this.enabled = true,
    this.delay = Duration.zero,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled || Motion.reduced(context)) return child;
    final i = index.clamp(0, 8);
    return child
        .animate(delay: delay + Motion.stagger * i)
        .fadeIn(duration: Motion.base, curve: Motion.enter)
        .moveY(begin: rise, end: 0, duration: Motion.slow, curve: Motion.enter);
  }
}

/// Scales its child down a touch while it is pressed.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  const Pressable(
      {super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.97});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down && !Motion.reduced(context) ? widget.scale : 1,
          duration: Motion.fast,
          curve: Motion.enter,
          child: widget.child,
        ),
      );
}

/// The app's page transition: Android's own forward fade (which also gives
/// the predictive back preview), or a plain quick fade when motion is reduced.
class SflPageTransitions extends PageTransitionsBuilder {
  const SflPageTransitions();

  static const _android = PredictiveBackPageTransitionsBuilder();

  @override
  Duration get transitionDuration => _android.transitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _android.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (Motion.reduced(context)) {
      return FadeTransition(
          opacity: CurvedAnimation(
              parent: animation, curve: const Interval(0, 0.35)),
          child: child);
    }
    return _android.buildTransitions(
        route, context, animation, secondaryAnimation, child);
  }
}

/// A page that grows out of the thing that was tapped (a card on Today, a
/// row in a list) and shrinks back into it. If that thing has gone by the
/// time the page closes, the page simply fades.
class ExpandRoute<T> extends PageRoute<T> {
  final WidgetBuilder builder;

  /// The tapped thing. Measured when the page opens and again when it
  /// closes, if it is still there.
  final BuildContext source;
  final double radius;
  ExpandRoute(
      {required this.builder,
      required this.source,
      this.radius = 24,
      super.settings});

  Rect? _from;

  Rect? _measure() {
    if (!source.mounted) return null;
    final box = source.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  TickerFuture didPush() {
    _from = _measure();
    return super.didPush();
  }

  @override
  bool didPop(T? result) {
    _from = _measure();
    return super.didPop(result);
  }

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  bool get opaque => true;
  @override
  Duration get transitionDuration => Motion.slow;
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation) =>
      Semantics(
          scopesRoute: true, explicitChildNodes: true, child: builder(context));

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final from = _from;
    if (Motion.reduced(context) || from == null) {
      return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Motion.enter),
          child: child);
    }
    final t = CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOutCubicEmphasized,
        reverseCurve: Curves.easeInOutCubic.flipped);
    final fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0, 0.45, curve: Curves.easeOut),
        reverseCurve: const Interval(0, 0.5, curve: Curves.easeIn));
    final ground = Theme.of(context).scaffoldBackgroundColor;
    return LayoutBuilder(builder: (context, box) {
      final full = Offset.zero & box.biggest;
      return AnimatedBuilder(
        animation: animation,
        child: RepaintBoundary(child: child),
        builder: (context, page) {
          final v = t.value;
          final rect = Rect.lerp(from, full, v)!;
          final scale = rect.width / full.width;
          return Stack(children: [
            Positioned.fromRect(
              rect: rect,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ground,
                  borderRadius: BorderRadius.circular(radius * (1 - v)),
                  boxShadow: [
                    BoxShadow(
                        color: Color.fromRGBO(28, 25, 23, 0.16 * (1 - v)),
                        blurRadius: 32,
                        offset: const Offset(0, 12)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius * (1 - v)),
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: full.width,
                    maxWidth: full.width,
                    minHeight: full.height,
                    maxHeight: full.height,
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.topLeft,
                      child: Opacity(opacity: fade.value, child: page),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      );
    });
  }
}
