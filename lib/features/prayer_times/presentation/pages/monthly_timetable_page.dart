import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/prayer_calculation_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../domain/monthly_timetable.dart';
import '../widgets/monthly_timetable_poster.dart';
import '../../../../core/utils/arabic_numerals.dart';

/// A whole month of prayer times, for planning ahead and for printing.
///
/// The daily screen answers "when is the next prayer"; this answers "what does
/// the week after next look like", which is the question someone asks when
/// booking a flight or arranging a shift. Every row comes from the same
/// on-device calculation as the daily screen, so the two can never disagree,
/// and it works with no connection because nothing here is fetched.
class MonthlyTimetablePage extends ConsumerStatefulWidget {
  const MonthlyTimetablePage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MonthlyTimetablePage()),
    );
  }

  @override
  ConsumerState<MonthlyTimetablePage> createState() =>
      _MonthlyTimetablePageState();
}

class _MonthlyTimetablePageState extends ConsumerState<MonthlyTimetablePage> {
  late int _year;
  late int _month;

  static const double _rowHeight = 52;
  static const double _headingHeight = 44;

  /// Widths the table would like. When the screen is wider they are scaled up
  /// to fill it; when it is narrower the whole table scrolls sideways as one
  /// piece.
  ///
  /// A pinned day column with the times scrolling beside it was the first
  /// shape tried, and it cannot be built honestly: one `ScrollController`
  /// cannot drive thirty-one scroll views, and syncing thirty-one of them is a
  /// jitter machine. Scrolling the table as a single object is both simpler
  /// and steadier.
  static const double _dayWidth = 66;
  static const double _timeWidth = 47;

