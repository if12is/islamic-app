import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show
        GlassBarMinimizeBehavior,
        GlassMaterialize,
        GlassScaffold,
        GlassTabBarMinimizeController;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/distribution.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/notification_router.dart';
import '../../../../core/services/notification_scheduler.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/play_update_service.dart';
import '../../../../core/services/seasonal_settings.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../../../core/widgets/seasonal_banner.dart';
import '../../../../core/widgets/shortcut_grid.dart';
import '../../../../core/widgets/staggered_entrance.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/shell_header_buttons.dart';
import '../../../azkar/presentation/pages/azkar_page.dart';
import '../../../broadcasts/presentation/pages/broadcasts_page.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../settings/presentation/pages/zakat_page.dart';
import '../../../prayer_times/presentation/pages/hijri_calendar_page.dart';
import '../../../prayer_times/presentation/pages/prayer_times_page.dart';
import '../../../prayer_times/presentation/pages/qibla_page.dart';
import '../../../prayer_times/presentation/providers/prayer_times_providers.dart';
import '../../../prayer_times/domain/entities/prayer_times_entity.dart';
import '../../../prayer_times/presentation/widgets/location_guess_banner.dart';
import '../../../prayer_times/presentation/widgets/location_picker_sheet.dart';
import '../../../quran/data/services/quran_local_service.dart';
import '../../../quran/presentation/pages/quran_page.dart';
import '../../../quran/presentation/pages/recitation_page.dart';
import '../../../quran/presentation/pages/surah_reader_page.dart';
import '../../../quran/presentation/providers/bookmarks_provider.dart';
import '../../../quran/presentation/providers/reading_history_provider.dart';
import '../../../quran/presentation/widgets/reading_history_sheet.dart';
import 'wird_page.dart';
import '../../../settings/presentation/widgets/app_update_dialog.dart';
import '../../../../shared/providers/app_update_provider.dart';
import '../providers/daily_wird_provider.dart';
import '../../../hadith/presentation/pages/hadith_library_page.dart';
import '../../../hadith/presentation/widgets/hadith_of_day_card.dart';
import '../widgets/ayah_of_day_card.dart';
import '../widgets/daily_wird_card.dart';
import '../widgets/last_read_card.dart';
import '../widgets/prayer_hero.dart';
import '../../../../core/widgets/app_shell_scope.dart';
import '../../../../core/widgets/now_playing_strip.dart';
import '../widgets/shell_search_sheet.dart';
import '../widgets/shell_tab_bar.dart';
import '../widgets/seasonal_cards.dart';
import '../widgets/seasonal_prompt.dart';

// --- MAIN PAGE (CONTROLS NAV) ---

