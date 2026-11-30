import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/utils/duration_words.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../prayer_times/domain/entities/prayer_times_entity.dart';

/// One of the five prayers of the day, with its time parsed for today.
class HomePrayerSlot {
  const HomePrayerSlot({
    required this.id,
    required this.prayer,
    required this.time,
  });

  final String id;
  final PrayerEntity prayer;
  final DateTime time;

  static const List<String> order = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

  static String canonicalId(String name) {
    final lower = name.toLowerCase();
    for (final id in order) {
      if (lower.contains(id)) {
        return id;
      }
    }
    return '';
  }

  /// Today's five prayers in the order they fall, whatever order they arrive.
  static List<HomePrayerSlot> fromEntities(List<PrayerEntity> prayers) {
    final slots =
        prayers
            .map((prayer) {
              final id = canonicalId(prayer.name);
              if (id.isEmpty) {
                return null;
              }
              return HomePrayerSlot(
                id: id,
                prayer: prayer,
                time: _parseTime(prayer.time),
              );
            })
            .whereType<HomePrayerSlot>()
            .toList();
    slots.sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
    return slots;
  }

  static DateTime _parseTime(String raw) {
    try {
      final clean = toWesternDigits(raw.split(' ').first);
      final parts = clean.split(':');
      final now = DateTime.now();
      return DateTime(
        now.year,
        now.month,
        now.day,
        int.parse(parts[0]),
        int.parse(parts[1]),
      );
    } catch (_) {
      return DateTime.now();
    }
  }

  /// The localized name of a prayer, or [name] untouched when unknown.
  static String displayName(BuildContext context, String name) {
    final lower = name.toLowerCase();
    for (final id in ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      if (lower.contains(id)) {
        return context.tr(id);
      }
    }
    return name;
  }

  static IconData iconFor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('fajr')) return Icons.wb_twilight_rounded;
    if (lower.contains('sunrise')) return Icons.wb_sunny_outlined;
    if (lower.contains('dhuhr')) return Icons.light_mode_rounded;
    if (lower.contains('asr')) return Icons.wb_cloudy_outlined;
    if (lower.contains('maghrib')) return Icons.nights_stay_outlined;
    if (lower.contains('isha')) return Icons.bedtime_rounded;
    return Icons.access_time_rounded;
  }

  /// "٤:٣٨" and "م", split so a caller can set the marker small.
  static (String, String) clockParts(BuildContext context, DateTime time) {
    final suffix =
        time.hour >= 12 ? context.tr('pm_short') : context.tr('am_short');
    var hour = time.hour % 12;
    if (hour == 0) {
      hour = 12;
    }
    final minutes = time.minute.toString().padLeft(2, '0');
    return (localizeDigits(context, '$hour:$minutes'), suffix);
  }

  static String clock(BuildContext context, DateTime time) {
    final parts = clockParts(context, time);
    return '${parts.$1} ${parts.$2}';
  }
}

/// The hero of the dashboard: a glass panel holding the day's arc — how long
/// until the next prayer, and how much of the window since the last one has
/// gone — and the five prayers laid out beneath it as a timeline.
///
/// It is the only part of the dashboard that moves every second, so it owns the
/// clock; the rest of the page does not rebuild with it. The clock stands down
/// while the tab is hidden behind another one.
class PrayerHero extends StatefulWidget {
  const PrayerHero({
    super.key,
    required this.prayers,
    required this.dateLabel,
    required this.onOpenPrayers,
    this.locationLabel,
  });

  final List<PrayerEntity> prayers;

  /// The date line in the header ("٢٩ جمادى الأولى ١٤٤٨").
  final String dateLabel;
  final String? locationLabel;

  /// Tapping the timeline opens the prayer tab.
  final VoidCallback onOpenPrayers;

  @override
  State<PrayerHero> createState() => _PrayerHeroState();
}

