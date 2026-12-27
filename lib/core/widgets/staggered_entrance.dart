import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import '../utils/test_environment.dart';
import 'route_rest.dart';

/// Fades a block in and lifts it a few pixels into place, once, after a delay
/// proportional to its [index] — so a screen assembles top to bottom instead of
/// appearing all at once.
///
/// It plays when the widget is first built, which in a lazy list means a card
/// that was off-screen enters as it is scrolled to, not before. It does nothing
/// at all under reduce-motion and under `flutter test`, so a layout test sees
/// the finished screen on its first frame.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.step = const Duration(milliseconds: 70),
    this.lift = 16,
    this.enabled = true,
  });

  final Widget child;

  /// Position in the sequence; capped so a long list never waits long.
  final int index;

  /// Delay added per position.
  final Duration step;

  /// How far below its place the block starts, in logical pixels.
  final double lift;

  final bool enabled;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  static const int _maxSteps = 7;

  late final AnimationController _controller;
  late final Animation<double> _curve;
  bool _started = false;

  Duration get _delay => widget.step * widget.index.clamp(0, _maxSteps);

  @override
  void initState() {
    super.initState();
    final total = _delay + AppMotion.slow;
    _controller = AnimationController(vsync: this, duration: total);
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        _delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: AppMotion.enter,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    final skip =
        !widget.enabled ||
        isRunningFlutterTest ||
        MediaQuery.disableAnimationsOf(context) ||
        // The slide of an arriving page is entrance enough.
        RouteRest.isArriving(context);
    if (skip) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) {
        final t = _curve.value;
        if (t >= 1) {
          return child!;
        }
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * widget.lift),
            child: child,
          ),
        );
      },
    );
  }
}

/// A springy press: the child shrinks a little while a finger is down and
/// settles back on release. Wrap a tappable card and forward its highlight.
class PressScale extends StatelessWidget {
  const PressScale({
    super.key,
    required this.pressed,
    required this.child,
    this.scale = 0.97,
  });

  final bool pressed;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: pressed ? scale : 1,
      duration: pressed ? AppMotion.fast : AppMotion.base,
      curve: pressed ? Curves.easeOut : Curves.easeOutBack,
      child: child,
    );
  }
}