/// The live navigator: five tabs in an [IndexedStack] under a floating glass
/// bar, with the mini-player above it while audio plays.
///
/// The shell paints the one living backdrop; every tab's `AppScaffold` stays
/// transparent over it (see `AppShellScope`).
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key, this.startupGate, this.chromeVisible});

  /// Completes when whatever covers the shell (the splash reveal, the seasonal
  /// film) is gone. Notification taps and the update prompt wait for it so
  /// nothing opens underneath an animation. `null` means "now".
  final Future<void>? startupGate;

  /// Whether the floating bar is shown. The splash holds it back and lets it
  /// materialize last, after the page itself has been revealed.
  final ValueListenable<bool>? chromeVisible;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with WidgetsBindingObserver {
  final Set<int> _openedTabs = {0};

  /// Whether nothing covers the shell any more (see [HomePage.startupGate]).
  bool _uncovered = false;

  /// Whether "leave the app?" is on screen.
  bool _askingToLeave = false;

  /// Condenses the bar (and the mini-player with it) while a page scrolls
  /// down; one controller for every tab, fed from [build]'s listener.
  final GlassTabBarMinimizeController _minimize = GlassTabBarMinimizeController(
    behavior: GlassBarMinimizeBehavior.onScrollDown,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Only now is it safe to open what a notification asked for: anything
      // pushed over the splash went when the splash was replaced — and, with
      // the shell built *under* the splash reveal, anything pushed during the
      // reveal would cover it, so the gate waits for the reveal to finish.
      final gate = widget.startupGate;
      if (gate != null) {
        await gate;
      }
      if (!mounted) {
        return;
      }
      _uncovered = true;
      NotificationRouter.markReady();
      unawaited(_offerUpdateIfDue());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minimize.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Kept alive in the background, the app is never launched again, and the
    // week it planned on the day it was opened slowly runs out.
    if (state == AppLifecycleState.resumed) {
      unawaited(NotificationScheduler.refreshIfStale());
      // Tapping a prayer alert while the app was in the background brings it
      // here rather than through a cold start, so the tap is collected here
      // too or it would open nothing.
      unawaited(NotificationService.handleEngineLaunch());
    }
  }

  Future<void> _offerUpdateIfDue() async {
    if (AppDistribution.isPlayStore) {
      await PlayUpdateService.checkIfDue(appPreferences);
      return;
    }
    await ref.read(appUpdateProvider.notifier).checkIfDue();
    if (!mounted) {
      return;
    }
    // Never a second dialog over the one asking whether to leave; the update
    // is offered again on the next launch.
    if (!_askingToLeave &&
        ref.read(appUpdateProvider).status == AppUpdateStatus.available) {
      await AppUpdateDialog.present(context, ref);
    }
  }

  void _onTabTapped(int index) {
    setState(() {
      _openedTabs.add(index);
    });
    ref.read(mainTabIndexProvider.notifier).setIndex(index);
  }

  /// The system back button or gesture, with nothing open above the shell.
  /// From another tab it goes home; from home it asks before leaving.
  Future<void> _onSystemBack() async {
    if (ref.read(mainTabIndexProvider) != 0) {
      _onTabTapped(0);
      return;
    }
    if (!_uncovered || _askingToLeave) {
      return;
    }
    _askingToLeave = true;
    final leave = await AppDialog.confirm(
      context: context,
      title: context.tr('home_exit_title'),
      confirmLabel: context.tr('home_exit_confirm'),
      cancelLabel: context.tr('home_exit_stay'),
    );
    _askingToLeave = false;
    if (leave) {
      await SystemNavigator.pop();
    }
  }

  Widget _tabAt(int index, Widget child) {
    if (!_openedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    return child;
  }

  @override
  Widget build(BuildContext context) {
    final selectedNavIndex = ref.watch(mainTabIndexProvider);
    final playing = ref.watch(nowPlayingActiveProvider);
    _openedTabs.add(selectedNavIndex);

    // A new page starts at its top, and a track that just started should be
    // seen: either way the bar comes back (whatever opened the tab — a tap, a
    // deep link, a notification).
    ref.listen<int>(mainTabIndexProvider, (_, _) => _minimize.expand());
    ref.listen<bool>(nowPlayingActiveProvider, (was, now) {
      if (now && was != true) {
        _minimize.expand();
      }
    });
    // IndexedStack keeps a hidden tab's animations running; TickerMode is what
    // stops them.
    final pages = <Widget>[
      _HomeDashboard(onOpenTab: _onTabTapped),
      const QuranPage(),
      const AzkarPage(),
      const WirdPage(),
      const PrayerTimesPage(),
    ];
    final tabs = <Widget>[
      for (final (index, page) in pages.indexed)
        TickerMode(
          enabled: index == selectedNavIndex,
          child: _tabAt(index, page),
        ),
    ];

    final bar = ShellTabBar(
      selectedTab: selectedNavIndex,
      onSelected: _onTabTapped,
      minimizeController: _minimize,
      showMiniPlayer: playing,
      searchLabel: context.tr('search'),
      onSearch: () => ShellSearchSheet.show(context),
      // Logical order: in Arabic the first sits at the right edge.
      destinations: [
        ShellDestination(
          tabIndex: 0,
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
          label: context.tr('home'),
        ),
        ShellDestination(
          tabIndex: 1,
          icon: Icons.menu_book_outlined,
          selectedIcon: Icons.menu_book_rounded,
          label: context.tr('quran'),
        ),
        ShellDestination(
          tabIndex: 2,
          // A sparkle said nothing about adhkar; a rising sun is what the
          // morning and evening portions actually are.
          icon: Icons.wb_twilight_outlined,
          selectedIcon: Icons.wb_twilight_rounded,
          label: context.tr('azkar'),
        ),
        ShellDestination(
          tabIndex: 3,
          // The wird took the Settings slot. Settings was reachable three ways
          // from every screen and the wird none, which is the weight of the
          // two exactly backwards.
          icon: Icons.task_alt_outlined,
          selectedIcon: Icons.task_alt_rounded,
          label: context.tr('nav_wird'),
          semanticLabel: context.tr('wird_title'),
        ),
        ShellDestination(
          tabIndex: 4,
          icon: Icons.mosque_outlined,
          selectedIcon: Icons.mosque_rounded,
          label: context.tr('nav_prayer'),
          semanticLabel: context.tr('prayer_times'),
        ),
      ],
    );

    // Never popped by the system directly: see [_onSystemBack].
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_onSystemBack());
        }
      },
      child: Directionality(
        textDirection: context.appTextDirection,
        child: GlassScaffold(
          // One living backdrop for every tab.
          background: const MeshBackground(child: SizedBox.expand()),
          backgroundColor: context.tokens.ground,
          // Sampling captures the wash again on every frame a glass surface
          // moves, and paints that still picture over what is behind the glass.
          enableBackgroundSampling: false,
          extendBody: true,
          // A soft fade behind the bar keeps its labels legible when content
          // scrolls beneath it.
          bottomEdgeFade: true,
          topEdgeFade: false,
          body: AppShellScope(
            providesBackdrop: true,
            extraBottomInset: playing ? MiniPlayer.height + AppSpacing.sm : 0,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                // Only the page's own vertical scroll: a carousel is horizontal
                // (the controller ignores it) and a scrollable nested inside a
                // card is depth > 0. Pushed pages (the reader…) live outside this
                // subtree, so they never reach here. Never swallow it.
                if (notification.depth == 0) {
                  _minimize.handleNotification(notification);
                }
                return false;
              },
              child: IndexedStack(index: selectedNavIndex, children: tabs),
            ),
          ),
          bottomBar:
              widget.chromeVisible == null
                  ? bar
                  : ValueListenableBuilder<bool>(
                    valueListenable: widget.chromeVisible!,
                    child: bar,
                    builder:
                        (context, visible, child) =>
                            GlassMaterialize(visible: visible, child: child!),
                  ),
        ),
      ),
    );
  }
}

