import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassMaterialize, GlassScaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/hijri_service.dart';
import '../../../../core/services/notification_router.dart';
import '../../../../core/services/notification_scheduler.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/utils/duration_words.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/arc_gauge.dart';
import '../../../../core/widgets/ayah_block.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../../../core/widgets/seasonal_banner.dart';
import '../../../../core/widgets/shortcut_grid.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/shell_header_buttons.dart';
import '../../../azkar/presentation/pages/azkar_page.dart';
import '../../../broadcasts/presentation/pages/broadcasts_page.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../settings/presentation/pages/zakat_page.dart';
import '../../../prayer_times/domain/entities/prayer_times_entity.dart';
import '../../../prayer_times/presentation/pages/hijri_calendar_page.dart';
import '../../../prayer_times/presentation/pages/prayer_times_page.dart';
import '../../../prayer_times/presentation/pages/qibla_page.dart';
import '../../../prayer_times/presentation/providers/prayer_times_providers.dart';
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
import '../providers/ayah_provider.dart';
import '../providers/daily_wird_provider.dart';
import '../widgets/daily_wird_card.dart';
import '../../../../core/widgets/app_shell_scope.dart';
import '../../../../core/widgets/now_playing_strip.dart';
import '../widgets/shell_search_sheet.dart';
import '../widgets/shell_tab_bar.dart';
import '../widgets/ramadan_card.dart';

class _PrayerSlot {
  final String id;
  final PrayerEntity prayer;
  final DateTime time;

