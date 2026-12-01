import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../data/reading_progress_store.dart';
import '../../domain/entities/khatmah_plan.dart';
import '../../domain/weekly_report.dart';
import '../providers/reading_progress_provider.dart';
import '../widgets/quran_reveal.dart';
import '../widgets/weekly_report_card.dart';

/// Reading habits at a glance: the streak, the year, and the totals.
class ReadingStatsPage extends ConsumerWidget {
  const ReadingStatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(readingProgressProvider);
    final plan = ref.watch(khatmahPlanProvider);
    final tokens = context.tokens;

    return AppScaffold(
      showBack: true,
      title: 'reading_stats',
      body: summary.when(
        loading: () => const Center(child: AppProgress.circular(size: 28)),
        error:
            (error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(context, color: tokens.danger),
                ),
              ),
            ),
        data:
            (data) => Builder(
              builder: (context) {
                final blocks = <Widget>[
                  _weeklyReport(context, data),
                  _streakCard(context, data),
                  _totalsCard(context, data),
                  _weekCard(context, data),
                  _yearCard(context, data),
                  if (plan != null) _planCard(context, plan, data),
                ];
                return ListView(
                  padding: AppScaffold.scrollPaddingOf(context),
                  children: [
                    for (var i = 0; i < blocks.length; i++)
                      QuranReveal(
                        index: i,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: blocks[i],
                        ),
                      ),
                  ],
                );
              },
            ),
      ),
    );
  }

  /// This week, with last week beside it and a way to send it to someone.
  Widget _weeklyReport(BuildContext context, ReadingSummary data) {
    final report = WeeklyReport.of(data.days);
    final previous = WeeklyReport.of(data.days, weeksAgo: 1);

    return WeeklyReportCard(
      report: report,
      previous: previous,
      onShare: () async {
        final failed = context.tr('share_failed');
        final ok = await WeeklyReportSharing.share(
          context: context,
          report: report,
          previous: previous,
        );
        if (!ok && context.mounted) {
          AppToast.show(context, failed, type: AppToastType.error);
        }
      },
    );
  }

  Widget _card(
    BuildContext context, {
    required String title,
    required IconData icon,
    String? subtitle,
    required List<Widget> children,
  }) {
    final tokens = context.tokens;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(
                icon,
                role: AppIconRole.row,
                tone: AppIconTone.accent,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 17,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              subtitle,
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          ...children,
        ],
      ),
    );
  }

  Widget _streakCard(BuildContext context, ReadingSummary data) {
    final tokens = context.tokens;
    final languageCode = Localizations.localeOf(context).languageCode;

    return _card(
      context,
      title: context.tr('reading_streak'),
      icon: Icons.local_fire_department_rounded,
      subtitle: context.tr('reading_streak_desc'),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text(
                    '${data.totals.currentStreak}',
                    style: AppTextStyles.display(
                      context,
                      fontSize: 52,
                      color: tokens.brand,
                    ).copyWith(height: 1.1),
                  ),
                  Text(
                    context.tr('current_streak'),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            Container(width: 1, height: 56, color: tokens.line),
            Expanded(
              child: Column(
                children: [
                  Text(
                    '${data.totals.longestStreak}',
                    style: AppTextStyles.display(
                      context,
                      fontSize: 34,
                      color: tokens.ink,
                    ).copyWith(height: 1.3),
                  ),
                  Text(
                    context.tr('longest_streak'),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Text(
            AppLocalizations.translate(
              languageCode,
              'today_read_pages',
              replacements: {'count': data.today.pageCount.toString()},
            ),
            style: AppTextStyles.body(context, fontSize: 14, color: tokens.ink),
          ),
        ),
      ],
    );
  }

  Widget _totalsCard(BuildContext context, ReadingSummary data) {
    final languageCode = Localizations.localeOf(context).languageCode;

    return _card(
      context,
      title: context.tr('reading_totals'),
      icon: Icons.stacked_bar_chart_rounded,
      children: [
        Row(
          children: [
            Expanded(
              child: _metric(
                context,
                value: data.totals.days.toString(),
                label: context.tr('days_read'),
              ),
            ),
            Expanded(
              child: _metric(
                context,
                value: data.totals.pages.toString(),
                label: context.tr('pages_read'),
              ),
            ),
            Expanded(
              child: _metric(
                context,
                value: AppLocalizations.translate(
                  languageCode,
                  'minutes_value',
                  replacements: {'minutes': data.totals.minutes.toString()},
                ),
                label: context.tr('time_read'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metric(
    BuildContext context, {
    required String value,
    required String label,
  }) {
    final tokens = context.tokens;
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: AppTextStyles.display(
              context,
              fontSize: 22,
              color: tokens.ink,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.caption(
            context,
            fontSize: 11.5,
            color: tokens.inkFaint,
          ),
        ),
      ],
    );
  }

  /// The last seven days as bars — the shape of the current week.
  Widget _weekCard(BuildContext context, ReadingSummary data) {
    final tokens = context.tokens;
    final today = DateTime.now();
    final byDay = {
      for (final day in data.days) ReadingProgressStore.keyFor(day.date): day,
    };

    final week = List.generate(7, (index) {
      final date = DateTime(today.year, today.month, today.day - (6 - index));
      return byDay[ReadingProgressStore.keyFor(date)] ?? ReadingDay.empty(date);
    });
    final maxPages = week.fold<int>(
      1,
      (value, day) => day.pageCount > value ? day.pageCount : value,
    );

    return _card(
      context,
      title: context.tr('this_week'),
      icon: Icons.calendar_view_week_rounded,
      children: [
        SizedBox(
          height: 132,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final day in week)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${day.pageCount}',
                        style: AppTextStyles.caption(
                          context,
                          fontSize: 11,
                          color:
                              day.pageCount == 0
                                  ? tokens.inkFaint
                                  : tokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      // The bar takes whatever height is left rather than a
                      // fixed 70: a hard-coded column adds up to more than the
                      // box the moment a font metric changes.
                      Expanded(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0.05,
                            end: (day.pageCount / maxPages).clamp(0.05, 1.0),
                          ),
                          duration: AppMotion.slow,
                          curve: AppMotion.enter,
                          builder:
                              (context, factor, _) => FractionallySizedBox(
                                alignment: Alignment.bottomCenter,
                                heightFactor: factor,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        day.pageCount == 0
                                            ? tokens.groundAlt
                                            : tokens.brand,
                                    borderRadius: AppRadii.pillAll,
                                  ),
                                ),
                              ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs + 2),
                      Text(
                        _weekdayLabel(context, day.date.weekday),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(
                          context,
                          fontSize: 11,
                          color: tokens.inkFaint,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// A year of reading, one square per day.
  Widget _yearCard(BuildContext context, ReadingSummary data) {
    final tokens = context.tokens;
    final today = DateTime.now();
    final byDay = {
      for (final day in data.days)
        ReadingProgressStore.keyFor(day.date): day.pageCount,
    };

    // 53 weeks ending this week, laid out in columns of 7 days.
    final start = DateTime(
      today.year,
      today.month,
      today.day - (52 * 7 + today.weekday % 7),
    );

    return _card(
      context,
      title: context.tr('reading_year'),
      icon: Icons.grid_on_rounded,
      subtitle: context.tr('reading_year_desc'),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // 53 weeks is far wider than any phone, and the columns run oldest
          // first — so the view opened on a year of empty squares while every
          // day actually read sat off the far edge. Start at the recent end.
          reverse: true,
          child: Row(
            children: [
              for (var week = 0; week < 53; week++)
                Column(
                  children: [
                    for (var weekday = 0; weekday < 7; weekday++)
                      Builder(
                        builder: (context) {
                          final date = DateTime(
                            start.year,
                            start.month,
                            start.day + week * 7 + weekday,
                          );
                          final pages =
                              byDay[ReadingProgressStore.keyFor(date)] ?? 0;
                          final isFuture = date.isAfter(today);
                          final isToday =
                              date.year == today.year &&
                              date.month == today.month &&
                              date.day == today.day;

                          return Container(
                            width: 11,
                            height: 11,
                            margin: const EdgeInsets.all(1.5),
                            decoration: BoxDecoration(
                              color:
                                  isFuture
                                      ? Colors.transparent
                                      : _heatColor(pages, tokens),
                              borderRadius: BorderRadius.circular(3),
                              // A ring on today, so the eye has somewhere to
                              // land in a field of identical squares.
                              border:
                                  isToday
                                      ? Border.all(
                                        color: tokens.gold,
                                        width: 1.6,
                                      )
                                      : null,
                            ),
                          );
                        },
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Color _heatColor(int pages, AppTokens tokens) {
    if (pages <= 0) {
      return tokens.groundAlt;
    }
    if (pages < 3) {
      return tokens.brand.withValues(alpha: 0.35);
    }
    if (pages < 7) {
      return tokens.brand.withValues(alpha: 0.6);
    }
    if (pages < 15) {
      return tokens.brand.withValues(alpha: 0.8);
    }
    return tokens.brand;
  }

  Widget _planCard(
    BuildContext context,
    KhatmahPlan plan,
    ReadingSummary data,
  ) {
    final tokens = context.tokens;
    final languageCode = Localizations.localeOf(context).languageCode;
    final today = DateTime.now();

    return _card(
      context,
      title: context.tr('khatmah_plan'),
      icon: Icons.flag_rounded,
      children: [
        ClipRRect(
          borderRadius: AppRadii.pillAll,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: plan.progress(data.planPagesRead)),
            duration: AppMotion.slow,
            curve: AppMotion.enter,
            builder:
                (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: tokens.groundAlt,
                  valueColor: AlwaysStoppedAnimation(tokens.brand),
                ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          AppLocalizations.translate(
            languageCode,
            'khatmah_progress',
            replacements: {
              'read': data.planPagesRead.toString(),
              'total': KhatmahPlan.totalPages.toString(),
            },
          ),
          style: AppTextStyles.body(context, fontSize: 14, color: tokens.ink),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          AppLocalizations.translate(
            languageCode,
            'khatmah_day_of',
            replacements: {
              'day': plan.dayNumber(today).clamp(1, plan.days).toString(),
              'days': plan.days.toString(),
            },
          ),
          style: AppTextStyles.caption(context, color: tokens.inkMuted),
        ),
      ],
    );
  }

  String _weekdayLabel(BuildContext context, int weekday) {
    const keys = [
      'day_mon',
      'day_tue',
      'day_wed',
      'day_thu',
      'day_fri',
      'day_sat',
      'day_sun',
    ];
    return context.tr(keys[(weekday - 1) % 7]);
  }
}