// --- HOME DASHBOARD (DYNAMIC CONNECTED) ---

/// The first screen: where the day is, what is waiting, and one tap to each.
///
/// The order is deliberate. The glass hero answers "how long do I have?" before
/// anything else asks for attention; the gold card is the one thing to pick up
/// where you left off; the shortcuts put what people open daily within a thumb;
/// the cards below are what you may want, in the order you are likely to want
/// it. The page assembles top to bottom the first time it opens.
class _HomeDashboard extends ConsumerWidget {
  final ValueChanged<int> onOpenTab;

  const _HomeDashboard({required this.onOpenTab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final locationAsync = ref.watch(currentLocationCoordinatesProvider);
    final locationLabel = ref.watch(locationLabelProvider).value ?? '';
    final selectedMethod = ref.watch(prayerMethodProvider);

    // Never somebody else's city: the last place saved, or nothing until the
    // first fix arrives.
    final coordinates = locationAsync.value ?? savedUserCoordinates();

    final method = ref
        .watch(sharedPreferencesProvider)
        .maybeWhen(
          data:
              (prefs) =>
                  prefs.getInt(AppConstants.prayerMethodKey) ?? selectedMethod,
          orElse: () => selectedMethod,
        );

    final prayerTimesAsync =
        coordinates == null
            ? null
            : ref.watch(
              prayerTimesProvider(
                PrayerTimesParams(
                  latitude: coordinates.latitude,
                  longitude: coordinates.longitude,
                  method: method,
                ),
              ),
            );

    return AppScaffold(
      titleWidget: const _Greeting(),
      leading: const ShellThemeButton(),
      actions: const [ShellProfileButton()],
      // The page scrolls under the glass header, which frosts in as it does.
      scrollUnderBar: true,
      body: (prayerTimesAsync ?? const AsyncValue<PrayerTimesEntity>.loading())
          .when(
            skipLoadingOnReload: true,
            loading: () => _DashboardLoading(locating: coordinates == null),
            error:
                (error, _) => _ErrorState(
                  onRetry: () => ref.invalidate(prayerTimesProvider),
                ),
            data: (entity) {
              // A Builder: the padding must be read from *inside* the scaffold, where
              // the scroll-under header's height is known.
              return Builder(
                builder:
                    (context) => ListView(
                      padding: AppScaffold.scrollPaddingOf(context),
                      children: [
                        StaggeredEntrance(
                          index: 0,
                          child: PrayerHero(
                            prayers: entity.prayers,
                            dateLabel: prayerHijriDateLabel(
                              context,
                              now: DateTime.now(),
                              offsetDays:
                                  ref
                                      .watch(prayerCalculationSettingsProvider)
                                      .hijriOffsetDays,
                            ),
                            locationLabel: locationLabel,
                            onOpenPrayers: () => onOpenTab(4),
                            onLocationTap: () async {
                              await LocationPickerSheet.show(context);
                              ref.invalidate(prayerTimesProvider);
                            },
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        const LocationGuessBanner(),

                        const SeasonalPromptHost(),
                        const _SeasonalHeader(),
                        const StaggeredEntrance(
                          index: 1,
                          child: SeasonalCardsSection(),
                        ),
                        const StaggeredEntrance(
                          index: 1,
                          child: _LastReadHero(),
                        ),

                        _DashboardRail(onOpenTab: onOpenTab),
                        const SizedBox(height: AppSpacing.lg),

                        const StaggeredEntrance(
                          index: 4,
                          child: DailyWirdCard(),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        StaggeredEntrance(
                          index: 5,
                          child: SectionHeader(
                            title: context.tr('ayah_of_day'),
                          ),
                        ),
                        const StaggeredEntrance(
                          index: 5,
                          child: AyahOfDayCard(),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const StaggeredEntrance(
                          index: 6,
                          child: HadithOfDayCard(),
                        ),
                        if (context.isAppRtl) ...[
                          const SizedBox(height: AppSpacing.lg),
                          Center(
                            child: Text(
                              localizeDigits(context, entity.gregorianDate),
                              style: AppTextStyles.caption(
                                context,
                                color: tokens.inkFaint,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
              );
            },
          ),
    );
  }
}

/// The greeting, in the header. The place lives inside the hero, next to the
/// times it belongs to.
class _Greeting extends StatelessWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final key =
        hour < 12
            ? 'greeting_morning'
            : (hour < 18 ? 'greeting_afternoon' : 'greeting_evening');

    return Text(
      context.tr(key),
      maxLines: 1,
      textAlign: TextAlign.center,
      style: AppTextStyles.display(
        context,
        fontSize: 18,
        height: 1.2,
        color: context.tokens.ink,
      ),
    );
  }
}

/// What the page shows while the day's times are worked out: a card the size of
/// the hero, so nothing jumps when it arrives.
class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading({this.locating = false});

  /// True on a first run, before any fix: say what is being waited for and
  /// offer the way out, instead of a spinner that might never end.
  final bool locating;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder:
          (context) => ListView(
            padding: AppScaffold.scrollPaddingOf(context),
            physics: const NeverScrollableScrollPhysics(),
            children: [
              AppCard(
                padding: EdgeInsets.symmetric(vertical: locating ? 56 : 120),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Center(child: CustomLoader()),
                    if (locating) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        context.tr('location_resolving'),
                        style: AppTextStyles.caption(context),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppGlassButton(
                        label: context.tr('location_guess_pick'),
                        style: AppButtonStyle.quiet,
                        onPressed: () => LocationPickerSheet.show(context),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
    );
  }
}

/// The things people open every day, one tap away and all of them visible.
class _DashboardRail extends ConsumerWidget {
  const _DashboardRail({required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastRead = ref.watch(lastReadProvider);
    final wird = ref.watch(dailyWirdProvider).value;
    final left = wird == null ? 0 : wird.total - wird.completed;

    return ShortcutGrid(
      animate: true,
      firstIndex: 2,
      items: [
        ShortcutItem(
          icon: Icons.auto_stories_outlined,
          label: context.tr('last_read'),
          highlighted: lastRead != null,
          onTap: () {
            if (lastRead == null) {
              onOpenTab(1);
              return;
            }
            final resume = resumeForLastRead(
              lastRead,
              ref.read(readingHistoryProvider),
            );
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder:
                    (_) => SurahReaderPage(
                      surahNumber: lastRead.surahNumber,
                      initialVerse: lastRead.verseNumber,
                      historyId: resume?.historyId,
                    ),
              ),
            );
          },
        ),
        ShortcutItem(
          icon: Icons.checklist_rtl,
          label: context.tr('daily_wird'),
          badge: left > 0 ? localizeDigits(context, '$left') : null,
          highlighted: left > 0,
          onTap: () => onOpenTab(2),
        ),
        ShortcutItem(
          icon: Icons.explore_outlined,
          label: context.tr('qibla_direction'),
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const QiblaPage()),
              ),
        ),
        ShortcutItem(
          icon: Icons.radio_button_checked,
          label: context.tr('tasbeeh_counter'),
          onTap: () => onOpenTab(2),
        ),
        ShortcutItem(
          icon: Icons.mic_none,
          label: context.tr('recite_mode_identify'),
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RecitationPage.identify(),
                ),
              ),
        ),
        ShortcutItem(
          icon: Icons.calendar_month_outlined,
          label: context.tr('hijri_calendar'),
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HijriCalendarPage(),
                ),
              ),
        ),
        ShortcutItem(
          icon: Icons.local_library_outlined,
          label: context.tr('hadith_shortcut'),
          onTap: () => HadithLibraryPage.open(context),
        ),
        // These three were whole features filed as settings, behind an
        // unlabelled 36px avatar and six hundred pixels of scrolling. Zakat is
        // a calculator and the broadcasts are Quran radio; neither is a
        // preference, and nobody looking for either would think to press a
        // picture of themselves. They keep their rows in Settings for anyone
        // who learned them there, and gain a name here.
        ShortcutItem(
          icon: Icons.calculate_outlined,
          label: context.tr('zakat'),
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ZakatPage()),
              ),
        ),
        ShortcutItem(
          icon: Icons.radio_outlined,
          label: context.tr('broadcasts_radio'),
          onTap: () => BroadcastsPage.open(context),
        ),
        ShortcutItem(
          icon: Icons.settings_outlined,
          label: context.tr('settings'),
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
              ),
        ),
      ],
    );
  }
}

