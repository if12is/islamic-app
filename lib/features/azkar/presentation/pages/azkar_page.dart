import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/azkar_data_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../../../core/widgets/photo_card_background.dart';
import '../../../../shared/widgets/shell_header_buttons.dart';
import '../../../home/domain/custom_wird.dart';
import '../../../home/presentation/providers/ayah_provider.dart';
import '../../../home/presentation/widgets/add_to_wird_button.dart';
import '../../data/azkar_progress_store.dart';
import '../../data/models/azkar_models.dart';
import '../../data/tasbeeh_link.dart';
import '../../data/tasbeeh_store.dart';
import '../../domain/azkar_share_copy.dart';
import '../widgets/azkar_motion.dart';
import '../widgets/tasbeeh_dial.dart';
import 'all_azkar_categories_page.dart';
import 'azkar_details_page.dart';
import 'azkar_share_compose_page.dart';
import 'divine_names_page.dart';
import 'dua_library_page.dart';
import 'dua_share_library_page.dart';
import 'rizq_duas_page.dart';
import 'ruqyah_page.dart';
import 'salawat_page.dart';

class AzkarPage extends ConsumerStatefulWidget {
  const AzkarPage({super.key});

  @override
  ConsumerState<AzkarPage> createState() => _AzkarPageState();
}

class _AzkarPageState extends ConsumerState<AzkarPage> {
  final AzkarDataService _azkarDataService = AzkarDataService();
  bool _isLoading = true;
  List<AzkarCategory> _categories = [];
  AzkarProgressSnapshot? _lastAzkar;

  /// Morning before noon, evening after — whichever one is due now.
  AzkarProgressSnapshot? _nowAzkar;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final data = await _azkarDataService.loadAzkarData();
      final rawCategories = data['categories'] as List? ?? [];

      final parsedCategories =
          rawCategories.map((c) {
            final azkarList = c['azkar'] as List? ?? [];
            return AzkarCategory(
              id: c['id']?.toString() ?? '',
              nameAr: c['nameAr']?.toString() ?? '',
              nameEn: c['nameEn']?.toString() ?? '',
              azkar:
                  azkarList
                      .map(
                        (z) => ZekrItem(
                          id: (z['id'] as num?)?.toInt() ?? 0,
                          textAr: z['textAr']?.toString() ?? '',
                          textEn: z['textEn']?.toString() ?? '',
                          targetCount: (z['count'] as num?)?.toInt() ?? 1,
                          virtue: z['virtue']?.toString() ?? '',
                          reference: z['reference']?.toString() ?? '',
                        ),
                      )
                      .toList(),
            );
          }).toList();

      setState(() {
        _categories = parsedCategories;
        _isLoading = false;
      });
      await _refreshLastAzkar();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Improved category fetcher to handle remote API lists that may not use "morning" or "evening" as an exact ID
  AzkarCategory _getCategory(
    String exactId,
    String searchKeyword,
    String fallbackName,
  ) {
    try {
      return _categories.firstWhere(
        (c) => c.id == exactId || c.nameAr.contains(searchKeyword),
      );
    } catch (e) {
      // Fallback empty category specifically mapped to nothing if not found via ID or Keyword
      return AzkarCategory(
        id: exactId,
        nameAr: fallbackName,
        nameEn: '',
        azkar: [],
      );
    }
  }

  /// The wird's tasbeeh chapter, matched on its id alone. A name search for
  /// "تسبيح" finds the travel chapter first ("التكبير و التسبيح في سير السفر").
  AzkarCategory? get _wirdTasbeeh {
    for (final category in _categories) {
      if (category.id == TasbeehLink.wirdCategoryId) {
        return category;
      }
    }
    return null;
  }