  const _PrayerSlot({
    required this.id,
    required this.prayer,
    required this.time,
  });
}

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
      NotificationRouter.markReady();
      unawaited(_offerUpdateIfDue());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    await ref.read(appUpdateProvider.notifier).checkIfDue();
    if (!mounted) {
      return;
    }
    if (ref.read(appUpdateProvider).status == AppUpdateStatus.available) {
      await AppUpdateDialog.present(context, ref);
    }
  }

  void _onTabTapped(int index) {
    setState(() {
      _openedTabs.add(index);
    });
    ref.read(mainTabIndexProvider.notifier).setIndex(index);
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
    final tabs = <Widget>[
      _tabAt(0, _HomeDashboard(onOpenTab: _onTabTapped)),
      _tabAt(1, const QuranPage()),
      _tabAt(2, const AzkarPage()),
      _tabAt(3, const WirdPage()),
      _tabAt(4, const PrayerTimesPage()),
    ];

    final bar = ShellTabBar(
      selectedTab: selectedNavIndex,
      onSelected: _onTabTapped,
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

    return Directionality(
      textDirection: context.appTextDirection,
      child: GlassScaffold(
        // One living backdrop for every tab. The package also samples it, so
        // the bar's lens has something to bend even on the web's lighter tier.
        background: const MeshBackground(child: SizedBox.expand()),
        backgroundColor: context.tokens.ground,
        extendBody: true,
        // A soft fade behind the bar keeps its labels legible when content
        // scrolls beneath it.
        bottomEdgeFade: true,
        topEdgeFade: false,
        body: AppShellScope(
          providesBackdrop: true,
          extraBottomInset: playing ? MiniPlayer.height + AppSpacing.sm : 0,
          child: IndexedStack(index: selectedNavIndex, children: tabs),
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
    );
  }
}

// --- HOME DASHBOARD (DYNAMIC CONNECTED) ---

/// The first screen: where the day is, what is waiting, and one tap to each.
///
/// The order is deliberate. The arc answers "how long do I have?" before
/// anything else asks for attention; the rail puts the four things people open
/// daily within one thumb reach; the cards below are things you may want, in
/// the order you are likely to want them.
class _HomeDashboard extends ConsumerStatefulWidget {
  final ValueChanged<int> onOpenTab;

  const _HomeDashboard({required this.onOpenTab});

  @override
  ConsumerState<_HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends ConsumerState<_HomeDashboard> {
  Timer? _timer;
  DateTime _currentTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    // One tick a second, only while this tab is built.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _currentTime = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _canonicalPrayerId(String name) {
    final lower = name.toLowerCase();
    for (final id in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      if (lower.contains(id)) {
        return id;
      }
    }
    return '';
  }

  String _digits(BuildContext context, String input) =>
      localizeDigits(context, input);

  DateTime _parseTime(String raw) {
    try {
      final clean = toWesternDigits(raw.split(' ').first);
      final parts = clean.split(':');
      final now = DateTime.now();
      return DateTime(
        now.year,
        now.month,
        now.day,
        int.parse(parts[0]),
        int.parse(parts[1]),
      );
    } catch (_) {
      return DateTime.now();
    }
  }

  String _prayerName(BuildContext context, String name) {
    final lower = name.toLowerCase();
    for (final id in ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      if (lower.contains(id)) {
        return context.tr(id);
      }
    }
    return name;
  }

  IconData _prayerIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('fajr')) return Icons.wb_twilight_rounded;
    if (lower.contains('sunrise')) return Icons.wb_sunny_outlined;
    if (lower.contains('dhuhr')) return Icons.light_mode_rounded;
    if (lower.contains('asr')) return Icons.wb_cloudy_outlined;
    if (lower.contains('maghrib')) return Icons.nights_stay_outlined;
    if (lower.contains('isha')) return Icons.bedtime_rounded;
    return Icons.access_time_rounded;
  }

  /// The clock split from its marker, so the arc can set "٤:٣٨" large and
  /// "م" small beside it, the way a clock face does.
  (String, String) _clockParts(BuildContext context, DateTime time) {
    final suffix =
        time.hour >= 12 ? context.tr('pm_short') : context.tr('am_short');
    var hour = time.hour % 12;
    if (hour == 0) {
      hour = 12;
    }
    final minutes = time.minute.toString().padLeft(2, '0');
    return (_digits(context, '$hour:$minutes'), suffix);
  }

  String _clock(BuildContext context, DateTime time) {
    final parts = _clockParts(context, time);
    return '${parts.$1} ${parts.$2}';
  }

  /// The countdown for the arc's centre, or "it is time" at the moment itself.
  String _countdown(BuildContext context, Duration duration) {
    final words = remainingInWords(context, duration);
    return words.isEmpty ? context.tr('prayer_time_now') : words;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final locationAsync = ref.watch(currentLocationCoordinatesProvider);
    final locationLabel = ref.watch(locationLabelProvider).value ?? '';
    final selectedMethod = ref.watch(prayerMethodProvider);

    const fallback = UserCoordinates(
      latitude: 31.0345728,
      longitude: 30.4676864,
    );
    final coordinates = locationAsync.maybeWhen(
      data: (value) => value,
      orElse: () => fallback,
    );

    final method = ref
        .watch(sharedPreferencesProvider)
        .maybeWhen(
          data:
              (prefs) =>
                  prefs.getInt(AppConstants.prayerMethodKey) ?? selectedMethod,
          orElse: () => selectedMethod,
        );

    final prayerTimesAsync = ref.watch(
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
      body: prayerTimesAsync.when(
        loading: () => const Center(child: CustomLoader()),
        error:
            (error, _) =>
                _ErrorState(onRetry: () => ref.invalidate(prayerTimesProvider)),
        data: (entity) {
          final order = {
            'fajr': 0,
            'dhuhr': 1,
            'asr': 2,
            'maghrib': 3,
            'isha': 4,
          };

          final slots =
              entity.prayers
                  .map((prayer) {
                    final id = _canonicalPrayerId(prayer.name);
                    if (id.isEmpty) {
                      return null;
                    }
                    return _PrayerSlot(
                      id: id,
                      prayer: prayer,
                      time: _parseTime(prayer.time),
                    );
                  })
                  .whereType<_PrayerSlot>()
                  .toList()
                ..sort(
                  (a, b) => (order[a.id] ?? 99).compareTo(order[b.id] ?? 99),
                );

          _PrayerSlot? current;
          _PrayerSlot? next;
          DateTime? nextTime;

          for (final slot in slots) {
            if (_currentTime.isBefore(slot.time)) {
              next = slot;
              nextTime = slot.time;
              break;
            }
            current = slot;
          }
          if (current == null && slots.isNotEmpty) {
            current = slots.last;
          }
          if (next == null && slots.isNotEmpty) {
            next = slots.first;
            nextTime = slots.first.time.add(const Duration(days: 1));
          }

          // The arc runs from the prayer just gone to the one coming, so its
          // fill is literally "how much of this window is spent".
          var progress = 0.0;
          if (current != null && nextTime != null) {
            final start =
                current.time.isAfter(_currentTime)
                    ? current.time.subtract(const Duration(days: 1))
                    : current.time;
            final span = nextTime.difference(start).inSeconds;
            if (span > 0) {
              progress = _currentTime.difference(start).inSeconds / span;
            }
          }

          final until =
              nextTime == null
                  ? Duration.zero
                  : nextTime.difference(_currentTime);

          // A Builder: the padding must be read from *inside* the scaffold, where
          // the scroll-under header's height is known.
          return Builder(
            builder:
                (context) => ListView(
                  padding: AppScaffold.scrollPaddingOf(context),
                  children: [
                    Center(
                      child: ArcGauge(
                        progress: progress,
                        headline:
                            next == null ? '—' : _countdown(context, until),
                        headlineParts:
                            next == null
                                ? const []
                                : remainingParts(context, until),
                        caption:
                            next == null
                                ? null
                                : '${context.tr('until_word')} '
                                    '${_prayerName(context, next.prayer.name)}'
                                    ' · ${_clock(context, next.time)}',
                        footnote: locationLabel.isEmpty ? null : locationLabel,
                        startLabel:
                            current == null
                                ? null
                                : _prayerName(context, current.prayer.name),
                        startTime:
                            current == null
                                ? null
                                : _clock(context, current.time),
                        startIcon:
                            current == null
                                ? Icons.wb_twilight_rounded
                                : _prayerIcon(current.prayer.name),
                        endLabel:
                            next == null
                                ? null
                                : _prayerName(context, next.prayer.name),
                        endTime:
                            next == null ? null : _clock(context, next.time),
                        endIcon:
                            next == null
                                ? Icons.bedtime_rounded
                                : _prayerIcon(next.prayer.name),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    _DashboardRail(onOpenTab: widget.onOpenTab),
                    const SizedBox(height: AppSpacing.lg),

                    const _SeasonalHeader(),
                    const _LastReadHero(),
                    const RamadanCard(),
                    const DailyWirdCard(),
                    const SizedBox(height: AppSpacing.lg),

                    SectionHeader(
                      title: context.tr('prayer_times'),
                      trailingLabel: context.tr('view_all'),
                      onTrailingTap: () => widget.onOpenTab(4),
                    ),
                    ...slots.map((slot) {
                      return _PrayerRow(
                        name: _prayerName(context, slot.prayer.name),
                        time: _clock(context, slot.time),
                        icon: _prayerIcon(slot.prayer.name),
                        isCurrent: current?.id == slot.id,
                        onTap: () => widget.onOpenTab(4),
                      );
                    }),

                    const SizedBox(height: AppSpacing.lg),
                    SectionHeader(title: context.tr('ayah_of_day')),
                    const _AyahCard(),
                    const SizedBox(height: AppSpacing.lg),
                    Center(
                      child: Text(
                        _digits(context, entity.gregorianDate),
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.inkFaint,
                        ),
                      ),
                    ),
                  ],
                ),
          );
        },
      ),
    );
  }
}

/// The greeting, in the header. The place lives inside the arc, next to the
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
          badge: left > 0 ? '$left' : null,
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

/// The gold card at the top of the stack: pick up where you stopped.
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

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: HeroCard(
        label: context.tr('last_read'),
        title: languageCode == 'ar' ? surah.nameAr : surah.nameEn,
        subtitle: AppLocalizations.translate(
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
        actionLabel: context.tr('continue_reading'),
        // Every earlier place, one tap away: the khatmah someone left to look
        // a verse up is still there to go back to.
        secondaryLabel: history.length > 1 ? context.tr('history_open') : null,
        secondaryIcon: Icons.history,
        onSecondaryTap: () => ReadingHistorySheet.show(context),
        ornament: HeroOrnament.book,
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

/// One prayer in the day's list.
///
/// A name and a time, and a tap that opens the prayer tab. There used to be a
/// circle at the end of every row that ticked the prayer off — a second,
/// coarser copy of the log on the prayer screen, which records whether it was
/// prayed in the mosque, in congregation, alone or made up. The circle could
/// only say "done", saved to a store nothing else read, and looked like five
/// empty checkboxes asking to be pressed.
class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.name,
    required this.time,
    required this.icon,
    required this.isCurrent,
    required this.onTap,
  });

  final String name;
  final String time;
  final IconData icon;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return MergeSemantics(
      child: AppListRow(
        dense: true,
        selected: isCurrent,
        // The same tile as the prayer screen's list, which is the same list.
        // The two were drawn separately and had drifted into two different
        // shapes for the same row.
        leading: AppIconTile(
          icon,
          role: AppIconRole.row,
          tone: isCurrent ? AppIconTone.accent : AppIconTone.neutral,
          selected: isCurrent,
        ),
        title: name,
        meta: isCurrent ? context.tr('current_prayer') : null,
        trailing: Text(
          time,
          style: AppTextStyles.display(
            context,
            fontSize: 15,
            color: isCurrent ? tokens.ink : tokens.inkMuted,
          ),
        ),
        onTap: onTap,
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wifi_off_rounded, color: tokens.inkFaint, size: 44),
            const SizedBox(height: AppSpacing.lg),
            Text(
              context.tr('unable_load_prayer_times_connection'),
              textAlign: TextAlign.center,
              style: AppTextStyles.body(context, fontSize: 15),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(onPressed: onRetry, child: Text(context.tr('retry'))),
          ],
        ),
      ),
    );
  }
}

