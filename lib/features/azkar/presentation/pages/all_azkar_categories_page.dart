import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../data/models/azkar_models.dart';
import '../widgets/azkar_empty_state.dart';
import '../widgets/azkar_motion.dart';
import 'azkar_details_page.dart';

class AllAzkarCategoriesPage extends StatefulWidget {
  final List<AzkarCategory> categories;

  const AllAzkarCategoriesPage({super.key, required this.categories});

  @override
  State<AllAzkarCategoriesPage> createState() => _AllAzkarCategoriesPageState();
}

class _AllAzkarCategoriesPageState extends State<AllAzkarCategoriesPage> {
  final TextEditingController _searchController = TextEditingController();
  List<AzkarCategory> _filteredCategories = [];

  @override
  void initState() {
    super.initState();
    _filteredCategories = widget.categories;
  }

  void _filterCategories(BuildContext context, String query) {
    final normalized = query.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredCategories = widget.categories;
      } else {
        _filteredCategories =
            widget.categories
                .where(
                  (category) =>
                      category.nameAr.toLowerCase().contains(normalized) ||
                      category.nameEn.toLowerCase().contains(normalized),
                )
                .toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _open(AzkarCategory category) {
    if (category.azkar.isEmpty) {
      AppToast.show(context, context.tr('no_azkar_in_section'));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AzkarDetailsPage(category: category),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;

    return AppScaffold(
      title: 'azkar_categories',
      showBack: true,
      body:
          widget.categories.isEmpty
              ? AzkarEmptyState(
                message: context.tr('no_azkar_found'),
                icon: Icons.menu_book_outlined,
              )
              : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      AppSpacing.sm,
                      AppSpacing.page,
                      AppSpacing.sm,
                    ),
                    child: GlassSearchField(
                      controller: _searchController,
                      hintText: context.tr('search_zekr_hint'),
                      onChanged: (value) => _filterCategories(context, value),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page + AppSpacing.xs,
                      0,
                      AppSpacing.page + AppSpacing.xs,
                      AppSpacing.sm,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        AppLocalizations.translate(
                          language,
                          'azkar_chapters_n',
                          replacements: {
                            'n': localizeDigits(
                              context,
                              '${_filteredCategories.length}',
                            ),
                          },
                        ),
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.inkMuted,
                        ),
                      ),
                    ),
                  ),
                  // A list, not a grid: with 136 chapters, scanning titles beats
                  // scanning tiles.
                  Expanded(
                    child:
                        _filteredCategories.isEmpty
                            ? AzkarEmptyState(
                              message: context.tr('no_matching_results'),
                            )
                            : ListView.builder(
                              padding: AppScaffold.scrollPaddingOf(context),
                              itemCount: _filteredCategories.length,
                              itemBuilder: (context, index) {
                                final category = _filteredCategories[index];
                                // The chapter's place in the book, not in the
                                // search result — it stays put while filtering.
                                final number =
                                    widget.categories.indexOf(category) + 1;

                                return StaggerIn(
                                  index: index,
                                  step: 35,
                                  child: AppListRow(
                                    dense: true,
                                    badge: localizeDigits(context, '$number'),
                                    title:
                                        context.isAppRtl
                                            ? category.nameAr
                                            : (category.nameEn.isNotEmpty
                                                ? category.nameEn
                                                : category.nameAr),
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
                                    onTap: () => _open(category),
                                  ),
                                );
                              },
                            ),
                  ),
                ],
              ),
    );
  }
}