class _PrayerHeroState extends State<PrayerHero> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !TickerMode.valuesOf(context).enabled) {
        return;
      }
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slots = HomePrayerSlot.fromEntities(widget.prayers);

    HomePrayerSlot? current;
    HomePrayerSlot? next;
    DateTime? nextTime;
    for (final slot in slots) {
      if (_now.isBefore(slot.time)) {
        next = slot;
        nextTime = slot.time;
        break;
      }
      current = slot;
    }
    if (current == null && slots.isNotEmpty) {
      current = slots.last;
    }
    if (next == null && slots.isNotEmpty) {
      next = slots.first;
      nextTime = slots.first.time.add(const Duration(days: 1));
    }

    // The arc runs from the prayer just gone to the one coming, so its fill is
    // literally "how much of this window is spent".
    var progress = 0.0;
    if (current != null && nextTime != null) {
      final start =
          current.time.isAfter(_now)
              ? current.time.subtract(const Duration(days: 1))
              : current.time;
      final span = nextTime.difference(start).inSeconds;
      if (span > 0) {
        progress = _now.difference(start).inSeconds / span;
      }
    }
    final until = nextTime == null ? Duration.zero : nextTime.difference(_now);
    final words = remainingInWords(context, until);

    return GlassContainer(
      borderRadius: AppRadii.xl,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _HeroHeader(
            dateLabel: widget.dateLabel,
            locationLabel: widget.locationLabel,
          ),
          const SizedBox(height: AppSpacing.sm),
          PrayerArc(
            progress: progress,
            headline:
                next == null
                    ? '—'
                    : (words.isEmpty ? context.tr('prayer_time_now') : words),
            headlineParts:
                next == null ? const [] : remainingParts(context, until),
            caption:
                next == null
                    ? null
                    : '${context.tr('until_word')} '
                        '${HomePrayerSlot.displayName(context, next.prayer.name)}'
                        ' · ${HomePrayerSlot.clock(context, next.time)}',
          ),
          const SizedBox(height: AppSpacing.md),
          _PrayerStrip(
            slots: slots,
            currentId: current?.id,
            nextId: next?.id,
            onTap: widget.onOpenPrayers,
          ),
        ],
      ),
    );
  }
}

