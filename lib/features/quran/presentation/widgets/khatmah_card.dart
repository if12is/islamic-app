import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../domain/entities/khatmah_plan.dart';
import '../pages/reading_stats_page.dart';
import '../providers/reading_progress_provider.dart';

/// The khatmah plan on the Quran tab: start one, or see where today stands.
///
/// The daily portion is re-spread over the days that are left, so a missed day
/// nudges tomorrow instead of leaving an impossible pile at the end.
///
/// With no plan running it stays folded to a single row. Open, it was a block
/// of five choices between the search field and the index — so the surah list,
/// which is what this tab is for, began at the bottom edge of the screen.
/// Someone who came to read had to scroll past a planning tool to reach the
/// Fatiha. Folded, it still says it is there, which is all it needs to do
/// until someone wants it.
class KhatmahCard extends ConsumerStatefulWidget {
  const KhatmahCard({super.key});

  static const List<int> _presets = [7, 15, 30, 60];

  @override
  ConsumerState<KhatmahCard> createState() => _KhatmahCardState();
}

class _KhatmahCardState extends ConsumerState<KhatmahCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(khatmahPlanProvider);
    final summary = ref.watch(readingProgressProvider).value;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: AnimatedSize(
        duration: AppMotion.base,
        curve: AppMotion.enter,
        alignment: Alignment.topCenter,
        child:
            plan == null
                ? _setup(context, ref)
                : _progress(context, ref, plan, summary),
      ),
    );
  }

  Widget _setup(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: AppRadii.smAll,
          onTap: () => setState(() => _expanded = !_expanded),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(child: _header(context, context.tr('khatmah_plan'))),
                Flexible(
                  child: Text(
                    context.tr('khatmah_not_started'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkFaint,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: AppMotion.base,
                  child: Icon(
                    Icons.expand_more_rounded,
                    color: tokens.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.tr('khatmah_plan_desc'),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final days in KhatmahCard._presets)
                AppChip(
                  selected: false,
                  label: AppLocalizations.translate(
                    Localizations.localeOf(context).languageCode,
                    'khatmah_in_days',
                    replacements: {'days': days.toString()},
                  ),
                  onChanged:
                      (_) => ref.read(khatmahPlanProvider.notifier).start(days),
                ),
              AppChip(
                selected: false,
                icon: Icons.edit_rounded,
                label: context.tr('khatmah_custom'),
                onChanged: (_) => _askForDays(context, ref),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _progress(
    BuildContext context,
    WidgetRef ref,
    KhatmahPlan plan,
    ReadingSummary? summary,
  ) {
    final tokens = context.tokens;
    final pagesRead = summary?.planPagesRead ?? 0;
    final today = DateTime.now();
    final target = plan.todayTarget(today, pagesRead);
    final ahead = plan.pagesAhead(today, pagesRead);
    final todayPages = summary?.today.pageCount ?? 0;
    final languageCode = Localizations.localeOf(context).languageCode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _header(context, context.tr('khatmah_plan'))),
            AppIconButton(
              flat: true,
              tooltip: context.tr('reading_stats'),
              icon: Icons.insights_rounded,
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ReadingStatsPage(),
                    ),
                  ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (plan.isComplete) ...[
          Row(
            children: [
              Icon(Icons.emoji_events_rounded, color: tokens.goldInk),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  context.tr('khatmah_completed'),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 17,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppGlassButton(
            onPressed: () => ref.read(khatmahPlanProvider.notifier).cancel(),
            icon: Icons.refresh_rounded,
            label: context.tr('khatmah_start_new'),
          ),
        ] else ...[
          ClipRRect(
            borderRadius: AppRadii.pillAll,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: plan.progress(pagesRead)),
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
          const SizedBox(height: AppSpacing.sm),
          Text(
            AppLocalizations.translate(
              languageCode,
              'khatmah_progress',
              replacements: {
                'read': pagesRead.toString(),
                'total': KhatmahPlan.totalPages.toString(),
              },
            ),
            style: AppTextStyles.body(
              context,
              fontSize: 13.5,
              color: tokens.ink,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _stat(
                  context,
                  label: context.tr('today_portion'),
                  value: AppLocalizations.translate(
                    languageCode,
                    'pages_count',
                    replacements: {'count': target.toString()},
                  ),
                ),
              ),
              Expanded(
                child: _stat(
                  context,
                  label: context.tr('today_read'),
                  value: AppLocalizations.translate(
                    languageCode,
                    'pages_count',
                    replacements: {'count': todayPages.toString()},
                  ),
                ),
              ),
              Expanded(
                child: _stat(
                  context,
                  label: context.tr('days_left'),
                  value: plan.daysRemaining(today).toString(),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                ahead >= 0
                    ? Icons.trending_up_rounded
                    : Icons.trending_down_rounded,
                size: 18,
                color: ahead >= 0 ? tokens.brand : tokens.danger,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  ahead >= 0
                      ? AppLocalizations.translate(
                        languageCode,
                        'khatmah_ahead',
                        replacements: {'pages': ahead.toString()},
                      )
                      : AppLocalizations.translate(
                        languageCode,
                        'khatmah_behind',
                        replacements: {'pages': (-ahead).toString()},
                      ),
                  style: AppTextStyles.caption(context, color: tokens.inkMuted),
                ),
              ),
              AppGlassButton(
                style: AppButtonStyle.quiet,
                onPressed:
                    () => ref.read(khatmahPlanProvider.notifier).cancel(),
                label: context.tr('khatmah_cancel'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _header(BuildContext context, String title) {
    final tokens = context.tokens;
    return Row(
      children: [
        const AppIconTile(
          Icons.menu_book_rounded,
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
    );
  }

  Widget _stat(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption(
            context,
            fontSize: 11.5,
            color: tokens.inkFaint,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.display(
            context,
            fontSize: 16,
            color: tokens.ink,
          ),
        ),
      ],
    );
  }

  Future<void> _askForDays(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: '30');
    final saved = await AppDialog.show<bool>(
      context: context,
      title: context.tr('khatmah_custom'),
      content: AppTextField(
        controller: controller,
        keyboardType: TextInputType.number,
        autofocus: true,
        hintText: context.tr('khatmah_days_label'),
      ),
      actions: [
        AppDialogAction<bool>(label: context.tr('cancel'), value: false),
        AppDialogAction<bool>(
          label: context.tr('save'),
          value: true,
          isPrimary: true,
        ),
      ],
    );
    final days = int.tryParse(controller.text.trim());

    controller.dispose();
    if (saved == true && days != null && days > 0) {
      await ref.read(khatmahPlanProvider.notifier).start(days);
    }
  }
}
