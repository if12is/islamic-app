import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../domain/azkar_share_copy.dart';
import '../../domain/azkar_share_set.dart';
import '../../domain/dua_catalog.dart';
import '../../domain/share_selection.dart';
import '../providers/dua_share_providers.dart';
import '../widgets/azkar_empty_state.dart';
import '../widgets/azkar_motion.dart';
import '../widgets/dua_entry_tile.dart';
import 'azkar_share_compose_page.dart';
import 'azkar_share_page.dart';

/// The icon on each shelf of the library.
const Map<String, IconData> kDuaShelfIcons = {
  'rizq': Icons.volunteer_activism_outlined,
  'ease': Icons.spa_outlined,
  'debt': Icons.account_balance_wallet_outlined,
  'istighfar': Icons.refresh_rounded,
  'sabr': Icons.hourglass_empty_rounded,
  'shifa': Icons.healing_outlined,
  'parents': Icons.diversity_1_outlined,
  'offspring': Icons.child_care_outlined,
  'guidance': Icons.explore_outlined,
  'family': Icons.favorite_outline,
  'travel': Icons.luggage_outlined,
  'knowledge': Icons.menu_book_outlined,
  'quran_jawami': Icons.auto_stories_outlined,
  'sunnah_jawami': Icons.auto_awesome_outlined,
  'morning': Icons.wb_twilight,
  'evening': Icons.nights_stay_outlined,
};

/// Opens the single-dua share card.
void shareSingleDua(BuildContext context, DuaCatalog catalog, DuaEntry entry) {
  final shelf =
      entry.categoryIds
          .map(catalog.category)
          .whereType<DuaCategory>()
          .firstOrNull;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder:
          (_) => AzkarSharePage(
            set: AzkarShareSet(
              title: shelf?.titleAr ?? 'دعاء',
              items: [entry.toShareable()],
            ),
          ),
    ),
  );
}

/// Turns a ticked list into a card to edit: titled after the shelf of its
/// first dua, so a list of rizq duas starts out as «دعاء للرزق».
void openComposeFor(
  BuildContext context,
  DuaCatalog catalog,
  ShareSelection selection,
) {
  final first =
      catalog.resolve(selection.ids).firstOrNull?.categoryIds.firstOrNull;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder:
          (_) => AzkarShareComposePage(
            initialIds: selection.ids,
            initialTitle: catalog.category(first ?? '')?.titleAr ?? 'أدعية',
          ),
    ),
  );
}

/// Browse every shelf, tick what you want, and turn it into a card.
///
/// Two uses. Opened from the Azkar tab it is the library: tick, then "share
/// selected" builds a card. Opened with [pickFrom] from the card editor it is
/// a picker: it starts from the card's current lines and, when you are done,
/// hands the new list back.
class DuaShareLibraryPage extends ConsumerStatefulWidget {
  const DuaShareLibraryPage({super.key, this.pickFrom});

  final ShareSelection? pickFrom;

  @override
  ConsumerState<DuaShareLibraryPage> createState() =>
      _DuaShareLibraryPageState();
}

class _DuaShareLibraryPageState extends ConsumerState<DuaShareLibraryPage> {
  late final ValueNotifier<ShareSelection> _draft = ValueNotifier(
    widget.pickFrom ?? const ShareSelection.empty(),
  );
  final TextEditingController _search = TextEditingController();
  String _query = '';

  bool get _picking => widget.pickFrom != null;