  Future<void> _refreshLastAzkar() async {
    final snapshot = await AzkarProgressStore.lastOpened(
      categories: _categories,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _lastAzkar = snapshot;
    });
    await _refreshNowAzkar();
  }

  /// The set whose time it is, with today's progress on it.
  ///
  /// The app knows the hour and was not using it. Morning and evening adhkar
  /// are the daily habit this tab exists for, and both sat below the fold
  /// under a tasbeeh counter that filled the top half of the screen — so the
  /// thing wanted at a known hour every day took a scroll to find, while the
  /// thing wanted occasionally was unmissable.
  Future<void> _refreshNowAzkar() async {
    if (_categories.isEmpty) {
      return;
    }
    final beforeNoon = DateTime.now().hour < 12;
    final category =
        beforeNoon
            ? _getCategory('morning', 'صباح', context.tr('morning_azkar'))
            : _getCategory('evening', 'مساء', context.tr('evening_azkar'));

    if (category.azkar.isEmpty) {
      if (mounted) {
        setState(() => _nowAzkar = null);
      }
      return;
    }

    final snapshot = await AzkarProgressStore.progressFor(category);
    if (!mounted) {
      return;
    }
    setState(() => _nowAzkar = snapshot);
  }

  void _openShare(AzkarCategory category) {
    final period = AzkarShareCopy.fromCategory(
      id: category.id,
      nameAr: category.nameAr,
    );
    if (period == null) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AzkarShareComposePage(period: period),
      ),
    );
  }

  void _navigateToDetails(AzkarCategory category) {
    if (category.azkar.isEmpty) {
      AppToast.show(context, context.tr('no_azkar_in_section'));
      return;
    }

    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => AzkarDetailsPage(category: category),
          ),
        )
        .then((_) => _refreshLastAzkar());
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'azkar',
      leading: const ShellThemeButton(),
      actions: const [ShellProfileButton()],
      // The page scrolls under the glass header, which frosts in as it does.
      scrollUnderBar: true,
      body:
          _isLoading
              ? const Center(child: CustomLoader())
              : Builder(
                builder: (context) {
                  var step = 0;
                  Widget section(Widget child) =>
                      StaggerIn(index: step++, child: child);

                  return ListView(
                    padding: AppScaffold.scrollPaddingOf(context),
                    children: [
                      if (_nowAzkar != null)
                        section(
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.lg,
                            ),
                            child: _buildNowAzkarCard(_nowAzkar!),
                          ),
                        ),
                      section(
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                          child: SmartTasbeehWidget(wirdTasbeeh: _wirdTasbeeh),
                        ),
                      ),
                      section(
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                          child: _buildDevotionShortcuts(),
                        ),
                      ),
                      section(_buildAdhkarSectionHeader()),
                      if (_lastAzkar != null)
                        section(
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: _buildContinueAzkarCard(_lastAzkar!),
                          ),
                        ),
                      section(_buildAdhkarGrid()),
                      section(
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.lg),
                          child: _buildAyahOfTheDayCard(),
                        ),
                      ),
                    ],
                  );
                },
              ),
    );
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  /// The devotions that are neither a chapter of the Hisn nor a tasbeeh
  /// phrase, plus the two other ways into the chapters themselves.
  Widget _buildDevotionShortcuts() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _shortcut(
                icon: Icons.auto_awesome,
                label: context.tr('divine_names'),
                onTap: () => _push(const DivineNamesPage()),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _shortcut(
                icon: Icons.favorite_outline,
                label: context.tr('salawat'),
                onTap: () => _push(const SalawatPage()),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _shortcut(
                icon: Icons.menu_book_outlined,
                label: context.tr('dua_library'),
                onTap: () => _push(DuaLibraryPage(categories: _categories)),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _shortcut(
                icon: Icons.shield_outlined,
                label: context.tr('ruqyah'),
                onTap: () => RuqyahPage.open(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _shortcut(
          icon: Icons.ios_share_rounded,
          label: context.tr('dua_share_library'),
          subtitle: context.tr('dua_share_entry_desc'),
          onTap: () => _push(const DuaShareLibraryPage()),
          chevron: true,
        ),
        const SizedBox(height: AppSpacing.md),
        _shortcut(
          icon: Icons.volunteer_activism_outlined,
          label: context.tr('rizq_duas_entry'),
          subtitle: context.tr('rizq_duas_entry_desc'),
          onTap: () => _push(const RizqDuasPage()),
          chevron: true,
        ),
      ],
    );
  }

  Widget _shortcut({
    required IconData icon,
    required String label,
    String? subtitle,
    required VoidCallback onTap,
    bool chevron = false,
  }) {
    final tokens = context.tokens;

    return SpringPress(
      pressedScale: 0.97,
      child: AppCard(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              AppIconTile(icon, role: AppIconRole.row),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                        color: tokens.ink,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context),
                      ),
                  ],
                ),
              ),
              if (chevron)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: tokens.inkFaint,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdhkarSectionHeader() {
    return SectionHeader(
      title: context.tr('muslim_azkar'),
      subtitle:
          '${localizeDigits(context, '${_categories.length}')} '
          '${context.tr('category_word')}',
      trailingLabel: context.tr('view_all'),
      onTrailingTap:
          () => Navigator.of(context)
              .push(
                MaterialPageRoute<void>(
                  builder:
                      (_) => AllAzkarCategoriesPage(categories: _categories),
                ),
              )
              .then((_) => _refreshLastAzkar()),
    );
  }

  String _displayCategoryName(
    BuildContext context,
    AzkarCategory category,
    String fallbackKey,
  ) {
    if (context.isAppRtl) {
      return category.nameAr.isNotEmpty
          ? category.nameAr
          : context.tr(fallbackKey);
    }

    if (category.nameEn.isNotEmpty) {
      return category.nameEn;
    }

    if (category.nameAr.isNotEmpty) {
      return category.nameAr;
    }

    return context.tr(fallbackKey);
  }

  /// The adhkar of this half of the day, at the top, with today's count on it.
  Widget _buildNowAzkarCard(AzkarProgressSnapshot snapshot) {
    final beforeNoon = DateTime.now().hour < 12;
    final title = _displayCategoryName(
      context,
      snapshot.category,
      beforeNoon ? 'morning_azkar' : 'evening_azkar',
    );

    return SpringPress(
      pressedScale: 0.98,
      child: HeroCard(
        label: context.tr('azkar_due_now'),
        title: title,
        subtitle:
            snapshot.isComplete
                ? context.tr('azkar_session_complete')
                : localizeDigits(
                  context,
                  '${snapshot.completedCount} / ${snapshot.totalCount}',
                ),
        actionLabel:
            snapshot.isComplete
                ? null
                : context.tr(
                  snapshot.completedCount > 0
                      ? 'continue_azkar'
                      : 'azkar_start_now',
                ),
        ornament: beforeNoon ? HeroOrnament.mosque : HeroOrnament.crescent,
        photo: beforeNoon ? CardPhoto.morning : CardPhoto.dusk,
        height: 132,
        onTap: () => _navigateToDetails(snapshot.category),
      ),
    );
  }

  Widget _buildContinueAzkarCard(AzkarProgressSnapshot snapshot) {
    final category = snapshot.category;
    final title = _displayCategoryName(context, category, 'sleep_azkar');
    final progressLabel =
        snapshot.isComplete
            ? context.tr('azkar_session_complete')
            : '${context.tr('continue_azkar')} • '
                '${localizeDigits(context, '${snapshot.completedCount}/${snapshot.totalCount}')}';

    // A resumed session is a quiet row, not a second gold card: the one gold
    // block on this screen is the adhkar that are due now.
    return SpringPress(
      pressedScale: 0.98,
      child: AppCard(
        onTap: () => _navigateToDetails(category),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            const AppIconTile(
              Icons.history_rounded,
              role: AppIconRole.row,
              tone: AppIconTone.accent,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.display(
                      context,
                      fontSize: 15.5,
                      color: context.tokens.ink,
                    ),
                  ),
                  Text(
                    progressLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(context),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: context.tokens.inkFaint,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdhkarGrid() {
    final morning = _getCategory(
      'morning',
      'صباح',
      context.tr('morning_azkar'),
    );
    final prayer = _getCategory(
      'prayer',
      'صلاة',
      context.tr('after_prayer_azkar'),
    );
    final evening = _getCategory(
      'evening',
      'مساء',
      context.tr('evening_azkar'),
    );
    final sleep = _getCategory('sleep', 'نوم', context.tr('sleep_azkar'));

    Widget cell(
      AzkarCategory category,
      String titleKey,
      String subtitleKey,
      IconData icon, {
      bool shareable = false,
    }) {
      return Expanded(
        child: _buildAdhkarCard(
          title: _displayCategoryName(context, category, titleKey),
          subtitle: context.tr(subtitleKey),
          count: localizeDigits(context, '${category.azkar.length}'),
          icon: icon,
          onTap: () => _navigateToDetails(category),
          onShare: shareable ? () => _openShare(category) : null,
          category: category,
        ),
      );
    }

    // Two big ones for the two that anchor the day, two smaller for the rest.
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cell(
                morning,
                'morning_azkar',
                'morning_azkar_subtitle',
                Icons.wb_twilight,
                shareable: true,
              ),
              const SizedBox(width: AppSpacing.md),
              cell(
                evening,
                'evening_azkar',
                'evening_azkar_subtitle',
                Icons.nights_stay_outlined,
                shareable: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cell(
                prayer,
                'after_prayer_azkar',
                'after_prayer_azkar_subtitle',
                Icons.mosque_outlined,
              ),
              const SizedBox(width: AppSpacing.md),
              cell(
                sleep,
                'sleep_azkar',
                'sleep_azkar_subtitle',
                Icons.bedtime_outlined,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdhkarCard({
    required String title,
    required String subtitle,
    required String count,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onShare,
    AzkarCategory? category,
  }) {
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
                // The icon and the count sit on the same wash.
                AppIconTile(icon, role: AppIconRole.card),
                const Spacer(),
                if (onShare != null) ...[
                  AppIconButton(
                    icon: Icons.ios_share_rounded,
                    tooltip: context.tr('azkar_share_open'),
                    flat: true,
                    size: 44,
                    iconSize: 18,
                    onPressed: onShare,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                AppIconCount(count: count),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.display(context, fontSize: 15.5),
            ),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(context),
            ),
            if (category != null) ...[
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 44,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: AddToWirdButton(
                      kind: WirdKind.azkar,
                      reference: category.id.isEmpty ? title : category.id,
                      title: title,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The verse of the day, on a drawn card.
  ///
  /// It used to pull a stock photo off the network — in an app whose whole
  /// point is working offline, and behind text that then needed a shadow to
  /// stay legible. A painted card owes nothing to a CDN.
  Widget _buildAyahOfTheDayCard() {
    final ayahAsync = ref.watch(dailyAyahProvider);
    final tokens = context.tokens;

    String verseText(Map<String, dynamic>? data) {
      final text = (data?['text'] as String? ?? '').trim();
      return text.isEmpty ? context.tr('azkar_ayah_of_day_text') : text;
    }

    return AppCard(
      corners: true,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('ayah_of_the_day'),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 15,
                    color: tokens.goldInk,
                  ),
                ),
              ),
              if (ayahAsync.isLoading)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: AppProgress.circular(size: 18),
                )
              else
                AppIconButton(
                  icon: Icons.shuffle_rounded,
                  tooltip: context.tr('random_ayah'),
                  flat: true,
                  size: 44,
                  iconSize: 19,
                  onPressed:
                      () => ref.read(dailyAyahIndexProvider.notifier).shuffle(),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          AnimatedSwitcher(
            duration: AppMotion.slow,
            child: Text(
              verseText(ayahAsync.value),
              key: ValueKey(verseText(ayahAsync.value)),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: AppTextStyles.quran(context, fontSize: 21),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}

class SmartTasbeehWidget extends StatefulWidget {
  const SmartTasbeehWidget({super.key, this.onRoundsChanged, this.wirdTasbeeh});

  /// Fired when a round moves, so the daily wird can re-read it.
  final VoidCallback? onRoundsChanged;

  /// The wird's tasbeeh chapter. A phrase counted here that the wird also
  /// asks for is counted there too — see [TasbeehLink].
  final AzkarCategory? wirdTasbeeh;

  @override
  State<SmartTasbeehWidget> createState() => _SmartTasbeehWidgetState();
}

class _SmartTasbeehWidgetState extends State<SmartTasbeehWidget> {
  static const int _target = TasbeehStore.roundTarget;

  /// Kept in step with [_azkarList].
  static const int _phraseCount = 6;

  @override
  void dispose() {
    AzkarProgressStore.revision.removeListener(_onCountsChanged);
    super.dispose();
  }

  /// The wird counted a phrase this misbaha also holds; show the new round.
  void _onCountsChanged() {
    final prefs = _prefs;
    if (prefs == null || !mounted) {
      return;
    }
    setState(() {
      _tasbeehCount = TasbeehStore.roundCount(prefs, _currentZekrIndex);
    });
  }

  TasbeehMode _mode = TasbeehMode.rounds;
  int _tasbeehCount = 0;
  int _currentZekrIndex = 0;

  /// The lifetime total for the phrase on screen — the big number.
  int _phraseTotal = 0;

  /// Every phrase added together — the small number underneath.
  int _total = 0;
  int _today = 0;

  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    AzkarProgressStore.revision.addListener(_onCountsChanged);
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _prefs = prefs;
      _mode = TasbeehStore.mode(prefs);
      _total = TasbeehStore.total(prefs);
      _today = TasbeehStore.today(prefs);
      _currentZekrIndex = TasbeehStore.phraseIndex(prefs);
      _phraseTotal = TasbeehStore.totalFor(prefs, _currentZekrIndex);
      // Rounds survive leaving the screen and stepping between phrases now,
      // so read today's count back rather than starting from nothing.
      _tasbeehCount = TasbeehStore.roundCount(prefs, _currentZekrIndex);
    });
  }

  /// Counts read in the digits of the language on screen.
  static String _formatCount(BuildContext context, int value) =>
      localizeDigits(context, '$value');

  List<String> _azkarList(BuildContext context) {
    return [
      context.tr('tasbeeh_phrase_subhanallah'),
      context.tr('tasbeeh_phrase_alhamdulillah'),
      context.tr('tasbeeh_phrase_la_ilaha_illa_allah'),
      context.tr('tasbeeh_phrase_allahu_akbar'),
      context.tr('tasbeeh_phrase_astaghfirullah'),
      context.tr('tasbeeh_phrase_hawqala'),
    ];
  }

  bool get _isEndless => _mode == TasbeehMode.endless;

  Future<void> _setMode(TasbeehMode mode) async {
    HapticFeedback.selectionClick();
    setState(() => _mode = mode);

    final prefs = _prefs;
    if (prefs == null) {
      return;
    }
    await TasbeehStore.setMode(prefs, mode);
    if (!mounted) {
      return;
    }
    setState(() {
      _currentZekrIndex = TasbeehStore.phraseIndex(prefs);
      _total = TasbeehStore.total(prefs);
      _today = TasbeehStore.today(prefs);
      _phraseTotal = TasbeehStore.totalFor(prefs, _currentZekrIndex);
      _tasbeehCount = TasbeehStore.roundCount(prefs, _currentZekrIndex);
    });
  }

  Future<void> _increment(int phrasesLength) async {
    HapticFeedback.lightImpact();

    final prefs = _prefs;

    if (_isEndless) {
      // Written on every tap: a lifetime count lost to a force-quit is a
      // count nobody trusts again.
      final phrase = _currentZekrIndex;
      final next =
          prefs == null
              ? _phraseTotal + 1
              : await TasbeehStore.increment(prefs, phraseIndex: phrase);
      if (prefs != null) {
        await TasbeehLink.onMisbahaCount(prefs, phrase, widget.wirdTasbeeh);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _phraseTotal = next;
        _total++;
        _today++;
      });
      if (next % 100 == 0) {
        HapticFeedback.heavyImpact();
      }
      return;
    }

    // Rounds are per phrase and per day, and they are written down — so the
    // count is still there after stepping to the next phrase and back. A
    // phrase the wird's tasbeeh also asks for is counted there as well.
    final phrase = _currentZekrIndex;
    final next =
        prefs == null
            ? (_tasbeehCount + 1).clamp(0, _target)
            : await TasbeehStore.incrementRound(prefs, phrase);
    if (prefs != null) {
      await TasbeehLink.onMisbahaCount(prefs, phrase, widget.wirdTasbeeh);
    }
    if (!mounted) {
      return;
    }

    setState(() => _tasbeehCount = next);

    if (next >= _target) {
      HapticFeedback.heavyImpact();
    }
    widget.onRoundsChanged?.call();
  }

  Future<void> _reset() async {
    if (_isEndless) {
      await _confirmClearTotal();
      return;
    }
    HapticFeedback.mediumImpact();
    final prefs = _prefs;
    if (prefs != null) {
      await TasbeehStore.resetRounds(prefs, phraseIndex: _currentZekrIndex);
    }
    if (mounted) {
      setState(() => _tasbeehCount = 0);
      widget.onRoundsChanged?.call();
    }
  }

  /// The lifetime total only goes away on purpose, and only after saying so.
  Future<void> _confirmClearTotal() async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: context.tr('tasbeeh_endless_reset_title'),
      message: context.tr('tasbeeh_endless_reset_body'),
      confirmLabel: context.tr('reset'),
      destructive: true,
    );

    if (!confirmed) {
      return;
    }
    final prefs = _prefs;
    if (prefs != null) {
      await TasbeehStore.clearTotal(prefs, phraseCount: _phraseCount);
    }
    if (!mounted) {
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _total = 0;
      _phraseTotal = 0;
      _today = 0;
    });
  }

  Future<void> _changePhrase(int phrasesLength, int step) async {
    HapticFeedback.lightImpact();
    final next = (_currentZekrIndex + step + phrasesLength) % phrasesLength;
    final prefs = _prefs;

    // Every phrase carries its own numbers, in both modes. Stepping away used
    // to zero the round, so thirty-three of سبحان الله vanished on the way to
    // الحمد لله and back.
    setState(() {
      _currentZekrIndex = next;
      _phraseTotal = prefs == null ? 0 : TasbeehStore.totalFor(prefs, next);
      _tasbeehCount = prefs == null ? 0 : TasbeehStore.roundCount(prefs, next);
    });

    if (prefs != null) {
      await TasbeehStore.setPhraseIndex(prefs, next);
    }
  }

  /// Swiping the phrase pages through them the way a pager does: toward the
  /// reading direction's end is "next".
  void _onSwipe(DragEndDetails details, int phrasesLength) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 220) {
      return;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final forward = rtl ? velocity > 0 : velocity < 0;
    _changePhrase(phrasesLength, forward ? 1 : -1);
  }

  Widget _stepButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    return AppIconButton(
      icon: icon,
      tooltip: tooltip,
      onPressed: onTap,
      flat: true,
      size: 48,
      iconSize: 24,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final azkarList = _azkarList(context);
    final currentZekr = azkarList[_currentZekrIndex];
    final roundDone = !_isEndless && _tasbeehCount >= _target;
    final remaining = (_target - _tasbeehCount).clamp(0, _target);

    return Column(
      children: [
        // The title has a line to itself: on a phone it must not share a row
        // with both mode pills and shrink to a word.
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('smart_tasbeeh'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.display(
                  context,
                  fontSize: 19,
                  color: tokens.ink,
                ),
              ),
            ),
            // The phrase on screen can be committed to daily from here, which
            // is where someone decides they want it every day.
            AddToWirdButton(
              kind: WirdKind.tasbih,
              reference: 'phrase:$_currentZekrIndex',
              title: currentZekr,
              target: _target,
              compact: true,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        PillSelector<TasbeehMode>(
          compact: true,
          scrollable: false,
          value: _mode,
          onChanged: _setMode,
          options: [
            PillOption(
              value: TasbeehMode.rounds,
              label: context.tr('tasbeeh_mode_rounds'),
            ),
            PillOption(
              value: TasbeehMode.endless,
              label: context.tr('tasbeeh_mode_endless'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (details) => _onSwipe(details, azkarList.length),
          child: Column(
            children: [
              AnimatedSwitcher(
                duration: AppMotion.base,
                transitionBuilder:
                    (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween(begin: 0.94, end: 1.0).animate(animation),
                        child: child,
                      ),
                    ),
                child: Text(
                  currentZekr,
                  key: ValueKey(currentZekr),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.quran(
                    context,
                    fontSize: 26,
                    height: 1.6,
                    color: tokens.ink,
                  ),
                ),
              ),
              // Said where it will count, so the wird ticking over on its own
              // is not a surprise.
              if (TasbeehLink.zekrForPhrase(
                    _currentZekrIndex,
                    widget.wirdTasbeeh,
                  ) !=
                  null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.task_alt, size: 14, color: tokens.brand),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          context.tr('tasbeeh_counts_in_wird'),
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.brand,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        Row(
          children: [
            _stepButton(
              icon: Icons.chevron_left_rounded,
              tooltip: context.tr('tasbeeh_prev_phrase'),
              onTap: () => _changePhrase(azkarList.length, -1),
            ),
            Expanded(
              child: Center(
                child: TasbeehDial(
                  // A new dial for each phrase and mode, so stepping to a
                  // phrase with a bigger count is not mistaken for a tap.
                  key: ValueKey('$_mode-$_currentZekrIndex'),
                  value: _isEndless ? _phraseTotal : _tasbeehCount,
                  beads: _isEndless ? 10 : _target,
                  litBeads:
                      _isEndless ? (_phraseTotal % 100) ~/ 10 : _tasbeehCount,
                  milestone:
                      _isEndless
                          ? (previous, current) => current % 100 == 0
                          : (previous, current) =>
                              previous < _target && current >= _target,
                  onTap: () => _increment(azkarList.length),
                  semanticLabel:
                      '$currentZekr ${_formatCount(context, _isEndless ? _phraseTotal : _tasbeehCount)}',
                  centre: _dialCentre(context, tokens, remaining),
                ),
              ),
            ),
            _stepButton(
              icon: Icons.chevron_right_rounded,
              tooltip: context.tr('tasbeeh_next_phrase'),
              onTap: () => _changePhrase(azkarList.length, 1),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        _PhraseDots(count: azkarList.length, current: _currentZekrIndex),
        const SizedBox(height: AppSpacing.sm),

        if (roundDone)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              context.tr('azkar_round_complete'),
              style: AppTextStyles.display(
                context,
                fontSize: 14,
                color: tokens.goldInk,
              ),
            ),
          ),
        if (_isEndless) ...[
          Text(
            '${context.tr('tasbeeh_grand_total')}: '
            '${_formatCount(context, _total)}',
            style: AppTextStyles.caption(
              context,
              color: tokens.inkMuted,
              fontSize: 12.5,
            ),
          ),
          Text(
            '${context.tr('tasbeeh_today')}: '
            '${_formatCount(context, _today)}',
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ],
        AppGlassButton(
          label:
              _isEndless
                  ? context.tr('tasbeeh_endless_reset_title')
                  : context.tr('reset'),
          icon: _isEndless ? Icons.restart_alt_rounded : Icons.refresh_rounded,
          style: AppButtonStyle.quiet,
          onPressed: _reset,
        ),
      ],
    );
  }

  /// What sits on the jewel: rounds show the count and what is left; endless
  /// shows the phrase's lifetime total.
  Widget _dialCentre(BuildContext context, AppTokens tokens, int remaining) {
    final ink = TasbeehDial.onJewel(tokens);

    if (_isEndless) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.tr('tasbeeh_lifetime'),
              style: AppTextStyles.caption(
                context,
                color: ink.withValues(alpha: 0.78),
                fontSize: 11,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: _CountText(
                text: _formatCount(context, _phraseTotal),
                valueKey: _phraseTotal,
                colour: ink,
                size: 42,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CountText(
          text: _formatCount(context, _tasbeehCount),
          valueKey: _tasbeehCount,
          colour: ink,
          size: 50,
        ),
        const SizedBox(height: 2),
        Text(
          '${_formatCount(context, remaining)} ${context.tr('count')}',
          style: TextStyle(
            fontFamily: AppTextStyles.bodyFamily,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ink.withValues(alpha: 0.78),
          ),
        ),
      ],
    );
  }
}

/// The big number: it drops in with a little spring whenever it changes.
class _CountText extends StatelessWidget {
  const _CountText({
    required this.text,
    required this.valueKey,
    required this.colour,
    required this.size,
  });

  final String text;
  final int valueKey;
  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder:
          (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween(begin: 0.7, end: 1.0).animate(animation),
              child: child,
            ),
          ),
      child: Text(
        text,
        key: ValueKey(valueKey),
        style: TextStyle(
          fontFamily: AppTextStyles.displayFamily,
          fontSize: size,
          height: 1.05,
          fontWeight: FontWeight.w700,
          color: colour,
        ),
      ),
    );
  }
}

/// Six dots under the dial: which phrase this is, in the order they swipe.
class _PhraseDots extends StatelessWidget {
  const _PhraseDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: AppMotion.base,
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 20 : 7,
            height: 7,
            decoration: BoxDecoration(
              borderRadius: AppRadii.pillAll,
              color:
                  i == current
                      ? tokens.brand
                      : tokens.ink.withValues(alpha: 0.18),
            ),
          ),
      ],
    );
  }
}