/// The verse of the day, as a quiet card rather than a shouting one.
class _AyahCard extends ConsumerWidget {
  const _AyahCard();

  String _cleanSurahName(String raw) =>
      raw.replaceFirst('سُورَةُ ', '').replaceFirst('سورة ', '');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ayahAsync = ref.watch(dailyAyahProvider);

    return AppCard(
      corners: true,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: ayahAsync.when(
        skipLoadingOnReload: true,
        loading:
            () => const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Center(child: CustomLoader()),
            ),
        error:
            (_, _) => Column(
              children: [
                Text(
                  context.tr('error_loading_ayah'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(context, fontSize: 14),
                ),
                GhostIconButton(
                  icon: Icons.shuffle_rounded,
                  tooltip: context.tr('random_ayah'),
                  onTap:
                      () => ref.read(dailyAyahIndexProvider.notifier).shuffle(),
                ),
              ],
            ),
        data: (ayahData) {
          final text = (ayahData['text'] as String? ?? '').trim();
          final numberInSurah = (ayahData['numberInSurah'] as int? ?? 1);
          final surahMap =
              ayahData['surah'] is Map<String, dynamic>
                  ? ayahData['surah'] as Map<String, dynamic>
                  : const <String, dynamic>{};
          final surahNameAr = _cleanSurahName(
            surahMap['name'] as String? ?? '',
          );
          final surahNameEn = surahMap['englishName'] as String? ?? '';
          final label =
              context.isAppRtl
                  ? '$surahNameAr · $numberInSurah'
                  : '$surahNameEn · $numberInSurah';

          return AyahBlock(
            numberLabel: label,
            arabic: text,
            actions: [
              GhostIconButton(
                icon: Icons.shuffle_rounded,
                tooltip: context.tr('random_ayah'),
                onTap:
                    () => ref.read(dailyAyahIndexProvider.notifier).shuffle(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Ramadan and the Eids dress the top of the dashboard.
class _SeasonalHeader extends ConsumerWidget {
  const _SeasonalHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final season = ref.watch(seasonalEventProvider);
    final override = ref.watch(seasonalOverrideProvider);
    if (season == SeasonalEvent.none) {
      return const SizedBox.shrink();
    }

    final offset = ref.watch(prayerCalculationSettingsProvider).hijriOffsetDays;
    final hijri = HijriService.fromGregorian(
      DateTime.now(),
      offsetDays: offset,
    );
    final isRamadan = HijriService.isRamadan(hijri.hMonth);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        children: [
          if (override != null) _previewStrip(context, ref),
          SeasonalBanner(
            event: season,
            hijriDay: isRamadan ? hijri.hDay : null,
          ),
        ],
      ),
    );
  }

  /// A forced season is easy to forget and would ship as a bug, so it says so
  /// on the home screen and offers the way back in the same tap.
  Widget _previewStrip(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.12),
        borderRadius: AppRadii.smAll,
      ),
      child: Row(
        children: [
          Icon(Icons.visibility_outlined, size: 15, color: tokens.danger),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              context.tr('seasonal_preview_active'),
              style: AppTextStyles.caption(context, color: tokens.danger),
            ),
          ),
          TextButton(
            onPressed:
                () => ref.read(seasonalOverrideProvider.notifier).set(null),
            child: Text(context.tr('seasonal_preview_exit')),
          ),
        ],
      ),
    );
  }
}
