import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/duration_words.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/glass_container.dart';

/// The one glass surface of the prayer tab: where the day is.
///
/// A sun (or, after sunset, a moon) rides an arc from the prayer that has just
/// gone to the one that is coming. How far along it has travelled is how much
/// of that window has passed; the countdown is set inside the bowl of the arc
/// and the two prayers it connects are named under its feet. The whole thing
/// reads in the language's direction: the sun rises on the right in Arabic.
class PrayerHero extends StatefulWidget {
  const PrayerHero({
    super.key,
    required this.progress,
    required this.headline,
    required this.headlineParts,
    required this.isNight,
    this.untilLabel,
    this.placeLabel,
    this.onPlaceTap,
    this.dateLabel,
    this.startLabel,
    this.startTime,
    this.startIcon = Icons.wb_twilight_rounded,
    this.endLabel,
    this.endTime,
    this.endIcon = Icons.bedtime_rounded,
    this.placeIcon = Icons.place_rounded,
  });

  /// 0 at the previous prayer, 1 at the next one.
  final double progress;

  /// The countdown as one line: read aloud, and drawn when there are no parts.
  final String headline;
  final List<DurationPart> headlineParts;

  /// A moon rather than a sun, and stars behind it.
  final bool isNight;

  /// "حتى العصر".
  final String? untilLabel;

  final String? placeLabel;
  final VoidCallback? onPlaceTap;
  final String? dateLabel;

  final String? startLabel;
  final String? startTime;
  final IconData startIcon;
  final String? endLabel;
  final String? endTime;
  final IconData endIcon;

  /// A pin when the place was chosen by hand, a locator when it is the device.
  final IconData placeIcon;

  @override
  State<PrayerHero> createState() => _PrayerHeroState();
}