/// The gold card: pick up where you stopped.
class _LastReadHero extends ConsumerWidget {
  const _LastReadHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastRead = ref.watch(lastReadProvider);
    final history = ref.watch(readingHistoryProvider);
    if (lastRead == null) {
      return const SizedBox.shrink();
    }

    final surah = QuranLocalService.surahInfo(lastRead.surahNumber);
    final verse = lastRead.verseNumber.clamp(1, surah.versesCount);
    final languageCode = Localizations.localeOf(context).languageCode;
    final resume = resumeForLastRead(lastRead, history);
    final progress = surah.versesCount <= 0 ? 0.0 : verse / surah.versesCount;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: LastReadCard(
        label: context.tr('last_read'),
        title: languageCode == 'ar' ? surah.nameAr : surah.nameEn,
        position: AppLocalizations.translate(
          languageCode,
          'last_read_position',
          replacements: {
            'verse': localizeDigits(context, '$verse'),
            'total': localizeDigits(context, '${surah.versesCount}'),
            'page': localizeDigits(
              context,
              '${QuranLocalService.verse(lastRead.surahNumber, verse).page}',
            ),
          },
        ),
        progress: progress,
        progressLabel: AppLocalizations.translate(
          languageCode,
          'home_last_read_progress',
          replacements: {
            'percent': localizeDigits(context, '${(progress * 100).round()}%'),
          },
        ),
        actionLabel: context.tr('continue_reading'),
        // Every earlier place, one tap away: the khatmah someone left to look
        // a verse up is still there to go back to.
        secondaryLabel: history.length > 1 ? context.tr('history_open') : null,
        onSecondaryTap:
            history.length > 1 ? () => ReadingHistorySheet.show(context) : null,
        onTap:
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder:
                    (_) => SurahReaderPage(
                      surahNumber: lastRead.surahNumber,
                      initialVerse: verse,
                      historyId: resume?.historyId,
                    ),
              ),
            ),
      ),
    );
  }
}

