import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';

/// A thin circular gauge that eases to its value, with room for a centre.
///
/// Used wherever the memorisation screens keep score: how much of today's
/// review is done, how firmly a passage is held, how much of a recitation was
/// heard. Flat (a painter, no glass), so any number can sit in a list.
class HifzProgressRing extends StatelessWidget {
  const HifzProgressRing({
    super.key,
    required this.value,
    this.size = 56,
    this.strokeWidth = 5,
    this.color,
    this.trackColor,
    this.child,
    this.duration = AppMotion.slow,
  });

  /// 0..1.
  final double value;
  final double size;
  final double strokeWidth;

  /// Defaults to the brand.
  final Color? color;
  final Color? trackColor;
  final Widget? child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final target = value.clamp(0.0, 1.0);

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: target),
        duration: reduce ? Duration.zero : duration,
        curve: AppMotion.enter,
        builder:
            (context, animated, child) => CustomPaint(
              painter: _RingPainter(
                value: animated,
                color: color ?? tokens.brand,
                track: trackColor ?? tokens.ink.withValues(alpha: 0.09),
                strokeWidth: strokeWidth,
              ),
              child: Center(child: child),
            ),
        child: child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.color,
    required this.track,
    required this.strokeWidth,
  });

  final double value;
  final Color color;
  final Color track;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arc = rect.deflate(strokeWidth / 2);
    final base =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = track;
    canvas.drawArc(arc, 0, math.pi * 2, false, base);
    if (value <= 0) {
      return;
    }
    final fill =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = color;
    canvas.drawArc(arc, -math.pi / 2, math.pi * 2 * value, false, fill);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.strokeWidth != strokeWidth;
}
