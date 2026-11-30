import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../data/models/azkar_models.dart';
import '../../domain/dua_library.dart';
import '../widgets/azkar_empty_state.dart';
import '../widgets/azkar_motion.dart';
import 'azkar_details_page.dart';

/// The supplications, shelved by the situation you are in.
///
/// Same 136 chapters as the full list — this is a second way in, not a second
/// copy. Someone who knows the chapter name searches; someone who only knows
/// "I am about to travel" browses.
class DuaLibraryPage extends StatelessWidget {
  const DuaLibraryPage({super.key, required this.categories});

  final List<AzkarCategory> categories;

  static const Map<DuaTheme, IconData> _icons = {
    DuaTheme.day: Icons.wb_twilight,
    DuaTheme.prayer: Icons.mosque_outlined,
    DuaTheme.home: Icons.home_outlined,
    DuaTheme.distress: Icons.favorite_outline,
    DuaTheme.family: Icons.child_care_outlined,
    DuaTheme.illness: Icons.healing_outlined,
    DuaTheme.nature: Icons.water_drop_outlined,
    DuaTheme.travel: Icons.flight_takeoff,
    DuaTheme.hajj: Icons.location_on_outlined,
    DuaTheme.manners: Icons.groups_outlined,
    DuaTheme.remembrance: Icons.auto_awesome_outlined,
    DuaTheme.ruqyah: Icons.shield_outlined,
  };

  Map<DuaTheme, List<AzkarCategory>> get _shelves {
    final shelves = <DuaTheme, List<AzkarCategory>>{};
    for (final category in categories) {
      shelves
          .putIfAbsent(DuaLibrary.themeOf(category.id), () => [])
          .add(category);
    }
    return shelves;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final shelves = _shelves;
    final themes = [
      for (final theme in DuaTheme.values)
        if ((shelves[theme] ?? const []).isNotEmpty) theme,
    ];

    Widget tile(DuaTheme theme) {
      return Expanded(
        child: _ShelfTile(
          icon: _icons[theme] ?? Icons.auto_awesome,
          title: context.tr(theme.labelKey),
          description: context.tr(theme.descriptionKey),
          count: localizeDigits(context, '${shelves[theme]!.length}'),
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder:
                      (_) => _DuaShelfPage(
                        theme: theme,
                        categories: shelves[theme]!,
                      ),
                ),
              ),
        ),
      );
    }

    return AppScaffold(
      title: 'dua_library',
      showBack: true,
      body:
          themes.isEmpty
              ? AzkarEmptyState(
                message: context.tr('azkar_shelf_empty'),
                icon: Icons.menu_book_outlined,
              )
              : ListView(
                padding: AppScaffold.scrollPaddingOf(context),
                children: [
                  StaggerIn(
                    index: 0,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xs,
                        0,
                        AppSpacing.xs,
                        AppSpacing.lg,
                      ),
                      child: Text(
                        context.tr('dua_library_desc'),
                        style: AppTextStyles.body(
                          context,
                          fontSize: 14,
                          color: tokens.inkMuted,
                        ),
                      ),
                    ),
                  ),
                  for (var row = 0; row < themes.length; row += 2)
                    StaggerIn(
                      index: row ~/ 2 + 1,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              tile(themes[row]),
                              const SizedBox(width: AppSpacing.md),
                              if (row + 1 < themes.length)
                                tile(themes[row + 1])
                              else
                                const Spacer(),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
    );
  }
}

/// A shelf, as a tile: what it holds, how many chapters, a line on when to
/// reach for it.
class _ShelfTile extends StatelessWidget {
  const _ShelfTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return SpringPress(
      pressedScale: 0.97,
      child: AppCard(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppIconTile(icon, role: AppIconRole.card),
                const Spacer(),
                AppIconCount(count: count),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.display(
                context,
                fontSize: 15.5,
                color: tokens.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// One shelf: the chapters on it, in the book's own order.
class _DuaShelfPage extends StatelessWidget {
  const _DuaShelfPage({required this.theme, required this.categories});

  final DuaTheme theme;
  final List<AzkarCategory> categories;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final ordered = [...categories]..sort((a, b) {
      final left = DuaLibrary.chapterOf(a.id) ?? DuaLibrary.chapterCount;
      final right = DuaLibrary.chapterOf(b.id) ?? DuaLibrary.chapterCount;
      return left.compareTo(right);
    });

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.tr(theme.labelKey),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.display(context, fontSize: 18, color: tokens.ink),
      ),
      body:
          ordered.isEmpty
              ? AzkarEmptyState(
                message: context.tr('azkar_shelf_empty'),
                icon: Icons.menu_book_outlined,
              )
              : ListView.builder(
                padding: AppScaffold.scrollPaddingOf(context),
                itemCount: ordered.length,
                itemBuilder: (context, index) {
                  final category = ordered[index];
                  final chapter = DuaLibrary.chapterOf(category.id);

                  return StaggerIn(
                    index: index,
                    step: 40,
                    child: AppListRow(
                      dense: true,
                      badge:
                          chapter == null
                              ? null
                              : localizeDigits(context, '$chapter'),
                      leading:
                          chapter == null
                              ? const AppIconTile(
                                Icons.auto_awesome,
                                role: AppIconRole.row,
                              )
                              : null,
                      title:
                          context.isAppRtl || category.nameEn.isEmpty
                              ? category.nameAr
                              : category.nameEn,
                      meta:
                          '${localizeDigits(context, '${category.azkar.length}')} '
                          '${context.tr('zekr_word')}',
                      trailing: Icon(
                        context.isAppRtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        size: 22,
                        color: tokens.inkFaint,
                      ),
                      onTap:
                          category.azkar.isEmpty
                              ? null
                              : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder:
                                      (_) =>
                                          AzkarDetailsPage(category: category),
                                ),
                              ),
                    ),
                  );
                },
              ),
    );
  }
}
