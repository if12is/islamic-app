import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/hijri_service.dart';
import '../../../../core/services/notification_scheduler.dart';
import '../../../../core/services/prayer_calculation_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../../shared/providers/app_providers.dart';
import '../widgets/imsakiya_table.dart';
import 'prayer_settings_page.dart';

/// A Hijri month at a glance, with the Gregorian date under every day.
///
/// Tapping a day shows what it is (a fast day, an eid, a white day) and the
/// prayer times calculated for it — the calendar and the timetable come from
/// the same on-device source. The selected day is marked by a single glass
/// lens that glides from cell to cell; everything else in the grid is flat.
class HijriCalendarPage extends ConsumerStatefulWidget {
  const HijriCalendarPage({super.key});

  @override
  ConsumerState<HijriCalendarPage> createState() => _HijriCalendarPageState();
}

class _HijriCalendarPageState extends ConsumerState<HijriCalendarPage> {
  late int _year;
  late int _month;
  int? _selectedDay;

  /// +1 when the month just moved forward, -1 backward: sets which way the
  /// grid slides in.
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    final today = HijriService.fromGregorian(DateTime.now());
    _year = today.hYear;
    _month = today.hMonth;
    _selectedDay = today.hDay;
  }

  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      var month = _month + delta;
      var year = _year;
      if (month > 12) {
        month = 1;
        year++;
      } else if (month < 1) {
        month = 12;
        year--;
      }
      _direction = delta.sign;
      _month = month;
      _year = year;
      _selectedDay = null;
    });
  }

  void _goToToday() {
    final today = HijriService.fromGregorian(
      DateTime.now(),
      offsetDays: ref.read(prayerCalculationSettingsProvider).hijriOffsetDays,
    );
    setState(() {
      final shift = (today.hYear * 12 + today.hMonth) - (_year * 12 + _month);
      if (shift != 0) {
        _direction = shift.sign;
      }
      _year = today.hYear;
      _month = today.hMonth;
      _selectedDay = today.hDay;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(prayerCalculationSettingsProvider);
    final offset = settings.hijriOffsetDays;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final daysInMonth = HijriService.daysInMonth(_year, _month);
    final today = HijriService.fromGregorian(
      DateTime.now(),
      offsetDays: offset,
    );
    final isCurrentMonth = today.hYear == _year && today.hMonth == _month;

    final firstGregorian = HijriService.toGregorian(
      _year,
      _month,
      1,
      offsetDays: offset,
    );
    final lastGregorian = HijriService.toGregorian(
      _year,
      _month,
      daysInMonth,
      offsetDays: offset,
    );
    // Grid starts on Sunday, matching how Hijri calendars are printed.
    final leadingBlanks = firstGregorian.weekday % 7;

    return AppScaffold(
      title: 'hijri_calendar',
      showBack: true,
      actions: [
        AppIconButton(
          tooltip: context.tr('today'),
          icon: Icons.today_rounded,
          onPressed: _goToToday,
        ),
        AppIconButton(
          tooltip: context.tr('hijri_adjustment'),
          icon: Icons.tune_rounded,
          onPressed:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrayerSettingsPage(),
                ),
              ),
        ),
      ],
      body: Builder(
        builder:
            (context) => ListView(
              padding: AppScaffold.scrollPaddingOf(context),
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragEnd: (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v.abs() < 250) {
                      return;
                    }
                    // Swiping the way the page turns: right-to-left moves
                    // forward in English, left-to-right in Arabic.
                    _shiftMonth((v < 0) != rtl ? 1 : -1);
                  },
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: Column(
                      children: [
                        _MonthHeader(
                          month: _month,
                          year: _year,
                          first: firstGregorian,
                          last: lastGregorian,
                          onPrevious: () => _shiftMonth(-1),
                          onNext: () => _shiftMonth(1),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const _WeekdayRow(),
                        const SizedBox(height: AppSpacing.xs),
                        AnimatedSwitcher(
                          duration: AppMotion.base,
                          switchInCurve: AppMotion.enter,
                          transitionBuilder:
                              (child, animation) => FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: Offset(
                                      0.08 * _direction * (rtl ? -1 : 1),
                                      0,
                                    ),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          layoutBuilder:
                              (current, previous) => Stack(
                                alignment: Alignment.topCenter,
                                children: [
                                  ...previous,
                                  if (current != null) current,
                                ],
                              ),
                          child: _MonthGrid(
                            key: ValueKey('$_year-$_month'),
                            year: _year,
                            month: _month,
                            daysInMonth: daysInMonth,
                            leadingBlanks: leadingBlanks,
                            offset: offset,
                            todayDay: isCurrentMonth ? today.hDay : null,
                            selectedDay: _selectedDay,
                            onSelect: (day) {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedDay = day);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                const _Legend(),
                const SizedBox(height: AppSpacing.lg),
                AnimatedSize(
                  duration: AppMotion.base,
                  curve: AppMotion.enter,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: AppMotion.base,
                    child:
                        _selectedDay == null
                            ? const SizedBox(width: double.infinity)
                            : _DayDetails(
                              key: ValueKey('$_year-$_month-$_selectedDay'),
                              year: _year,
                              month: _month,
                              day: _selectedDay!,
                              offset: offset,
                            ),
                  ),
                ),
                // Ramadan gets its own timetable for the whole month.
                if (HijriService.isRamadan(_month)) ...[
                  const SizedBox(height: AppSpacing.lg),
                  ImsakiyaTable(hijriYear: _year, hijriMonth: _month),
                ],
              ],
            ),
      ),
    );
  }
}

String _yearSuffix(BuildContext context) => context.tr('prayer_year_suffix');

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.year,
    required this.first,
    required this.last,
    required this.onPrevious,
    required this.onNext,
  });

  final int month;
  final int year;
  final DateTime first;
  final DateTime last;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    String gregorian(DateTime d) =>
        '${context.tr('gregorian_month_${d.month}')} ${d.year}';
    final range =
        first.month == last.month && first.year == last.year
            ? gregorian(first)
            : '${gregorian(first)} – ${gregorian(last)}';

    return Row(
      children: [
        AppIconButton(
          tooltip: context.tr('previous_month'),
          icon: Icons.chevron_left_rounded,
          flat: true,
          onPressed: onPrevious,
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: AppMotion.base,
            child: Column(
              key: ValueKey('$year-$month'),
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    localizeDigits(
                      context,
                      '${context.tr('prayer_hijri_month_$month')} '
                      '$year ${_yearSuffix(context)}',
                    ),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.display(context, fontSize: 21),
                  ),
                ),
                Text(
                  localizeDigits(context, range),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption(
                    context,
                    color: tokens.inkMuted,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
        AppIconButton(
          tooltip: context.tr('next_month'),
          icon: Icons.chevron_right_rounded,
          flat: true,
          onPressed: onNext,
        ),
      ],
    );
  }
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final labels = [
      context.tr('day_sun'),
      context.tr('day_mon'),
      context.tr('day_tue'),
      context.tr('day_wed'),
      context.tr('day_thu'),
      context.tr('day_fri'),
      context.tr('day_sat'),
    ];

    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Center(
              child: Text(
                labels[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12,
                  color: i == 5 ? tokens.goldInk : tokens.inkMuted,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}

/// The grid of days, with the selection lens riding underneath its numbers.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    super.key,
    required this.year,
    required this.month,
    required this.daysInMonth,
    required this.leadingBlanks,
    required this.offset,
    required this.todayDay,
    required this.selectedDay,
    required this.onSelect,
  });

  final int year;
  final int month;
  final int daysInMonth;
  final int leadingBlanks;
  final int offset;
  final int? todayDay;
  final int? selectedDay;
  final ValueChanged<int> onSelect;

  static const double cellHeight = 56;

  @override
  Widget build(BuildContext context) {
    final rows = ((leadingBlanks + daysInMonth) / 7).ceil();

    return LayoutBuilder(
      builder: (context, constraints) {
        final cellWidth = constraints.maxWidth / 7;
        final lensWidth = math.min(cellWidth - 4, 44.0);

        final selected = selectedDay;
        final index = selected == null ? 0 : leadingBlanks + selected - 1;
        final row = index ~/ 7;
        final col = index % 7;

        return SizedBox(
          height: rows * cellHeight,
          child: Stack(
            children: [
              // The lens: one glass surface that glides to the chosen day.
              AnimatedPositionedDirectional(
                duration: AppMotion.base,
                curve: Curves.easeOutBack,
                start: col * cellWidth + (cellWidth - lensWidth) / 2,
                top: row * cellHeight + 2,
                width: lensWidth,
                height: cellHeight - 4,
                child: AnimatedOpacity(
                  duration: AppMotion.fast,
                  opacity: selected == null ? 0 : 1,
                  child: GlassContainer(
                    borderRadius: AppRadii.md,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Column(
                children: [
                  for (var r = 0; r < rows; r++)
                    SizedBox(
                      height: cellHeight,
                      child: Row(
                        children: [
                          for (var c = 0; c < 7; c++)
                            Expanded(
                              child: _cell(
                                context,
                                r * 7 + c - leadingBlanks + 1,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _cell(BuildContext context, int day) {
    if (day < 1 || day > daysInMonth) {
      return const SizedBox.shrink();
    }
    final gregorian = HijriService.toGregorian(
      year,
      month,
      day,
      offsetDays: offset,
    );
    final events = HijriService.eventsOn(month, day);
    final fasting =
        events.any((event) => event.isFasting) ||
        HijriService.isRecommendedFastingWeekday(gregorian);
    return _DayCell(
      day: day,
      gregorianDay: gregorian.day,
      isToday: todayDay == day,
      isSelected: selectedDay == day,
      isFriday: gregorian.weekday == DateTime.friday,
      isOddNight: HijriService.isOddNightOfLastTen(month, day),
      hasEvent: events.isNotEmpty,
      isFasting: fasting,
      onTap: () => onSelect(day),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.gregorianDay,
    required this.isToday,
    required this.isSelected,
    required this.isFriday,
    required this.isOddNight,
    required this.hasEvent,
    required this.isFasting,
    required this.onTap,
  });

  final int day;
  final int gregorianDay;
  final bool isToday;
  final bool isSelected;
  final bool isFriday;
  final bool isOddNight;
  final bool hasEvent;
  final bool isFasting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final numberColour =
        isToday
            ? tokens.brand
            : isFriday
            ? tokens.goldInk
            : tokens.ink;

    return Semantics(
      button: true,
      selected: isSelected,
      label: localizeDigits(context, '$day'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // The grid is a fixed-size picture of the month; letting its numerals
        // grow with the system text size only makes them collide.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.base,
              width: 40,
              height: _MonthGrid.cellHeight - 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                color:
                    isToday
                        ? tokens.brand.withValues(
                          alpha: isSelected ? 0.10 : 0.16,
                        )
                        : Colors.transparent,
                border: Border.all(
                  color:
                      isToday
                          ? tokens.brand.withValues(alpha: 0.75)
                          : isOddNight
                          ? tokens.gold.withValues(alpha: 0.9)
                          : Colors.transparent,
                  width: isToday ? 1.6 : 1.4,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      localizeDigits(context, '$day'),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 16.5,
                        height: 1.15,
                        fontWeight:
                            isToday || isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                        color: numberColour,
                      ),
                    ),
                    Text(
                      localizeDigits(context, '$gregorianDay'),
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 10.5,
                        height: 1.2,
                        color: tokens.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      height: 5,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (hasEvent)
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tokens.gold,
                              ),
                            ),
                          if (hasEvent && isFasting) const SizedBox(width: 3),
                          if (isFasting)
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tokens.brand.withValues(alpha: 0.7),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the dots under the numbers mean, once, small.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    Widget item(Widget mark, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 6),
        Text(
          text,
          style: AppTextStyles.caption(
            context,
            fontSize: 12,
            color: tokens.inkMuted,
            height: 1.3,
          ),
        ),
      ],
    );

    Widget dot(Color color) => Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        item(dot(tokens.gold), context.tr('prayer_legend_occasion')),
        item(
          dot(tokens.brand.withValues(alpha: 0.7)),
          context.tr('prayer_legend_fasting'),
        ),
        item(
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: tokens.gold, width: 1.4),
            ),
          ),
          context.tr('prayer_legend_odd_night'),
        ),
      ],
    );
  }
}

class _DayDetails extends ConsumerWidget {
  const _DayDetails({
    super.key,
    required this.year,
    required this.month,
    required this.day,
    required this.offset,
  });

  final int year;
  final int month;
  final int day;
  final int offset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final gregorian = HijriService.toGregorian(
      year,
      month,
      day,
      offsetDays: offset,
    );
    final events = HijriService.eventsOn(month, day);
    final languageCode = Localizations.localeOf(context).languageCode;
    final method = ref.watch(prayerMethodProvider);
    final settings = ref.watch(prayerCalculationSettingsProvider);
    final location = ref.watch(currentLocationCoordinatesProvider);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            localizeDigits(
              context,
              '$day ${context.tr('prayer_hijri_month_$month')} '
              '$year ${_yearSuffix(context)}',
            ),
            style: AppTextStyles.display(context, fontSize: 21),
          ),
          Text(
            localizeDigits(
              context,
              '${weekdayLabel(context, gregorian)} · ${gregorian.day} '
              '${context.tr('gregorian_month_${gregorian.month}')} '
              '${gregorian.year}',
            ),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          if (events.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final event in events)
                  _EventChip(
                    label:
                        event.contested
                            ? '${context.tr(event.key)} · ${context.tr('seasonal_contested')}'
                            : context.tr(event.key),
                    icon:
                        event.isFasting
                            ? Icons.nightlight_round
                            : Icons.star_rounded,
                    fasting: event.isFasting,
                  ),
              ],
            ),
          ],
          if (HijriService.isLastTenOfRamadan(month, day))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.nightlight_round,
                        size: 18,
                        color: tokens.goldInk,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          context.tr('laylat_qadr_note'),
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (HijriService.isRecommendedFastingWeekday(gregorian))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Row(
                children: [
                  Icon(
                    Icons.restaurant_outlined,
                    size: 15,
                    color: tokens.brand,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      context.tr('event_monday_thursday'),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          location.when(
            loading:
                () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Center(child: AppProgress.circular()),
                ),
            error: (_, _) => const SizedBox.shrink(),
            data: (coordinates) {
              final computed = PrayerCalculationService.computeDay(
                latitude: coordinates.latitude,
                longitude: coordinates.longitude,
                method: method,
                date: gregorian,
                settings: settings,
              );

              return DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.groundAlt.withValues(
                    alpha: tokens.isDark ? 0.6 : 0.8,
                  ),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < computed.prayers.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: tokens.line.withValues(alpha: 0.7),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr(computed.prayers[i].id),
                                  style: AppTextStyles.body(
                                    context,
                                    fontSize: 15,
                                    height: 1.3,
                                    color:
                                        computed.prayers[i].id ==
                                                PrayerIds.sunrise
                                            ? tokens.inkMuted
                                            : tokens.ink,
                                  ),
                                ),
                              ),
                              Text(
                                NotificationPlanner.formatClock(
                                  computed.prayers[i].time,
                                  languageCode,
                                ),
                                style: AppTextStyles.display(
                                  context,
                                  fontSize: 16,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  static String weekdayLabel(BuildContext context, DateTime date) => context.tr(
    const [
      'weekday_sunday',
      'weekday_monday',
      'weekday_tuesday',
      'weekday_wednesday',
      'weekday_thursday',
      'weekday_friday',
      'weekday_saturday',
    ][date.weekday % 7],
  );
}

class _EventChip extends StatelessWidget {
  const _EventChip({
    required this.label,
    required this.icon,
    required this.fasting,
  });

  final String label;
  final IconData icon;
  final bool fasting;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tint = fasting ? tokens.brand : tokens.gold;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: tokens.isDark ? 0.20 : 0.13),
        borderRadius: AppRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs + 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: fasting ? tokens.brand : tokens.goldInk,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: AppTextStyles.body(
                  context,
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: tokens.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
