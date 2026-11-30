import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../../core/utils/test_environment.dart';

/// Whether this screen may move at all.
///
/// Everything in this feature that is decoration (entrances, springs, the
/// celebration) asks here first: it stands down under the system's reduce-motion
/// setting, and under `flutter test`, where a running animation would stop
/// `pumpAndSettle` from ever settling.
bool azkarMotionOf(BuildContext context) =>
    debugAzkarMotion ??
    (!MediaQuery.disableAnimationsOf(context) && !isRunningFlutterTest);

/// Lets a test switch the decorative motion on, to drive the springs and the
/// burst frame by frame. Always `null` in the app.
@visibleForTesting
bool? debugAzkarMotion;

/// A section that rises into place, one after another.
///
/// The first [maxSteps] indices are staggered by [step] milliseconds; anything
/// further down arrives at once, so a long list scrolled back and forth never
/// replays a slow cascade.
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    required this.index,
    required this.child,
    this.step = 55,
    this.maxSteps = 8,
  });

  final int index;
  final Widget child;
  final int step;
  final int maxSteps;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  static const int _riseMs = 480;

  late final AnimationController _controller;
  late final Animation<double> _curve;
  bool _decided = false;

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, widget.maxSteps) * widget.step;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _riseMs + delay),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(delay / (_riseMs + delay), 1, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) {
      return;
    }
    _decided = true;
    if (azkarMotionOf(context) && widget.index <= widget.maxSteps) {
      _controller.forward();
    } else {
      _controller.value = 1;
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
            offset: Offset(0, (1 - t) * 22),
            child: child,
          ),
        );
      },
    );
  }
}

/// Springy press feedback: the child dips under the finger and rebounds with a
/// little overshoot when it lets go.
///
/// It listens to raw pointer events, so it never competes with the child's own
/// tap handling or with scrolling.
class SpringPress extends StatefulWidget {
  const SpringPress({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<SpringPress> createState() => _SpringPressState();
}

class _SpringPressState extends State<SpringPress>
    with SingleTickerProviderStateMixin {
  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 520,
    damping: 16,
  );

  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  void _to(double target) {
    if (!mounted || !azkarMotionOf(context)) {
      return;
    }
    _scale.animateWith(
      SpringSimulation(_spring, _scale.value, target, _scale.velocity),
    );
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (widget.enabled) {
          _to(widget.pressedScale);
        }
      },
      onPointerUp: (_) => _to(1),
      onPointerCancel: (_) => _to(1),
      child: AnimatedBuilder(
        animation: _scale,
        child: widget.child,
        builder:
            (context, child) =>
                Transform.scale(scale: _scale.value, child: child),
      ),
    );
  }
}