class _PrayerHeroState extends State<PrayerHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calm =
        MediaQuery.disableAnimationsOf(context) || isRunningFlutterTest;
    if (calm && _running) {
      _breath.stop();
      _running = false;
    } else if (!calm && !_running) {
      _breath.repeat(reverse: true);
      _running = true;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final ratio = widget.progress.clamp(0.0, 1.0);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Semantics(
          container: true,
          label: [
            widget.headline,
            if (widget.untilLabel != null) widget.untilLabel,
            if (widget.placeLabel != null) widget.placeLabel,
          ].join('، '),
          child: GlassContainer(
            borderRadius: AppRadii.xl,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TopRow(
                  placeLabel: widget.placeLabel,
                  placeIcon: widget.placeIcon,
                  onPlaceTap: widget.onPlaceTap,
                  dateLabel: widget.dateLabel,
                ),
                const SizedBox(height: AppSpacing.sm),
                ExcludeSemantics(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final width = c.maxWidth;
                      final height = math.min(width * 0.62, 250.0);
                      return SizedBox(
                        width: width,
                        height: height,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: ratio),
                                duration: const Duration(milliseconds: 1100),
                                curve: Curves.easeOutCubic,
                                builder:
                                    (context, t, _) => AnimatedBuilder(
                                      animation: _breath,
                                      builder:
                                          (context, _) => CustomPaint(
                                            painter: _SkyPainter(
                                              progress: t,
                                              breath: _breath.value,
                                              rtl: rtl,
                                              night: widget.isNight,
                                              track: tokens.inkFaint.withValues(
                                                alpha: 0.45,
                                              ),
                                              from: tokens.brand.withValues(
                                                alpha: 0.55,
                                              ),
                                              via: tokens.brand,
                                              to: tokens.goldBright,
                                              body: tokens.goldBright,
                                              bodyCore: tokens.gold,
                                              moon:
                                                  tokens.isDark
                                                      ? tokens.ink
                                                      : tokens.goldBright,
                                              star: tokens.inkMuted,
                                              horizon: tokens.line,
                                            ),
                                          ),
                                    ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 6,
                              child: _CountdownBlock(
                                headline: widget.headline,
                                parts: widget.headlineParts,
                                until: widget.untilLabel,
                                maxWidth: width * 0.62,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Foot(
                        icon: widget.startIcon,
                        label: widget.startLabel,
                        time: widget.startTime,
                        active: true,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _Foot(
                        icon: widget.endIcon,
                        label: widget.endLabel,
                        time: widget.endTime,
                        active: false,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({
    this.placeLabel,
    this.placeIcon = Icons.place_rounded,
    this.onPlaceTap,
    this.dateLabel,
  });

  final String? placeLabel;
  final IconData placeIcon;
  final VoidCallback? onPlaceTap;
  final String? dateLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      children: [
        if (placeLabel != null)
          Flexible(
            flex: 5,
            child: Material(
              color: tokens.brand.withValues(alpha: 0.10),
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPlaceTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      0,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(placeIcon, size: 16, color: tokens.brand),
                        const SizedBox(width: AppSpacing.xs + 2),
                        Flexible(
                          child: Text(
                            placeLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.body(
                              context,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                              color: tokens.ink,
                            ),
                          ),
                        ),
                        if (onPlaceTap != null) ...[
                          const SizedBox(width: 2),
                          Icon(
                            Icons.expand_more_rounded,
                            size: 18,
                            color: tokens.inkMuted,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (dateLabel != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            flex: 3,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  dateLabel!,
                  maxLines: 1,
                  style: AppTextStyles.caption(
                    context,
                    fontSize: 12.5,
                    color: tokens.inkMuted,
                  ),
                ),
              ),
            ),
          ),
        ] else
          const Spacer(),
      ],
    );
  }
}

/// The countdown in the bowl of the arc: what it runs to, then the number.
class _CountdownBlock extends StatelessWidget {
  const _CountdownBlock({
    required this.headline,
    required this.parts,
    required this.until,
    required this.maxWidth,
  });

  final String headline;
  final List<DurationPart> parts;
  final String? until;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (until != null)
                Text(
                  until!,
                  maxLines: 1,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: tokens.inkMuted,
                  ),
                ),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: AppMotion.base,
                switchInCurve: AppMotion.enter,
                switchOutCurve: AppMotion.exit,
                transitionBuilder:
                    (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.25),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                child:
                    parts.isEmpty
                        ? Text(
                          headline,
                          key: ValueKey(headline),
                          maxLines: 1,
                          style: AppTextStyles.display(
                            context,
                            fontSize: 34,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: tokens.ink,
                          ),
                        )
                        : _Parts(
                          key: ValueKey(
                            parts.map((p) => '${p.value}${p.unit}').join(),
                          ),
                          parts: parts,
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Parts extends StatelessWidget {
  const _Parts({super.key, required this.parts});

  final List<DurationPart> parts;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.md),
          if (parts[i].value != null)
            Text(
              parts[i].value!,
              style: AppTextStyles.display(
                context,
                fontSize: 46,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: tokens.ink,
              ),
            ),
          if (parts[i].value != null) const SizedBox(width: 5),
          Text(
            parts[i].unit,
            style: AppTextStyles.body(
              context,
              fontSize: parts[i].value == null ? 30 : 16,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: parts[i].value == null ? tokens.ink : tokens.inkMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _Foot extends StatelessWidget {
  const _Foot({
    required this.icon,
    required this.label,
    required this.time,
    required this.active,
  });

  final IconData icon;
  final String? label;
  final String? time;

  /// The prayer we are in, rather than the one we are waiting for.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tint = active ? tokens.brand : tokens.gold;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: tokens.isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: active ? tokens.brand : tokens.goldInk),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      label ?? '—',
                      maxLines: 1,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: tokens.ink,
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      time ?? '',
                      maxLines: 1,
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 12.5,
                        height: 1.3,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The sky: a dotted track, the travelled part in colour, and the body on it.
class _SkyPainter extends CustomPainter {
  const _SkyPainter({
    required this.progress,
    required this.breath,
    required this.rtl,
    required this.night,
    required this.track,
    required this.from,
    required this.via,
    required this.to,
    required this.body,
    required this.bodyCore,
    required this.moon,
    required this.star,
    required this.horizon,
  });

  final double progress;
  final double breath;
  final bool rtl;
  final bool night;
  final Color track;
  final Color from;
  final Color via;
  final Color to;
  final Color body;
  final Color bodyCore;
  final Color moon;
  final Color star;
  final Color horizon;

  static const double _inset = 22;
  static const double _stroke = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width / 2 - _inset, size.height - 28);
    final centre = Offset(size.width / 2, size.height - 6);

    Offset at(double t) {
      // t = 0 on the side the day starts: right in RTL, left in LTR.
      final a = math.pi - (rtl ? (1 - t) : t) * math.pi;
      return centre + Offset(math.cos(a), -math.sin(a)) * radius;
    }

    final pos = at(progress);
    final glowColour = night ? moon : body;

    // Light from the body, falling across the bowl.
    canvas.drawCircle(
      pos,
      radius * 1.15,
      Paint()
        ..shader = ui.Gradient.radial(pos, radius * 1.15, [
          glowColour.withValues(alpha: night ? 0.14 : 0.24),
          glowColour.withValues(alpha: 0),
        ]),
    );

    if (night) {
      final rnd = math.Random(7);
      for (var i = 0; i < 16; i++) {
        final x = rnd.nextDouble() * size.width;
        final y = rnd.nextDouble() * (size.height - 40);
        final twinkle = 0.5 + 0.5 * math.sin(breath * math.pi + i * 1.7);
        canvas.drawCircle(
          Offset(x, y),
          0.8 + rnd.nextDouble() * 0.9,
          Paint()..color = star.withValues(alpha: 0.18 + 0.32 * twinkle),
        );
      }
    }

    // Horizon.
    final horizonY = centre.dy;
    canvas.drawLine(
      Offset(_inset - 14, horizonY),
      Offset(size.width - _inset + 14, horizonY),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, horizonY),
          Offset(size.width, horizonY),
          [
            horizon.withValues(alpha: 0),
            horizon,
            horizon,
            horizon.withValues(alpha: 0),
          ],
          [0, 0.18, 0.82, 1],
        )
        ..strokeWidth = 1.2,
    );

    // The whole way, as dots.
    const dots = 56;
    for (var i = 0; i <= dots; i++) {
      final t = i / dots;
      if (t <= progress) {
        continue;
      }
      canvas.drawCircle(at(t), 1.5, Paint()..color = track);
    }

    // The travelled part. Canvas angles run clockwise from +x with y down, so
    // the upper half goes pi (left) -> +pi sweep, or 0 (right) -> -pi sweep.
    final rect = Rect.fromCircle(center: centre, radius: radius);
    if (progress > 0.03) {
      final left = at(rtl ? 1 : 0);
      final right = at(rtl ? 0 : 1);
      final shader = ui.Gradient.linear(
        rtl ? right : left,
        rtl ? left : right,
        [from, via, to],
        [0, 0.55, 1],
      );
      final path =
          Path()..addArc(
            rect,
            rtl ? 0.0 : math.pi,
            rtl ? -progress * math.pi : progress * math.pi,
          );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke + 6
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
          ..shader = shader
          ..color = via.withValues(alpha: 0.35),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeCap = StrokeCap.round
          ..shader = shader,
      );
    }

    // The ends: where the window opened, and where it closes.
    final startPoint = at(0);
    final endPoint = at(1);
    canvas
      ..drawCircle(startPoint, 3.5, Paint()..color = via.withValues(alpha: 0.7))
      ..drawCircle(
        endPoint,
        4.5,
        Paint()
          ..color = to
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

    if (night) {
      _moon(canvas, pos);
    } else {
      _sun(canvas, pos);
    }
  }

  void _sun(Canvas canvas, Offset c) {
    final pulse = 1 + 0.06 * math.sin(breath * math.pi);
    canvas.drawCircle(
      c,
      26 * pulse,
      Paint()
        ..shader = ui.Gradient.radial(c, 26 * pulse, [
          body.withValues(alpha: 0.55),
          body.withValues(alpha: 0),
        ]),
    );
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5 + breath * 0.5;
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * 13,
        c + Offset(math.cos(a), math.sin(a)) * (16.5 + 1.5 * breath),
        Paint()
          ..color = body.withValues(alpha: 0.8)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(
      c,
      10.5,
      Paint()
        ..shader = ui.Gradient.radial(c - const Offset(3, 3), 14, [
          body,
          bodyCore,
        ]),
    );
  }

  void _moon(Canvas canvas, Offset c) {
    canvas.drawCircle(
      c,
      28,
      Paint()
        ..shader = ui.Gradient.radial(c, 28, [
          moon.withValues(alpha: 0.30 + 0.06 * breath),
          moon.withValues(alpha: 0),
        ]),
    );
    final disc = Path()..addOval(Rect.fromCircle(center: c, radius: 12));
    final bite =
        Path()..addOval(
          Rect.fromCircle(center: c + Offset(rtl ? -6 : 6, -4), radius: 10.5),
        );
    canvas.drawPath(
      Path.combine(PathOperation.difference, disc, bite),
      Paint()..color = moon,
    );
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) =>
      old.progress != progress ||
      old.breath != breath ||
      old.rtl != rtl ||
      old.night != night ||
      old.track != track ||
      old.body != body ||
      old.moon != moon;
}