  @override
  void dispose() {
    _draft.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _openCategory(DuaCategory category) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder:
            (_) => DuaCategoryPage(
              category: category,
              draft: _draft,
              picking: _picking,
            ),
      ),
    );
    if (done == true && _picking && mounted) {
      Navigator.of(context).pop(_draft.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(duaCatalogProvider);

    return AppScaffold(
      title: _picking ? 'dua_share_pick_title' : 'dua_share_library',
      showBack: true,
      body: catalogAsync.when(
        loading: () => const Center(child: CustomLoader()),
        error:
            (error, stack) => AzkarEmptyState(
              message: context.tr('dua_share_load_failed'),
              icon: Icons.menu_book_outlined,
            ),
        data: (catalog) => _buildBody(context, catalog),
      ),
    );
  }

  Widget _buildBody(BuildContext context, DuaCatalog catalog) {
    final tokens = context.tokens;
    final searching = _query.trim().isNotEmpty;
    final results = searching ? catalog.search(_query) : const <DuaEntry>[];

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.xl,
            ),
            children: [
              if (!_picking)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xs,
                    0,
                    AppSpacing.xs,
                    AppSpacing.md,
                  ),
                  child: Text(
                    context.tr('dua_share_library_desc'),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 14,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
              GlassSearchField(
                controller: _search,
                hintText: context.tr('dua_share_search'),
                flat: true,
                onChanged: (value) => setState(() => _query = value),
                onClear: () => setState(() => _query = ''),
              ),
              const SizedBox(height: AppSpacing.md),
              if (searching)
                ..._searchResults(context, catalog, results)
              else ...[
                if (!_picking) ..._myCards(context),
                _SectionLabel(context.tr('dua_share_shelves')),
                for (var i = 0; i < catalog.categories.length; i++)
                  StaggerIn(
                    index: i,
                    child: _ShelfRow(
                      category: catalog.categories[i],
                      count:
                          catalog.inCategory(catalog.categories[i].id).length,
                      onTap: () => _openCategory(catalog.categories[i]),
                    ),
                  ),
              ],
            ],
          ),
        ),
        ValueListenableBuilder<ShareSelection>(
          valueListenable: _draft,
          builder:
              (context, selection, _) => DuaSelectionBar(
                count: selection.length,
                label:
                    _picking
                        ? context.tr('dua_share_pick_done')
                        : context.tr('dua_share_continue'),
                always: _picking,
                onPressed: () {
                  if (_picking) {
                    Navigator.of(context).pop(selection);
                  } else {
                    openComposeFor(context, catalog, selection);
                  }
                },
              ),
        ),
      ],
    );
  }

  List<Widget> _searchResults(
    BuildContext context,
    DuaCatalog catalog,
    List<DuaEntry> results,
  ) {
    if (results.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: Text(
            context.tr('dua_share_no_results'),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              color: context.tokens.inkMuted,
            ),
          ),
        ),
      ];
    }
    return [
      ValueListenableBuilder<ShareSelection>(
        valueListenable: _draft,
        builder:
            (context, selection, _) => Column(
              children: [
                for (final entry in results.take(60))
                  DuaEntryTile(
                    key: ValueKey(entry.id),
                    entry: entry,
                    selected: selection.contains(entry.id),
                    onToggle: () => _draft.value = selection.toggle(entry.id),
                    onShare: () => shareSingleDua(context, catalog, entry),
                  ),
              ],
            ),
      ),
    ];
  }

  List<Widget> _myCards(BuildContext context) {
    return [
      _SectionLabel(context.tr('dua_share_my_cards')),
      for (final period in AzkarSharePeriod.values)
        _MyCardRow(
          period: period,
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AzkarShareComposePage(period: period),
                ),
              ),
        ),
      const SizedBox(height: AppSpacing.md),
    ];
  }
}

/// The shelf's page: every dua on it, tickable.
class DuaCategoryPage extends ConsumerWidget {
  const DuaCategoryPage({
    super.key,
    required this.category,
    required this.draft,
    required this.picking,
  });

