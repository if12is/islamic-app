import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/route_rest.dart';

/// Brings a block of a page in with a short, staggered rise.
///
/// One motion per block, played once when the page first builds: the block
/// fades in and settles a few pixels upward, each [index] a beat after the one
/// before. It stands down for reduce-motion and under `flutter test`, where a
/// pending timer would stop `pumpAndSettle` from settling.
class QuranReveal extends StatefulWidget {
  const QuranReveal({super.key, required this.child, this.index = 0});

  final Widget child;

  /// Position in the page; later blocks start later (capped, so a long list
  /// does not make the last row wait).
  final int index;

  @override
  State<QuranReveal> createState() => _QuranRevealState();
}

class _QuranRevealState extends State<QuranReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    // No reveal inside a page that is still sliding in: a fading layer per
    // block on top of the slide is what makes the opening heavy.
    if (MediaQuery.disableAnimationsOf(context) ||
        isRunningFlutterTest ||
        RouteRest.isArriving(context)) {
      _controller.value = 1;
      return;
    }
    final delay = Duration(milliseconds: 45 * widget.index.clamp(0, 8));
    Future<void>.delayed(delay, () {
      if (mounted) {
        _controller.forward();
      }
    });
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
      builder:
          (context, child) => Opacity(
            opacity: _curve.value,
            child: Transform.translate(
              offset: Offset(0, (1 - _curve.value) * 14),
              child: child,
            ),
          ),
    );
  }
}