/// Something went wrong and the user can do exactly one thing about it.
class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: StaggeredEntrance(
          child: AppCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppIconTile(
                  Icons.wifi_off_rounded,
                  role: AppIconRole.feature,
                  tone: AppIconTone.neutral,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  context.tr('home_error_title'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 20,
                    color: tokens.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  context.tr('unable_load_prayer_times_connection'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14,
                    color: tokens.inkMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppGlassButton(
                  label: context.tr('retry'),
                  icon: Icons.refresh_rounded,
                  style: AppButtonStyle.primary,
                  expand: true,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A season dresses the top of the dashboard: the banner, and — when the theme
/// was pinned by hand — a quiet chip that says so and unpins in one tap.
class _SeasonalHeader extends ConsumerWidget {
  const _SeasonalHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(seasonalStateProvider);
    if (!state.active) {
      return const SizedBox.shrink();
    }

    return StaggeredEntrance(
      index: 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.pinnedByUser) _pinnedChip(context, ref, state),
            SeasonalBanner(
              event: state.event,
              phase: state.phase,
              offSeason: state.offSeason,
            ),
          ],
        ),
      ),
    );
  }

  /// "Pinned: Ramadan ✕" — a theme worn by choice, never by accident.
  Widget _pinnedChip(BuildContext context, WidgetRef ref, SeasonalState state) {
    final tokens = context.tokens;
    final name = context.tr(SeasonalTheme.nameKey(state.event));

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Semantics(
          button: true,
          label: context.tr('seasonal_unpin'),
          child: GestureDetector(
            onTap:
                () => ref
                    .read(seasonalSettingsProvider.notifier)
                    .setMode(SeasonalMode.auto),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 4),
              decoration: BoxDecoration(
                color: tokens.gold.withValues(alpha: 0.18),
                borderRadius: AppRadii.pillAll,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.push_pin_rounded, size: 14, color: tokens.goldInk),
                  const SizedBox(width: 6),
                  Text(
                    context
                        .tr('seasonal_status_pinned')
                        .replaceAll('{name}', name),
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 12,
                      height: 1.4,
                      color: tokens.goldInk,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.close_rounded, size: 15, color: tokens.goldInk),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
