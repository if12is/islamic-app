import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';

/// A pill-shaped bar that grows to [value] the first time it is built and
/// whenever the value changes.
class AnimatedBar extends StatelessWidget {
  const AnimatedBar({
    super.key,
    required this.value,
    required this.color,
    required this.track,
    this.height = 6,
    this.duration = const Duration(milliseconds: 700),
  });

  final double value;
  final Color color;
  final Color track;
  final double height;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final target = value.clamp(0.0, 1.0);
    final reduce = MediaQuery.disableAnimationsOf(context);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? target : 0, end: target),
      duration: reduce ? Duration.zero : duration,
      curve: AppMotion.enter,
      builder:
          (context, shown, _) => ClipRRect(
            borderRadius: AppRadii.pillAll,
            child: SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: track)),
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: shown,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: AppRadii.pillAll,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

/// A ring that fills clockwise in the reading direction, with [child] in the
/// middle.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.child,
    this.size = 60,
    this.stroke = 6,
  });

  final double value;
  final Widget child;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final target = value.clamp(0.0, 1.0);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? target : 0, end: target),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 900),
      curve: AppMotion.enter,
      builder:
          (context, shown, child) => SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _RingPainter(
                value: shown,
                stroke: stroke,
                rtl: rtl,
                track: tokens.ink.withValues(
                  alpha: tokens.isDark ? 0.14 : 0.08,
                ),
                from: tokens.brand,
                to: tokens.goldBright,
              ),
              child: Center(child: child),
            ),
          ),
      child: child,
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.stroke,
    required this.rtl,
    required this.track,
    required this.from,
    required this.to,
  });

  final double value;
  final double stroke;
  final bool rtl;
  final Color track;
  final Color from;
  final Color to;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    // Mirrored in Arabic, so the ring fills the way the language reads.
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.drawArc(
      arc,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value <= 0.004) {
      return;
    }
    final sweep = math.pi * 2 * value;
    canvas.drawArc(
      arc,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 2,
          colors: [from, from, to],
          stops: const [0, 0.6, 1],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value ||
      old.rtl != rtl ||
      old.track != track ||
      old.from != from;
}