  final DuaCategory category;
  final ValueNotifier<ShareSelection> draft;
  final bool picking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(duaCatalogProvider);
    final tokens = context.tokens;
    final name = context.isAppRtl ? category.nameAr : category.nameEn;

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.display(context, fontSize: 18, color: tokens.ink),
      ),
      body: catalogAsync.when(
        loading: () => const Center(child: CustomLoader()),
        error:
            (error, stack) => AzkarEmptyState(
              message: context.tr('dua_share_load_failed'),
              icon: Icons.menu_book_outlined,
            ),
        data: (catalog) {
          final entries = catalog.inCategory(category.id);
          return Column(
            children: [
              Expanded(
                child: ValueListenableBuilder<ShareSelection>(
                  valueListenable: draft,
                  builder:
                      (context, selection, _) => ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.page,
                          AppSpacing.sm,
                          AppSpacing.page,
                          AppSpacing.xl,
                        ),
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return DuaEntryTile(
                            key: ValueKey(entry.id),
                            entry: entry,
                            selected: selection.contains(entry.id),
                            onToggle:
                                () => draft.value = selection.toggle(entry.id),
                            onShare:
                                () => shareSingleDua(context, catalog, entry),
                          );
                        },
                      ),
                ),
              ),
              ValueListenableBuilder<ShareSelection>(
                valueListenable: draft,
                builder:
                    (context, selection, _) => DuaSelectionBar(
                      count: selection.length,
                      label:
                          picking
                              ? context.tr('dua_share_pick_done')
                              : context.tr('dua_share_continue'),
                      always: false,
                      onPressed: () {
                        if (picking) {
                          Navigator.of(context).pop(true);
                          return;
                        }
                        openComposeFor(context, catalog, selection);
                      },
                    ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The bar at the foot of the library: how many are ticked, and the one
/// button that takes them on.
class DuaSelectionBar extends StatelessWidget {
  const DuaSelectionBar({
    super.key,
    required this.count,
    required this.label,
    required this.onPressed,
    this.always = false,
  });

  final int count;
  final String label;
  final VoidCallback onPressed;

  /// Show even with nothing ticked (the picker's "done").
  final bool always;

  @override
  Widget build(BuildContext context) {
    if (count == 0 && !always) {
      return const SizedBox.shrink();
    }
    final tokens = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.md + bottom,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context
                  .tr('dua_share_selected_n')
                  .replaceAll('{n}', localizeDigits(context, '$count')),
              style: AppTextStyles.body(
                context,
                fontSize: 14,
                color: tokens.inkMuted,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          AppGlassButton(
            label: label,
            icon: Icons.ios_share_rounded,
            style: AppButtonStyle.primary,
            onPressed: count == 0 && !always ? null : onPressed,
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.xs,
        bottom: AppSpacing.sm,
      ),
      child: Text(
        text,
        style: AppTextStyles.caption(
          context,
          color: context.tokens.inkMuted,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ShelfRow extends StatelessWidget {
  const _ShelfRow({
    required this.category,
    required this.count,
    required this.onTap,
  });

  final DuaCategory category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final rtl = context.isAppRtl;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              AppIconTile(
                kDuaShelfIcons[category.id] ?? Icons.auto_awesome_outlined,
                role: AppIconRole.row,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      rtl ? category.nameAr : category.nameEn,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15.5,
                        color: tokens.ink,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rtl ? category.descAr : category.descEn,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                localizeDigits(context, '$count'),
                style: AppTextStyles.caption(
                  context,
                  color: tokens.inkMuted,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

/// «بطاقة أذكار الصباح» — opens the editor on the saved morning/evening card.
class _MyCardRow extends ConsumerWidget {
  const _MyCardRow({required this.period, required this.onTap});

  final AzkarSharePeriod period;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final selection = ref.watch(periodShareProvider(period));
    final customised =
        !selection.sameAs(
          ref.read(periodShareProvider(period).notifier).defaults,
        );
    final morning = period == AzkarSharePeriod.morning;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              AppIconTile(
                morning ? Icons.wb_twilight : Icons.nights_stay_outlined,
                role: AppIconRole.row,
                tone: AppIconTone.accent,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr(
                        morning
                            ? 'dua_share_morning_card'
                            : 'dua_share_evening_card',
                      ),
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15.5,
                        color: tokens.ink,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${context.tr('dua_share_n_items').replaceAll('{n}', localizeDigits(context, '${selection.length}'))}  ·  ${context.tr(customised ? 'dua_share_customised' : 'dua_share_default')}',
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}