  final ScrollController _scroll = ScrollController();
  bool _openedOnToday = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _step(int by) {
    HapticFeedback.selectionClick();
    final (year, month) = MonthlyTimetable.shift(_year, _month, by);
    setState(() {
      _year = year;
      _month = month;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _bringTodayIntoView());
  }

  /// Open on the current week rather than on the first of the month.
  void _bringTodayIntoView() {
    if (!_scroll.hasClients) {
      return;
    }
    final now = DateTime.now();
    final target =
        (now.year == _year && now.month == _month)
            ? ((now.day - 3) * _rowHeight).clamp(
              0.0,
              _scroll.position.maxScrollExtent,
            )
            : 0.0;
    _scroll.animateTo(target, duration: AppMotion.slow, curve: AppMotion.enter);
  }

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    final location = ref.watch(currentLocationCoordinatesProvider);
    final method = ref.watch(prayerMethodProvider);
    final settings = ref.watch(prayerCalculationSettingsProvider);
    final place = ref.watch(locationLabelProvider).value ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_openedOnToday) {
        _openedOnToday = true;
        _bringTodayIntoView();
      }
    });

    return AppScaffold(
      title: 'monthly_timetable',
      showBack: true,
      body: location.when(
        loading: () => const Center(child: AppProgress.circular(size: 28)),
        error:
            (_, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppIconTile(
                      Icons.event_busy_outlined,
                      role: AppIconRole.feature,
                      tone: AppIconTone.neutral,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      context.tr('imsakiya_unavailable'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(context),
                    ),
                  ],
                ),
              ),
            ),
        data: (coordinates) {
          final table = MonthlyTimetable.build(
            year: _year,
            month: _month,
            latitude: coordinates.latitude,
            longitude: coordinates.longitude,
            method: method,
            settings: settings,
          );

          return Column(
            children: [
              _MonthBar(
                label: _monthLabel(context, _year, _month),
                hijriLabel: _hijriLabel(context, table),
                place: place,
                onPrevious: () => _step(-1),
                onNext: () => _step(1),
                onShare: () => _shareSheet(table, place, language),
              ),
              Expanded(child: _table(table, language)),
            ],
          );
        },
      ),
    );
  }

  Widget _table(MonthlyTimetable table, String language) {
    final today = DateTime.now();
    final tokens = context.tokens;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.navClearance,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const natural = _dayWidth + _timeWidth * 6;
          final available = constraints.maxWidth;
          final scale = available > natural ? available / natural : 1.0;
          final dayWidth = _dayWidth * scale;
          final timeWidth = _timeWidth * scale;
          final tableWidth = natural * scale;

          return DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.surface.withValues(
                alpha: AppCard.surfaceOpacity(tokens),
              ),
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(
                color: tokens.glassEdge.withValues(
                  alpha: tokens.isDark ? 0.10 : 0.55,
                ),
              ),
              boxShadow: AppShadows.soft(tokens.ink),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics:
                    scale > 1
                        ? const NeverScrollableScrollPhysics()
                        : const ClampingScrollPhysics(),
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      _HeadingRow(
                        dayWidth: dayWidth,
                        timeWidth: timeWidth,
                        height: _headingHeight,
                      ),
                      Expanded(
                        child: ListView.builder(
                          controller: _scroll,
                          itemCount: table.days.length,
                          itemExtent: _rowHeight,
                          padding: EdgeInsets.zero,
                          itemBuilder: (context, index) {
                            final day = table.days[index];
                            return _DayRow(
                              day: day,
                              language: language,
                              isToday: day.isSameDayAs(today),
                              isLast: index == table.days.length - 1,
                              dayWidth: dayWidth,
                              timeWidth: timeWidth,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------- sharing

  Future<void> _shareSheet(
    MonthlyTimetable table,
    String place,
    String language,
  ) async {
    final choice = await AppSheet.show<String>(
      context: context,
      title: context.tr('share_image'),
      builder:
          (sheet) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppSettingsSection(
                children: [
                  AppListTile(
                    icon: Icons.image_outlined,
                    title: sheet.tr('share_image'),
                    chevron: true,
                    onTap: () => Navigator.of(sheet).pop('image'),
                  ),
                  AppListTile(
                    icon: Icons.notes_rounded,
                    title: sheet.tr('share_text'),
                    chevron: true,
                    onTap: () => Navigator.of(sheet).pop('text'),
                  ),
                ],
              ),
            ],
          ),
    );

    if (!mounted || choice == null) {
      return;
    }
    if (choice == 'image') {
      await _shareImage(table, place, language);
    } else {
      await _shareText(table, place, language);
    }
  }

  Future<void> _shareText(
    MonthlyTimetable table,
    String place,
    String language,
  ) async {
    final buffer =
        StringBuffer()..writeln(
          '${context.tr('monthly_timetable')} — '
          '${_monthLabel(context, _year, _month)}',
        );
    if (place.isNotEmpty) {
      buffer.writeln(place);
    }
    buffer.writeln();

    for (final day in table.days) {
      final times = [
        for (final id in PrayerIds.all)
          '${context.tr(id)} ${formatTableClock(day[id], language)}',
      ].join(' · ');
      buffer.writeln(
        '${day.date.day} ${weekdayName(context, day.date)} — $times',
      );
    }

    await SharePlus.instance.share(ShareParams(text: buffer.toString()));
  }

  Future<void> _shareImage(
    MonthlyTimetable table,
    String place,
    String language,
  ) async {
    final preparing = context.tr('preparing_image');
    final failed = context.tr('share_failed');
    final today = DateTime.now();

    final poster = MonthlyTimetablePoster(
      monthLabel: _monthLabel(context, _year, _month),
      hijriLabel: _hijriLabel(context, table),
      locationLabel: place.isEmpty ? context.tr('location_unknown') : place,
      labels: TimetablePosterLabels(
        title: context.tr('monthly_timetable'),
        day: context.tr('imsakiya_day'),
        weekday: context.tr('weekday'),
        hijri: context.tr('hijri'),
        columns: [for (final id in PrayerIds.all) context.tr(id)],
        footer: context.tr('imsakiya_footer'),
        appName: context.tr('app_title'),
      ),
      entries: [
        for (final day in table.days)
          TimetableEntry(
            day: day.date.day,
            weekday: weekdayName(context, day.date),
            hijri:
                '${day.hijri.day} '
                '${language == 'ar' ? day.hijri.monthNameAr : day.hijri.monthNameEn}',
            isFriday: day.isFriday,
            isToday: day.isSameDayAs(today),
            times: [
              for (final id in PrayerIds.all)
                formatTableClock(day[id], language),
            ],
          ),
      ],
    );

    final dismissPreparing = AppToast.show(
      context,
      preparing,
      type: AppToastType.info,
    );

    try {
      // Measured rather than guessed: thirty-one rows overflowed a fixed
      // canvas and the last days of the month came out under Flutter's
      // overflow stripes.
      final bytes = await ScreenshotController().captureFromLongWidget(
        poster,
        delay: const Duration(milliseconds: 200),
        pixelRatio: 1,
        constraints: const BoxConstraints(
          minWidth: MonthlyTimetablePoster.width,
          maxWidth: MonthlyTimetablePoster.width,
        ),
      );

      dismissPreparing();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'image/png', name: 'timetable.png'),
          ],
          fileNameOverrides: const ['timetable.png'],
        ),
      );
    } catch (e, stack) {
      AppLogger.error('Failed to render the monthly timetable', e, stack);
      dismissPreparing();
      if (mounted) {
        AppToast.show(context, failed, type: AppToastType.error);
      }
    }
  }

  // ----------------------------------------------------------------- labels

  static String _monthLabel(BuildContext context, int year, int month) =>
      '${context.tr('gregorian_month_$month')} $year';

  /// "شعبان – رمضان ١٤٤٨". A Gregorian month almost always straddles two
  /// Hijri months, and naming only one of them would misdate half the sheet.
  static String _hijriLabel(BuildContext context, MonthlyTimetable table) {
    final span = table.hijriSpan;
    if (span.isEmpty) {
      return '';
    }
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    String name(HijriParts parts) =>
        arabic ? parts.monthNameAr : parts.monthNameEn;

    final first = span.first;
    final last = span.last;
    if (span.length == 1) {
      return '${name(first)} ${first.year}';
    }
    final years =
        first.year == last.year
            ? '${last.year}'
            : '${first.year} – ${last.year}';
    return '${name(first)} – ${name(last)} $years';
  }
}

