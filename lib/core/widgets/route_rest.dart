import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassPageTransitionsBuilder;

import 'ambient_clock.dart';

/// The app's page transition: the package's iOS slide, with the ambient motion
/// held while it moves. Both pages are on screen then, and each would otherwise
/// redraw its backdrop, and every blur over it, in the middle of the slide.
class RestingPageTransitionsBuilder extends GlassPageTransitionsBuilder {
  const RestingPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => super.buildTransitions<T>(
    route,
    context,
    animation,
    secondaryAnimation,
    RouteRest(route: route, animation: animation, child: child),
  );
}

/// Holds the [AmbientClock] while [route] slides in, slides out, or is dragged
/// back under a finger.
class RouteRest extends StatefulWidget {
  const RouteRest({
    super.key,
    required this.route,
    required this.animation,
    required this.child,
  });

  final PageRoute<dynamic> route;
  final Animation<double> animation;
  final Widget child;

  /// Whether the page around [context] is still on its way in. Its content can
  /// arrive already in place then: the slide is its entrance.
  static bool isArriving(BuildContext context) {
    final rest = context.getInheritedWidgetOfExactType<_RouteRestScope>()?.rest;
    if (rest == null) {
      return false;
    }
    // A pushed route spends its first frame offstage, reporting itself done.
    return rest.route.offstage ||
        rest.animation.status == AnimationStatus.forward;
  }

  @override
  State<RouteRest> createState() => _RouteRestState();
}

class _RouteRestState extends State<RouteRest> {
  ValueNotifier<bool>? _gesture;

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final gesture = widget.route.navigator?.userGestureInProgressNotifier;
    if (gesture != _gesture) {
      _gesture?.removeListener(_sync);
      _gesture = gesture;
      _gesture?.addListener(_sync);
    }
    _sync();
  }

  @override
  void didUpdateWidget(RouteRest oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_onStatus);
      widget.animation.addStatusListener(_onStatus);
      _sync();
    }
  }

  void _onStatus(AnimationStatus _) => _sync();

  void _sync() {
    // A finger may rest mid-swipe, or drag the page all the way back and stay.
    final dragged = (_gesture?.value ?? false) && widget.route.isCurrent;
    if (widget.animation.status.isAnimating || dragged) {
      AmbientClock.instance.hold(this);
    } else {
      AmbientClock.instance.release(this);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    _gesture?.removeListener(_sync);
    AmbientClock.instance.release(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _RouteRestScope(rest: widget, child: widget.child);
}

class _RouteRestScope extends InheritedWidget {
  const _RouteRestScope({required this.rest, required super.child});

  final RouteRest rest;

  @override
  bool updateShouldNotify(_RouteRestScope oldWidget) => false;
}
