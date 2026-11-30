import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../azkar/presentation/pages/azkar_details_page.dart';
import '../../../quran/presentation/pages/surah_reader_page.dart';
import '../../../quran/presentation/providers/bookmarks_provider.dart';
import '../../../quran/presentation/providers/reading_history_provider.dart';
import '../../../quran/presentation/providers/reading_progress_provider.dart';
import '../providers/daily_wird_provider.dart';
import 'home_progress.dart';

/// The day's portion in one card: Quran pages, morning and evening azkar,
/// and the tasbeeh — each tappable, each showing how far along it is.
///
/// A ring says how much of the day's portion is done; every line under it has
/// its own bar, so "what is left" is visible without opening anything.
class DailyWirdCard extends ConsumerWidget {
  const DailyWirdCard({super.key, this.showTitle = true});

  /// Off where the page already carries the title (the wird tab's large title).
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wird = ref.watch(dailyWirdProvider);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: wird.when(
        skipLoadingOnReload: true,
        loading: () => const _WirdSkeleton(),
        error:
            (_, _) =>
                _WirdError(onRetry: () => ref.invalidate(dailyWirdProvider)),
        data: (data) => _WirdContent(wird: data, showTitle: showTitle),
      ),
    );
  }
}

class _WirdContent extends ConsumerWidget {
  const _WirdContent({required this.wird, required this.showTitle});

  final DailyWird wird;
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;
    final left = wird.total - wird.completed;
    final complete = wird.isComplete;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ProgressRing(
              value: wird.progress,
              size: 58,
              stroke: 6,
              child:
                  complete
                      ? Icon(Icons.check_rounded, size: 26, color: tokens.brand)
                      : Text(
                        localizeDigits(
                          context,
                          '${(wird.progress * 100).round()}%',
                        ),
                        style: AppTextStyles.body(
                          context,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: tokens.ink,
                        ),
                      ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showTitle) ...[
                    Text(
                      context.tr('daily_wird'),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 19,
                        height: 1.3,
                        color: tokens.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    complete
                        ? context.tr('home_wird_all_done')
                        : localizeDigits(
                          context,
                          AppLocalizations.translate(
                            language,
                            'home_wird_remaining',
                            replacements: {'n': '$left'},
                          ),
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(
                      context,
                      color: complete ? tokens.brand : tokens.inkMuted,
                      fontSize: showTitle ? 12.5 : 15,
                    ).copyWith(fontWeight: showTitle ? null : FontWeight.w700),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: (complete ? tokens.brand : tokens.ink).withValues(
                  alpha: complete ? 0.12 : 0.06,
                ),
                borderRadius: AppRadii.pillAll,
              ),
              child: Text(
                localizeDigits(
                  context,
                  AppLocalizations.translate(
                    language,
                    'wird_done_of',
                    replacements: {
                      'done': '${wird.completed}',
                      'total': '${wird.total}',
                    },
                  ),
                ),
                style: AppTextStyles.caption(
                  context,
                  color: complete ? tokens.brand : tokens.inkMuted,
                  fontSize: 12,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final task in wird.tasks) _TaskRow(task: task),
      ],
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.task});

  final WirdTask task;

  static IconData iconFor(String id) => switch (id) {
    'quran' => Icons.menu_book_rounded,
    'morning' => Icons.wb_twilight_rounded,
    'evening' => Icons.nights_stay_rounded,
    _ => Icons.radio_button_checked_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final done = task.isComplete;
    final due = task.dueNow;

    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: AppRadii.mdAll,
        onTap: () => _open(context, ref, task),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                AppIconTile(
                  done ? Icons.check_rounded : iconFor(task.id),
                  role: AppIconRole.row,
                  tone: due ? AppIconTone.brand : AppIconTone.neutral,
                  selected: done,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.tr(task.titleKey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(
                          context,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: due ? tokens.ink : tokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      AnimatedBar(
                        value: due ? task.progress : 0,
                        height: 5,
                        color: tokens.brand,
                        track: tokens.ink.withValues(
                          alpha: tokens.isDark ? 0.12 : 0.07,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                // What is not due yet is labelled rather than shown as a count
                // someone is failing to reach.
                SizedBox(
                  width: 72,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      due
                          ? localizeDigits(
                            context,
                            '${task.done}/${task.target}',
                          )
                          : context.tr('wird_not_due'),
                      maxLines: 1,
                      style: AppTextStyles.caption(
                        context,
                        color: due ? tokens.inkMuted : tokens.inkFaint,
                        fontSize: 12,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  context.isAppRtl
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: 20,
                  color: tokens.inkFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, WirdTask task) {
    final category = task.category;
    if (category != null) {
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => AzkarDetailsPage(category: category),
            ),
          )
          .then((_) => ref.invalidate(dailyWirdProvider));
      return;
    }

    // The Quran row resumes the reader's own wird — the line they pinned in
    // the reading history — and the last place read only when there is none.
    // "Last read" moves every time a verse is looked up; a wird should not.
    final resume = resumeForWird(
      ref.read(lastReadProvider),
      ref.read(readingHistoryProvider),
    );
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder:
                (_) => SurahReaderPage(
                  surahNumber: resume?.surah ?? 1,
                  initialVerse: resume?.verse,
                  historyId: resume?.historyId,
                ),
          ),
        )
        .then((_) {
          ref.read(readingProgressProvider.notifier).refresh();
          ref.invalidate(dailyWirdProvider);
        });
  }
}

/// Grey bars where the card will be, so the page does not jump when it loads.
class _WirdSkeleton extends StatelessWidget {
  const _WirdSkeleton();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final wash = tokens.ink.withValues(alpha: tokens.isDark ? 0.10 : 0.06);

    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: wash, borderRadius: AppRadii.pillAll),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(color: wash, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    bar(130, 16),
                    const SizedBox(height: AppSpacing.sm),
                    bar(90, 10),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < 3; i++) ...[
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: wash,
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: bar(double.infinity, 12)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
      ),
    );
  }
}

class _WirdError extends StatelessWidget {
  const _WirdError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          const AppIconTile(
            Icons.cloud_off_rounded,
            role: AppIconRole.row,
            tone: AppIconTone.neutral,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              context.tr('wird_unavailable'),
              style: AppTextStyles.body(
                context,
                fontSize: 14,
                color: tokens.inkMuted,
              ),
            ),
          ),
          AppGlassButton(
            label: context.tr('retry'),
            style: AppButtonStyle.quiet,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