/// The date on one side, the place on the other.
class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.dateLabel, this.locationLabel});

  final String dateLabel;
  final String? locationLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final place = locationLabel;

    return Row(
      children: [
        Icon(Icons.calendar_today_rounded, size: 14, color: tokens.goldInk),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            dateLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(
              context,
              color: tokens.inkMuted,
              fontSize: 12.5,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (place != null && place.isNotEmpty) ...[
          const SizedBox(width: AppSpacing.md),
          Icon(Icons.place_outlined, size: 14, color: tokens.inkFaint),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              place,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(
                context,
                color: tokens.inkMuted,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// --- THE ARC ---------------------------------------------------------------

/// The countdown drawn as a half-circle from one prayer to the next.
///
/// The track is the window between the two prayers; the filled part is how much
/// of it has passed, ending in a gold knob that breathes. It fills in the
/// reading direction — right to left in Arabic — and sweeps in once when it
/// first appears. The number in the bowl is *how long is left*, set large; the
/// words that name the unit are set small beside it.
class PrayerArc extends StatefulWidget {
  const PrayerArc({
    super.key,
    required this.progress,
    required this.headline,
    this.headlineParts = const [],
    this.caption,
    this.maxWidth = 320,
  });

  /// 0 at the previous prayer, 1 at the next one.
  final double progress;

  /// The countdown as one line: read aloud, and drawn when there are no parts.
  final String headline;
  final List<DurationPart> headlineParts;

  /// What the countdown runs to ("حتى العصر · ٤:٢٧ م").
  final String? caption;

  final double maxWidth;

  static const double stroke = 18;

  @override
  State<PrayerArc> createState() => _PrayerArcState();
}

class _PrayerArcState extends State<PrayerArc> with TickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        isRunningFlutterTest || MediaQuery.disableAnimationsOf(context);
    if (still) {
      _entrance.value = 1;
      _pulse.stop();
    } else {
      if (_entrance.status == AnimationStatus.dismissed) {
        _entrance.forward();
      }
      if (!_pulse.isAnimating) {
        _pulse.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final ratio = widget.progress.clamp(0.0, 1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.hasBoundedWidth
                ? math.min(widget.maxWidth, constraints.maxWidth)
                : widget.maxWidth;
        const stroke = PrayerArc.stroke;
        final height = width * 0.5 + stroke;

        return Semantics(
          container: true,
          label: [
            widget.headline,
            if (widget.caption != null) widget.caption,
          ].join('، '),
          child: ExcludeSemantics(
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _ArcPainter(
                          progress: ratio,
                          entrance: CurvedAnimation(
                            parent: _entrance,
                            curve: Curves.easeOutCubic,
                          ),
                          pulse: _pulse,
                          rightToLeft: isRtl,
                          track: tokens.ink.withValues(
                            alpha: tokens.isDark ? 0.14 : 0.08,
                          ),
                          tick: tokens.inkFaint,
                          from: tokens.brandDeep,
                          to: tokens.brand,
                          head: tokens.goldBright,
                          glow: tokens.brand.withValues(
                            alpha: tokens.isDark ? 0.34 : 0.22,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: width * 0.15,
                    bottom: stroke * 0.2,
                    left: 0,
                    right: 0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: width * 0.58,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child:
                                  widget.headlineParts.isEmpty
                                      ? Text(
                                        widget.headline,
                                        maxLines: 1,
                                        style: AppTextStyles.body(
                                          context,
                                          fontSize: _Countdown.bigSize,
                                          height: 1.2,
                                          fontWeight: FontWeight.w700,
                                          color: tokens.ink,
                                        ),
                                      )
                                      : _Countdown(parts: widget.headlineParts),
                            ),
                            if (widget.caption != null)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  widget.caption!,
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.caption(
                                    context,
                                    color: tokens.inkMuted,
                                    fontSize: 14.5,
                                    height: 1.5,
                                  ).copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Each counted part is its own row: "٣ ساعات" over "و ٤٥ دقيقة".
class _Countdown extends StatelessWidget {
  const _Countdown({required this.parts});

  final List<DurationPart> parts;

  static const double bigSize = 32;
  static const double smallSize = 17;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final conjunction = context.tr('and_prefix');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < parts.length; i++)
          _CountdownRow(
            part: parts[i],
            prefix: i > 0 ? conjunction : '',
            tokens: tokens,
          ),
      ],
    );
  }
}

class _CountdownRow extends StatelessWidget {
  const _CountdownRow({
    required this.part,
    required this.prefix,
    required this.tokens,
  });

  final DurationPart part;
  final String prefix;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final bare = part.value == null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (prefix.isNotEmpty)
          Text(
            prefix,
            maxLines: 1,
            style: AppTextStyles.body(
              context,
              fontSize: bare ? _Countdown.bigSize : _Countdown.smallSize,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: tokens.inkMuted,
            ),
          ),
        if (part.value != null) ...[
          Text(
            part.value!,
            maxLines: 1,
            style: AppTextStyles.body(
              context,
              fontSize: _Countdown.bigSize,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: tokens.ink,
            ),
          ),
          const SizedBox(width: 5),
        ],
        Text(
          part.unit,
          maxLines: 1,
          style: AppTextStyles.body(
            context,
            fontSize: bare ? _Countdown.bigSize : _Countdown.smallSize,
            height: 1.2,
            fontWeight: bare ? FontWeight.w700 : FontWeight.w600,
            color: bare ? tokens.ink : tokens.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.progress,
    required this.entrance,
    required this.pulse,
    required this.rightToLeft,
    required this.track,
    required this.tick,
    required this.from,
    required this.to,
    required this.head,
    required this.glow,
  }) : super(repaint: Listenable.merge([entrance, pulse]));

  final double progress;
  final Animation<double> entrance;
  final Animation<double> pulse;
  final bool rightToLeft;
  final Color track;
  final Color tick;
  final Color from;
  final Color to;
  final Color head;
  final Color glow;

  static const int _ticks = 25;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = PrayerArc.stroke;
    final radius = math.min(size.width / 2, size.height) - stroke / 2 - 2;
    final centre = Offset(size.width / 2, size.height - stroke / 2 - 2);
    final rect = Rect.fromCircle(center: centre, radius: radius);
    final shown = progress * entrance.value;

    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );

    // A dotted ruler inside the track: the window cut into equal parts. The
    // dots the fill has reached light up.
    final ruler = radius - stroke / 2 - 11;
    for (var i = 0; i < _ticks; i++) {
      final fraction = i / (_ticks - 1);
      final angle =
          rightToLeft
              ? 2 * math.pi - math.pi * fraction
              : math.pi + math.pi * fraction;
      final point = Offset(
        centre.dx + ruler * math.cos(angle),
        centre.dy + ruler * math.sin(angle),
      );
      final reached = fraction <= shown;
      final major = i % 6 == 0;
      canvas.drawCircle(
        point,
        major ? 2.1 : 1.4,
        Paint()
          ..color =
              reached
                  ? to.withValues(alpha: 0.85)
                  : tick.withValues(alpha: major ? 0.55 : 0.32),
      );
    }

    if (shown <= 0.001) {
      return;
    }

    // A soft foot where the fill begins, so it grows out of the track.
    canvas.drawCircle(
      Offset(centre.dx + radius * (rightToLeft ? 1 : -1), centre.dy),
      stroke / 2,
      Paint()..color = Color.lerp(track, from, 0.7)!,
    );

    final sweep = math.pi * shown * (rightToLeft ? -1 : 1);
    final start = rightToLeft ? 2 * math.pi : math.pi;

    canvas
      ..drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = glow
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke + 10
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
      )
      ..drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          // Linear across the arc's box: a sweep gradient measured in absolute
          // angles clamps to one colour for the right-to-left arc.
          ..shader = LinearGradient(
            begin: rightToLeft ? Alignment.centerRight : Alignment.centerLeft,
            end: rightToLeft ? Alignment.centerLeft : Alignment.centerRight,
            colors: [from, to, head],
            stops: const [0.0, 0.62, 1.0],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );

    // A faint highlight along the top edge of the fill, like light on glass.
    canvas.drawArc(
      rect.deflate(stroke * 0.22),
      start,
      sweep,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // The knob marks where the day has got to, with a halo that breathes.
    final angle = start + sweep;
    final knob = Offset(
      centre.dx + radius * math.cos(angle),
      centre.dy + radius * math.sin(angle),
    );
    final breath = Curves.easeInOut.transform(pulse.value);
    canvas
      ..drawCircle(
        knob,
        stroke * (0.62 + 0.38 * breath),
        Paint()..color = head.withValues(alpha: 0.30 * (1 - breath * 0.8)),
      )
      ..drawCircle(knob, stroke * 0.52, Paint()..color = head)
      ..drawCircle(
        knob,
        stroke * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) =>
      old.progress != progress ||
      old.rightToLeft != rightToLeft ||
      old.track != track ||
      old.from != from ||
      old.to != to ||
      old.head != head;
}

// --- THE TIMELINE ----------------------------------------------------------

/// The five prayers in a row: the one that is current filled, the one coming
/// ringed in gold, the ones gone dimmed. The arc above runs from the first of
/// those to the second.
class _PrayerStrip extends StatelessWidget {
  const _PrayerStrip({
    required this.slots,
    required this.currentId,
    required this.nextId,
    required this.onTap,
  });

  final List<HomePrayerSlot> slots;
  final String? currentId;
  final String? nextId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    if (slots.isEmpty) {
      return const SizedBox.shrink();
    }

    return Material(
      color: tokens.surface.withValues(alpha: tokens.isDark ? 0.34 : 0.50),
      borderRadius: AppRadii.mdAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.sm + 2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final slot in slots)
                Expanded(
                  child: _StripCell(
                    slot: slot,
                    isCurrent: slot.id == currentId,
                    isNext: slot.id == nextId,
                    isPast: _isPast(slot),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Gone for the day: before the current prayer in the day's order.
  bool _isPast(HomePrayerSlot slot) {
    final current = HomePrayerSlot.order.indexOf(currentId ?? '');
    final index = HomePrayerSlot.order.indexOf(slot.id);
    return current >= 0 && index < current;
  }
}

class _StripCell extends StatelessWidget {
  const _StripCell({
    required this.slot,
    required this.isCurrent,
    required this.isNext,
    required this.isPast,
  });

  final HomePrayerSlot slot;
  final bool isCurrent;
  final bool isNext;
  final bool isPast;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final name = HomePrayerSlot.displayName(context, slot.prayer.name);
    final time = HomePrayerSlot.clock(context, slot.time);
    final dim = isPast && !isCurrent;

    final circleColor =
        isCurrent
            ? tokens.brand
            : (isNext
                ? tokens.gold.withValues(alpha: 0.18)
                : tokens.ink.withValues(alpha: dim ? 0.05 : 0.08));
    final iconColor =
        isCurrent
            ? tokens.surfaceRaised
            : (isNext
                ? tokens.goldInk
                : (dim ? tokens.inkFaint : tokens.inkMuted));

    return MergeSemantics(
      child: Semantics(
        label: '$name $time',
        selected: isCurrent,
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AppMotion.base,
                curve: AppMotion.enter,
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: circleColor,
                  border:
                      isNext
                          ? Border.all(color: tokens.gold, width: 1.6)
                          : null,
                  boxShadow:
                      isCurrent
                          ? AppShadows.glow(tokens.brand, alpha: 0.30)
                          : null,
                ),
                child: Icon(
                  HomePrayerSlot.iconFor(slot.prayer.name),
                  size: 19,
                  color: iconColor,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  maxLines: 1,
                  style: AppTextStyles.caption(
                    context,
                    color:
                        isCurrent || isNext
                            ? tokens.ink
                            : (dim ? tokens.inkFaint : tokens.inkMuted),
                    fontSize: 12,
                    height: 1.3,
                  ).copyWith(
                    fontWeight:
                        isCurrent || isNext ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  time,
                  maxLines: 1,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 12.5,
                    height: 1.4,
                    color:
                        isCurrent || isNext
                            ? tokens.ink
                            : (dim ? tokens.inkFaint : tokens.inkMuted),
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
