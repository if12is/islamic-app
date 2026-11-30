import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassLargeTitleController;

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/staggered_entrance.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../domain/custom_wird.dart';
import '../providers/custom_wird_provider.dart';
import '../widgets/daily_wird_card.dart';
import '../widgets/home_progress.dart';

/// The day's wird: the one everyone gets, and the one the reader built.
///
/// It took the Settings tab's place in the bar. There were three ways to reach
/// Settings from any screen and none at all to reach the wird, which had the
/// weight of the app exactly backwards: settings are visited a handful of
/// times ever, the wird is the thing the app exists to keep.
class WirdPage extends ConsumerStatefulWidget {
  const WirdPage({super.key});

  @override
  ConsumerState<WirdPage> createState() => _WirdPageState();
}

class _WirdPageState extends ConsumerState<WirdPage> {
  final GlassLargeTitleController _title = GlassLargeTitleController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final custom = ref.watch(customWirdProvider);

    return AppScaffold(
      title: 'wird_title',
      largeTitleController: _title,
      body: Builder(
        builder: (context) {
          final padding = AppScaffold.scrollPaddingOf(context);
          return CustomScrollView(
            controller: _title.scrollController,
            slivers: [
              AppLargeTitle(text: context.tr('wird_title'), controller: _title),
              SliverPadding(
                padding: padding.copyWith(top: AppSpacing.sm),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // The shared portion first: it is the same for everyone and
                    // it is what a reader with an empty custom list still has to
                    // do today.
                    const StaggeredEntrance(child: DailyWirdCard()),
                    const SizedBox(height: AppSpacing.xl),

                    StaggeredEntrance(
                      index: 1,
                      child: SectionHeader(
                        title: context.tr('wird_mine'),
                        subtitle: context.tr('wird_mine_desc'),
                      ),
                    ),

                    if (custom.isEmpty)
                      const StaggeredEntrance(index: 2, child: _EmptyWird())
                    else ...[
                      StaggeredEntrance(
                        index: 2,
                        child: _Summary(custom: custom),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      for (var i = 0; i < custom.items.length; i++) ...[
                        StaggeredEntrance(
                          index: 3 + i,
                          step: const Duration(milliseconds: 50),
                          child: _WirdRow(item: custom.items[i]),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.history_toggle_off_rounded,
                              size: 14,
                              color: tokens.inkFaint,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                context.tr('wird_reset_note'),
                                style: AppTextStyles.caption(
                                  context,
                                  color: tokens.inkFaint,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.custom});

  final CustomWird custom;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;
    final complete =
        custom.items.isNotEmpty && custom.completedCount >= custom.items.length;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          ProgressRing(
            value: custom.progress,
            size: 52,
            stroke: 5.5,
            child:
                complete
                    ? Icon(Icons.check_rounded, size: 24, color: tokens.brand)
                    : Text(
                      localizeDigits(
                        context,
                        '${(custom.progress * 100).round()}%',
                      ),
                      style: AppTextStyles.body(
                        context,
                        fontSize: 12.5,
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
                Text(
                  localizeDigits(
                    context,
                    AppLocalizations.translate(
                      language,
                      'home_wird_mine_count',
                      replacements: {
                        'done': '${custom.completedCount}',
                        'total': '${custom.items.length}',
                      },
                    ),
                  ),
                  style: AppTextStyles.body(
                    context,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AnimatedBar(
                  value: custom.progress,
                  height: 6,
                  color: tokens.brand,
                  track: tokens.ink.withValues(
                    alpha: tokens.isDark ? 0.12 : 0.07,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WirdRow extends ConsumerWidget {
  const _WirdRow({required this.item});

  final CustomWirdItem item;

  static IconData iconFor(WirdKind kind) => switch (kind) {
    WirdKind.surah => Icons.menu_book_rounded,
    WirdKind.juz => Icons.auto_stories_rounded,
    WirdKind.hizb => Icons.bookmark_rounded,
    WirdKind.quarter => Icons.bookmarks_rounded,
    WirdKind.azkar => Icons.wb_twilight_rounded,
    WirdKind.tasbih => Icons.circle_outlined,
    WirdKind.dua => Icons.pan_tool_alt_outlined,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final custom = ref.watch(customWirdProvider);
    final done = custom.doneFor(item.id);
    final complete = custom.isComplete(item);
    final counted = item.target > 1;
    final progress = item.target <= 0 ? 0.0 : done / item.target;

    return AppCard(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      // A counted line advances by one per tap; a read line is done or not.
      onTap:
          () =>
              counted
                  ? ref.read(customWirdProvider.notifier).mark(item)
                  : ref.read(customWirdProvider.notifier).toggleComplete(item),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            ProgressRing(
              value: complete ? 1 : progress,
              size: 46,
              stroke: 4,
              child: Icon(
                complete ? Icons.check_rounded : iconFor(item.kind),
                size: 20,
                color: complete ? tokens.brand : tokens.inkMuted,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body(
                      context,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: complete ? tokens.inkMuted : tokens.ink,
                    ),
                  ),
                  if (counted) ...[
                    const SizedBox(height: 2),
                    Text(
                      localizeDigits(context, '$done / ${item.target}'),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkFaint,
                        fontSize: 12,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
            if (counted && done > 0)
              AppIconButton(
                icon: Icons.remove_rounded,
                iconSize: 20,
                flat: true,
                tooltip: context.tr('undo'),
                onPressed:
                    () => ref
                        .read(customWirdProvider.notifier)
                        .mark(item, undo: true),
              ),
            AppIconButton(
              icon: Icons.close_rounded,
              iconSize: 20,
              flat: true,
              tooltip: context.tr('remove'),
              onPressed:
                  () => ref.read(customWirdProvider.notifier).remove(item.id),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nothing added yet — and a way to add something, right here.
///
/// This used to be two sentences of prose ending in "look for 'add to your
/// daily wird'", which is an instruction, not an interface. It asked the
/// reader to go and hunt through other screens for a button whose appearance
/// they had never seen. An empty screen is the moment someone is most ready
/// to act, and the only thing missing was somewhere to press.
class _EmptyWird extends ConsumerWidget {
  const _EmptyWird();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          const AppIconTile(
            Icons.playlist_add_check_rounded,
            role: AppIconRole.feature,
            tone: AppIconTone.accent,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.tr('home_wird_mine_empty_title'),
            textAlign: TextAlign.center,
            style: AppTextStyles.display(
              context,
              fontSize: 20,
              color: tokens.ink,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.tr('wird_empty'),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              color: tokens.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          // Two peers, not a choice with a right answer.
          AppGlassButton(
            label: context.tr('home_wird_open_quran'),
            icon: Icons.menu_book_outlined,
            style: AppButtonStyle.primary,
            expand: true,
            onPressed:
                () =>
                    ref.read(mainTabIndexProvider.notifier).setIndex(_quranTab),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppGlassButton(
            label: context.tr('home_wird_open_azkar'),
            icon: Icons.wb_twilight_outlined,
            style: AppButtonStyle.glass,
            expand: true,
            onPressed:
                () =>
                    ref.read(mainTabIndexProvider.notifier).setIndex(_azkarTab),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.tr('wird_empty_how'),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(context, color: tokens.inkFaint),
          ),
        ],
      ),
    );
  }

  /// The shell's tab order, which is where the add buttons actually live.
  static const int _quranTab = 1;
  static const int _azkarTab = 2;
}