/// Sunday-first, matching `DateTime.weekday % 7`.
String weekdayName(BuildContext context, DateTime date) => context.tr(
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

/// A compact reading for a table: no am/pm marker.
///
/// Every column is unambiguous on its own — Fajr is never in the afternoon,
/// Isha never in the morning — and six suffixes across a phone-width row cost
/// more room than they explain. This is also how printed timetables have
/// always done it.
String formatTableClock(DateTime? time, String language) {
  if (time == null) {
    return '—';
  }
  var hour = time.hour % 12;
  if (hour == 0) {
    hour = 12;
  }
  final text = '$hour:${time.minute.toString().padLeft(2, '0')}';
  return localizeDigitsFor(language, text);
}

class _HeadingRow extends StatelessWidget {
  const _HeadingRow({
    required this.dayWidth,
    required this.timeWidth,
    required this.height,
  });

  final double dayWidth;
  final double timeWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    Widget cell(String text, double width, {bool quiet = false}) => SizedBox(
      width: width,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              maxLines: 1,
              style: AppTextStyles.caption(
                context,
                color: quiet ? tokens.inkMuted : tokens.ink,
                fontSize: 12,
                height: 1.2,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );

    return Container(
      // brandSoft, not brand: brand is a dark green in the light theme and a
      // bright one in the dark theme, so a single foreground colour cannot be
      // legible on both. brandSoft tracks the theme and takes plain ink.
      color: tokens.brandSoft,
      height: height,
      child: Row(
        children: [
          cell(context.tr('imsakiya_day'), dayWidth),
          for (final id in PrayerIds.all)
            cell(context.tr(id), timeWidth, quiet: id == PrayerIds.sunrise),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.language,
    required this.isToday,
    required this.isLast,
    required this.dayWidth,
    required this.timeWidth,
  });

  final TimetableDay day;
  final String language;
  final bool isToday;
  final bool isLast;
  final double dayWidth;
  final double timeWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    final background =
        isToday
            ? tokens.brand.withValues(alpha: tokens.isDark ? 0.22 : 0.13)
            : day.isFriday
            ? tokens.gold.withValues(alpha: tokens.isDark ? 0.12 : 0.10)
            : Colors.transparent;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        border:
            isLast
                ? null
                : Border(
                  bottom: BorderSide(
                    color: tokens.line.withValues(alpha: 0.55),
                  ),
                ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: dayWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                children: [
                  // The date numeral carries the row, the weekday explains it.
                  Container(
                    width: 4,
                    height: 26,
                    margin: const EdgeInsetsDirectional.only(end: 6),
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.pillAll,
                      color:
                          isToday
                              ? tokens.brand
                              : day.isFriday
                              ? tokens.gold
                              : Colors.transparent,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            localizeDigits(context, '${day.date.day}'),
                            style: AppTextStyles.display(
                              context,
                              fontSize: 16,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: isToday ? tokens.brand : tokens.ink,
                            ),
                          ),
                        ),
                        Text(
                          weekdayName(context, day.date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption(
                            context,
                            color:
                                day.isFriday ? tokens.goldInk : tokens.inkMuted,
                            fontSize: 11,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final id in PrayerIds.all)
            SizedBox(
              width: timeWidth,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatTableClock(day[id], language),
                    maxLines: 1,
                    style: AppTextStyles.body(
                      context,
                      // Sunrise is not a prayer, so it is present but quieter —
                      // otherwise the eye counts six prayers on this sheet.
                      color:
                          id == PrayerIds.sunrise
                              ? tokens.inkMuted
                              : tokens.ink,
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.label,
    required this.hijriLabel,
    required this.place,
    required this.onPrevious,
    required this.onNext,
    required this.onShare,
  });

  final String label;
  final String hijriLabel;
  final String place;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    // A Row already lays its children out in reading order, so "previous"
    // lands on the correct side by itself — but the chevron has to be told,
    // or it points into the month it just came from.
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: AppCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            AppIconButton(
              tooltip: context.tr('previous_month'),
              onPressed: onPrevious,
              flat: true,
              icon:
                  rtl
                      ? Icons.chevron_right_rounded
                      : Icons.chevron_left_rounded,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: AppMotion.base,
                child: Column(
                  key: ValueKey(label),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      localizeDigits(context, label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.display(context, fontSize: 18),
                    ),
                    if (hijriLabel.isNotEmpty)
                      Text(
                        localizeDigits(context, hijriLabel),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.inkMuted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    if (place.isNotEmpty)
                      Text(
                        place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.inkFaint,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            AppIconButton(
              tooltip: context.tr('next_month'),
              onPressed: onNext,
              flat: true,
              icon:
                  rtl
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
            ),
            AppIconButton(
              tooltip: context.tr('share_image'),
              onPressed: onShare,
              flat: true,
              icon: Icons.ios_share_rounded,
              iconSize: 20,
            ),
          ],
        ),
      ),
    );
  }
}
