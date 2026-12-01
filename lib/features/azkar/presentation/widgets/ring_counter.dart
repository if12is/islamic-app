import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../../core/theme/design_tokens.dart';
import 'azkar_motion.dart';

/// A counter you can feel: a ring (a smooth arc, or a string of beads) that
/// fills as [value] climbs, a ripple that leaves the ring on every count, a
/// springy pop of the centre, and a small burst of light at a milestone.
///
/// It owns no state of its own — the page owns the count — and it reacts to the
/// number *changing*, so it does not celebrate a screen that merely opens on a
/// finished count.
class RingCounter extends StatefulWidget {
  const RingCounter({
    super.key,
    required this.size,
    required this.value,
    required this.progress,
    required this.center,
    this.strokeWidth = 5,
    this.beads = 0,
    this.litBeads = 0,
    this.complete = false,
    this.milestone,
    this.popCentre = true,
  });

  final double size;

  /// The number being counted. Only its changes matter.
  final int value;

  /// 0..1, drawn as an arc (or ignored when [beads] is set).
  final double progress;

  /// Drawn inside the ring.
  final Widget center;
  final double strokeWidth;

  /// When above zero, the ring is a string of this many beads, [litBeads] of
  /// them lit, instead of a smooth arc.
  final int beads;
  final int litBeads;

  /// Paints the arc in the accent: this one is finished.
  final bool complete;

  /// Says whether going from `previous` to `current` earns the burst.
  final bool Function(int previous, int current)? milestone;

  /// Whether the centre springs on each count.
  final bool popCentre;

  @override
  State<RingCounter> createState() => _RingCounterState();
}

class _RingCounterState extends State<RingCounter>
    with TickerProviderStateMixin {
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 980),
  );
  late final AnimationController _pop = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 12,
  );

  @override
  void didUpdateWidget(RingCounter old) {
    super.didUpdateWidget(old);
    if (widget.value <= old.value || !azkarMotionOf(context)) {
      return;
    }
    _ripple.forward(from: 0);
    if (widget.popCentre) {
      _pop.value = 0.9;
      _pop.animateWith(SpringSimulation(_spring, 0.9, 1, 4));
    }
    if (widget.milestone?.call(old.value, widget.value) ?? false) {
      _burst.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ripple.dispose();
    _burst.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final arcColour = widget.complete ? tokens.goldBright : tokens.brand;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child:
                widget.beads > 0
                    ? RepaintBoundary(
                      child: CustomPaint(
                        painter: _BeadPainter(
                          beads: widget.beads,
                          lit: widget.litBeads,
                          litColour: tokens.goldBright,
                          dimColour: tokens.ink.withValues(
                            alpha: tokens.isDark ? 0.22 : 0.16,
                          ),
                          inset: widget.strokeWidth,
                        ),
                      ),
                    )
                    : TweenAnimationBuilder<double>(
                      tween: Tween(end: widget.progress.clamp(0.0, 1.0)),
                      duration: AppMotion.slow,
                      curve: Curves.easeOutCubic,
                      builder:
                          (context, value, _) => CustomPaint(
                            painter: _ArcPainter(
                              progress: value,
                              stroke: widget.strokeWidth,
                              track: tokens.brand.withValues(
                                alpha: tokens.isDark ? 0.20 : 0.14,
                              ),
                              colour: arcColour,
                            ),
                          ),
                    ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FxPainter(
                  ripple: _ripple,
                  burst: _burst,
                  colour: tokens.gold,
                  highlight: tokens.goldBright,
                  ring: widget.beads > 0 ? tokens.goldBright : arcColour,
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _pop,
            child: widget.center,
            builder:
                (context, child) =>
                    Transform.scale(scale: _pop.value, child: child),
          ),
        ],
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.progress,
    required this.stroke,
    required this.track,
    required this.colour,
  });

  final double progress;
  final double stroke;
  final Color track;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) {
      return;
    }
    final sweep = math.pi * 2 * progress;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = colour,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) =>
      old.progress != progress ||
      old.colour != colour ||
      old.track != track ||
      old.stroke != stroke;
}

class _BeadPainter extends CustomPainter {
  const _BeadPainter({
    required this.beads,
    required this.lit,
    required this.litColour,
    required this.dimColour,
    required this.inset,
  });

  final int beads;
  final int lit;
  final Color litColour;
  final Color dimColour;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2 - inset;
    // Smaller beads when there are many, so 33 still read as 33.
    final bead = beads > 20 ? 4.1 : 5.4;

    for (var i = 0; i < beads; i++) {
      final angle = -math.pi / 2 + i * math.pi * 2 / beads;
      final point = centre + Offset(math.cos(angle), math.sin(angle)) * radius;
      final isLit = i < lit;
      if (isLit) {
        canvas.drawCircle(
          point,
          bead * 2.1,
          Paint()
            ..color = litColour.withValues(alpha: 0.30)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
      canvas.drawCircle(
        point,
        isLit ? bead * 1.12 : bead * 0.82,
        Paint()..color = isLit ? litColour : dimColour,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BeadPainter old) =>
      old.beads != beads ||
      old.lit != lit ||
      old.litColour != litColour ||
      old.dimColour != dimColour;
}

/// The ripple and the burst, painted over the ring (and past its edge).
class _FxPainter extends CustomPainter {
  _FxPainter({
    required this.ripple,
    required this.burst,
    required this.colour,
    required this.highlight,
    required this.ring,
  }) : super(repaint: Listenable.merge([ripple, burst]));

  final Animation<double> ripple;
  final Animation<double> burst;
  final Color colour;
  final Color highlight;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;

    final r = ripple.value;
    if (r > 0 && r < 1) {
      final eased = Curves.easeOutCubic.transform(r);
      canvas.drawCircle(
        centre,
        radius * (0.96 + 0.30 * eased),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * (1 - eased) + 0.6
          ..color = ring.withValues(alpha: 0.45 * (1 - eased)),
      );
    }

    final b = burst.value;
    if (b > 0 && b < 1) {
      final eased = Curves.easeOutCubic.transform(b);
      const rays = 16;
      for (var i = 0; i < rays; i++) {
        final angle = -math.pi / 2 + i * math.pi * 2 / rays;
        final direction = Offset(math.cos(angle), math.sin(angle));
        final long = i.isEven;
        final from = radius * (0.98 + 0.32 * eased);
        final to = from + (long ? 15 : 8) * (1 - b * 0.6);
        final alpha = (1 - b * b).clamp(0.0, 1.0);
        canvas.drawLine(
          centre + direction * from,
          centre + direction * to,
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = long ? 3.2 : 2.2
            ..color = (long ? highlight : colour).withValues(alpha: alpha),
        );
        if (long) {
          canvas.drawCircle(
            centre + direction * (to + 9 * eased),
            2.6 * (1 - b) + 0.4,
            Paint()..color = highlight.withValues(alpha: alpha),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FxPainter old) =>
      old.colour != colour || old.highlight != highlight || old.ring != ring;
}
