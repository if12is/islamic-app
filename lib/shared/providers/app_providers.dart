import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/display_service.dart';
import '../../core/theme/glass_settings.dart';
import '../../core/constants/app_constants.dart';
import '../../core/models/notification_preferences.dart';
import '../../core/services/notification_scheduler.dart';
import '../../core/services/prayer_calculation_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/prayer_settings_store.dart';
import '../../core/services/hijri_service.dart';
import '../../core/services/seasonal_intro_service.dart';
import '../../core/services/seasonal_settings.dart';
import '../../core/services/seasonal_theme.dart';
import '../../core/services/startup_sync_service.dart';
import '../../core/utils/app_logger.dart';
import '../../core/utils/input_validators.dart';

/// State notifier for theme mode management.
///
/// Manages switching between light and dark themes and persists the preference.
/// Light is the default; a stored choice of dark is kept.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final savedTheme = _globalPrefs.getString(AppConstants.themeModeKey);
    if (savedTheme == null) {
      return ThemeMode.light;
    }
    return ThemeMode.values.firstWhere(
      (mode) => mode.toString() == savedTheme,
      orElse: () => ThemeMode.light,
    );
  }

  Future<void> toggleTheme() async {
    final newTheme =
        state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    await setTheme(newTheme);
  }

  Future<void> setTheme(ThemeMode themeMode) async {
    state = themeMode;
    unawaited(DisplayService.setNightMode(dark: themeMode == ThemeMode.dark));
    await _globalPrefs.setString(
      AppConstants.themeModeKey,
      themeMode.toString(),
    );
    AppLogger.info('Theme changed to: $themeMode');
  }
}

/// Provider for SharedPreferences instance.
final sharedPreferencesProvider = FutureProvider<SharedPreferences>((
  ref,
) async {
  return await SharedPreferences.getInstance();
});

/// Provider for theme mode state management.
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

// Temporary global SharedPreferences instance for initialization
late SharedPreferences _globalPrefs;
bool _prefsReady = false;

/// Initialize global SharedPreferences for theme provider.
/// Call this in main() before running the app.
Future<void> initializeThemeProvider() async {
  _globalPrefs = await SharedPreferences.getInstance();
  _prefsReady = true;
  await GlassSettings.migrateToCurrentDefaults(_globalPrefs);
  unawaited(
    DisplayService.setRefreshRate(RefreshRateMode.read(_globalPrefs)),
  );
  unawaited(
    DisplayService.setNightMode(
      dark:
          _globalPrefs.getString(AppConstants.themeModeKey) ==
          ThemeMode.dark.toString(),
    ),
  );
}

/// The already-open preferences instance.
///
/// Lets notifiers build their initial state synchronously instead of flashing
/// defaults for a frame while an async read completes.
SharedPreferences get appPreferences => _globalPrefs;

class UserCoordinates {
  final double latitude;
  final double longitude;

  /// Where the number came from, so the screen can admit when it is guessing.
  final LocationSource source;

  /// Why there is no real fix, when [source] is [LocationSource.fallback].
  final LocationIssue? issue;

  const UserCoordinates({
    required this.latitude,
    required this.longitude,
    this.source = LocationSource.saved,
    this.issue,
  });

  bool get isGuess => source == LocationSource.fallback;
}

/// What stopped the app from finding the user — so the screen can say which
/// thing to fix instead of quietly showing another city's times.
enum LocationIssue {
  /// GPS / location services are switched off on the phone.
  servicesOff,

  /// The location permission has not been granted.
  denied,

  /// The permission was refused for good; only the system settings can undo it.
  deniedForever,

  /// Everything is on, but no position arrived in time.
  noFix,
}

/// The place stored by the last real fix or pin, or null on a first run.
///
/// What the screens use while a new fix is still being worked out. It used to
/// be a hard-coded city, so every first launch opened on somebody else's
/// prayer times.
UserCoordinates? savedUserCoordinates() {
  if (!_prefsReady) {
    return null;
  }
  final latitude = _globalPrefs.getDouble(AppConstants.userLatitudeKey);
  final longitude = _globalPrefs.getDouble(AppConstants.userLongitudeKey);
  if (latitude == null || longitude == null) {
    return null;
  }
  return UserCoordinates(latitude: latitude, longitude: longitude);
}

/// How a set of coordinates was arrived at.
enum LocationSource {
  /// A fresh fix from the device.
  gps,

  /// The last fix the OS still remembers — instant, and good enough for
  /// prayer times, which do not change over a few hundred metres.
  lastKnown,

  /// A place the user pinned by hand.
  manual,

  /// What was stored from an earlier session.
  saved,

  /// Nothing was available. The times shown are for somewhere else.
  fallback,
}

/// Damanhour. Last resort only — anyone actually seeing these numbers is
/// being shown another city's prayer times, and the screen should say so.
const UserCoordinates _fallbackCoordinates = UserCoordinates(
  latitude: 31.0345728,
  longitude: 30.4676864,
  source: LocationSource.fallback,
);

/// How many times a missing fix has been retried on its own.
int _locationRetries = 0;

/// Whether this run has already put the permission dialog in front of the user.
bool _askedForPermission = false;

/// Waits between automatic retries when everything is on but no fix arrived.
const List<Duration> _retryDelays = [
  Duration(seconds: 10),
  Duration(seconds: 30),
  Duration(minutes: 1),
  Duration(minutes: 3),
];

/// How old the OS's remembered position may be and still be used as is.
const Duration _lastKnownFreshFor = Duration(hours: 2);

/// Forget what this run has already tried. Tests only.
@visibleForTesting
void resetLocationStateForTests() {
  _locationRetries = 0;
  _askedForPermission = false;
}

/// Try again now — after the user switched GPS on, allowed the permission, or
/// simply asked.
void retryLocation(WidgetRef ref) {
  _locationRetries = 0;
  ref.invalidate(currentLocationCoordinatesProvider);
}

/// Provider for the best available user location.
///
/// Priority:
/// 1. A place the user pinned
/// 2. A recent position the OS already has — instant
/// 3. A fresh fix from the device (two attempts, the second through the plain
///    Android location manager for phones without Google Play services)
/// 4. The last place saved by an earlier fix
/// 5. Nothing at all: a labelled guess that says why, and keeps retrying
final currentLocationCoordinatesProvider = FutureProvider<UserCoordinates>((
  ref,
) async {
  final savedLatitude = _globalPrefs.getDouble(AppConstants.userLatitudeKey);
  final savedLongitude = _globalPrefs.getDouble(AppConstants.userLongitudeKey);

  final hasSaved = savedLatitude != null && savedLongitude != null;
  final savedCoordinates =
      hasSaved
          ? UserCoordinates(latitude: savedLatitude, longitude: savedLongitude)
          : null;

  // A pinned place wins over GPS until the user switches back to automatic.
  if (_globalPrefs.getBool(LocationService.manualKey) == true &&
      savedCoordinates != null) {
    return UserCoordinates(
      latitude: savedCoordinates.latitude,
      longitude: savedCoordinates.longitude,
      source: LocationSource.manual,
    );
  }

  UserCoordinates giveUp(String why, LocationIssue issue) {
    // This used to be a bare `catch (_)`, so every failure looked identical to
    // success with an old value — the app showed Damanhour forever and never
    // said why. Now the reason is logged and the caller can tell a guess from
    // a fix.
    AppLogger.warning('Location unavailable: $why');

    if (savedCoordinates != null) {
      return savedCoordinates;
    }

    // Permission and switches need the user; only a missing fix is worth
    // trying again by itself.
    if (issue == LocationIssue.noFix &&
        _locationRetries < _retryDelays.length &&
        ref.mounted) {
      final timer = Timer(_retryDelays[_locationRetries++], () {
        if (ref.mounted) {
          ref.invalidateSelf();
        }
      });
      ref.onDispose(timer.cancel);
    }

    return UserCoordinates(
      latitude: _fallbackCoordinates.latitude,
      longitude: _fallbackCoordinates.longitude,
      source: LocationSource.fallback,
      issue: issue,
    );
  }

  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return giveUp(
        'location services are switched off',
        LocationIssue.servicesOff,
      );
    }

    var permission = await Geolocator.checkPermission();
    // The welcome pages explain the location before asking for it; the dialog
    // must not land on top of them.
    final welcomed =
        _globalPrefs.getBool(AppConstants.isFirstLaunchKey) == false;
    if (permission == LocationPermission.denied &&
        welcomed &&
        !_askedForPermission) {
      // Once per run: a retry loop must not keep re-raising the dialog.
      _askedForPermission = true;
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      return giveUp('permission is $permission', LocationIssue.deniedForever);
    }
    if (permission == LocationPermission.denied) {
      return giveUp('permission is $permission', LocationIssue.denied);
    }

    // Ask the OS what it already knows before asking the hardware. A cold GPS
    // fix indoors regularly takes longer than any timeout worth waiting for,
    // and a position from the last couple of hours is more than accurate
    // enough for prayer times — which do not move over a few hundred metres.
    Position? known;
    try {
      known = await Geolocator.getLastKnownPosition();
    } catch (e) {
      AppLogger.warning('No last known position: $e');
    }

    final knownIsFresh =
        known != null &&
        DateTime.now().difference(known.timestamp).abs() < _lastKnownFreshFor;

    Position? position = knownIsFresh ? known : null;

    if (position == null) {
      position = await _freshFix();
      // A stale position still beats none: it is a real place the phone was.
      position ??= known;
    }

    if (position == null) {
      return giveUp(
        'neither a cached nor a fresh position was available',
        LocationIssue.noFix,
      );
    }

    final movedFar =
        savedCoordinates == null ||
        (savedCoordinates.latitude - position.latitude).abs() > 0.05 ||
        (savedCoordinates.longitude - position.longitude).abs() > 0.05;

    await _globalPrefs.setDouble(
      AppConstants.userLatitudeKey,
      position.latitude,
    );
    await _globalPrefs.setDouble(
      AppConstants.userLongitudeKey,
      position.longitude,
    );
    _locationRetries = 0;

    // A new city means new prayer times, so re-arm the week's reminders.
    if (movedFar) {
      unawaited(NotificationScheduler.refresh(preferences: _globalPrefs));
      // The cached place name belongs to the old coordinates.
      unawaited(LocationService.clearLabel(_globalPrefs));
    }

    return UserCoordinates(
      latitude: position.latitude,
      longitude: position.longitude,
      source: LocationSource.gps,
    );
  } catch (e) {
    return giveUp('$e', LocationIssue.noFix);
  }
});

/// Ask the hardware for a position: the normal route first, then — on Android —
/// the platform location manager, which answers on phones where the Google
/// fused provider does not (no Play services, some Chinese ROMs).
Future<Position?> _freshFix() async {
  final attempts = <LocationSettings>[
    const LocationSettings(
      accuracy: LocationAccuracy.medium,
      timeLimit: Duration(seconds: 12),
    ),
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
      AndroidSettings(
        accuracy: LocationAccuracy.low,
        forceLocationManager: true,
        timeLimit: const Duration(seconds: 12),
      ),
  ];

  for (final settings in attempts) {
    try {
      return await Geolocator.getCurrentPosition(locationSettings: settings);
    } catch (e) {
      AppLogger.warning('No fresh fix: $e');
    }
  }
  return null;
}

/// The place name for the current coordinates, resolved once and cached.
final locationLabelProvider = FutureProvider<String>((ref) async {
  final coordinates = await ref.watch(
    currentLocationCoordinatesProvider.future,
  );

  final saved = await LocationService.savedLabel(_globalPrefs);
  if (await LocationService.isManual(_globalPrefs) && saved.isNotEmpty) {
    return saved;
  }

  // Naming a guess would put another city's name next to its times as though
  // it were the user's own. Better to say nothing and let the screen say so.
  if (coordinates.isGuess) {
    return '';
  }

  return LocationService.describe(
    latitude: coordinates.latitude,
    longitude: coordinates.longitude,
    languageCode: ref.watch(localeProvider).languageCode,
    preferences: _globalPrefs,
  );
});

/// True when the user pinned a place instead of following GPS.
final locationIsManualProvider = Provider<bool>((ref) {
  ref.watch(locationLabelProvider);
  return _globalPrefs.getBool(LocationService.manualKey) ?? false;
});

/// Pin a place, or go back to automatic, and refresh everything that depends
/// on where the user is.
Future<void> applyLocationChoice(
  WidgetRef ref, {
  PlaceSuggestion? place,
}) async {
  if (place == null) {
    await LocationService.useAutomatic(_globalPrefs);
  } else {
    await LocationService.saveManual(place, preferences: _globalPrefs);
  }

  ref.invalidate(currentLocationCoordinatesProvider);
  ref.invalidate(locationLabelProvider);
  await NotificationScheduler.refresh(preferences: _globalPrefs);
}

bool _startupSyncCompleted = false;
bool _startupSyncInProgress = false;

/// Run startup cache warm-up once per app session.
Future<void> runStartupSync({bool force = false}) async {
  if (_startupSyncInProgress) {
    return;
  }

  if (_startupSyncCompleted && !force) {
    return;
  }

  _startupSyncInProgress = true;

  try {
    await StartupSyncService.warmCaches(prefs: _globalPrefs);
    _startupSyncCompleted = true;
  } catch (e) {
    AppLogger.warning('Startup sync failed: $e');
  } finally {
    _startupSyncInProgress = false;
  }
}

/// Notifier for prayer calculation method selection.
class PrayerMethodNotifier extends Notifier<int> {
  @override
  int build() {
    return _globalPrefs.getInt(AppConstants.prayerMethodKey) ?? 3;
  }

  Future<void> setMethod(int method) async {
    state = method;
    await _globalPrefs.setInt(AppConstants.prayerMethodKey, method);
    AppLogger.info('Prayer method changed to: $method');

    // Prayer times just moved, so the queued reminders are stale.
    await NotificationScheduler.refresh(preferences: _globalPrefs);
  }
}

final prayerMethodProvider = NotifierProvider<PrayerMethodNotifier, int>(
  PrayerMethodNotifier.new,
);

/// Madhab, manual per-prayer offsets, high-latitude rule, and the Hijri
/// correction. Any change re-arms the notification schedule, because the
/// prayer times it was built from have just moved.
class PrayerCalculationSettingsNotifier
    extends Notifier<PrayerCalculationSettings> {
  @override
  PrayerCalculationSettings build() => PrayerSettingsStore.read(_globalPrefs);

  Future<void> update(PrayerCalculationSettings next) async {
    state = next;
    await PrayerSettingsStore.write(_globalPrefs, next);
    await NotificationScheduler.refresh(preferences: _globalPrefs);
    AppLogger.info('Prayer calculation settings updated');
  }

  Future<void> setHanafiAsr(bool value) =>
      update(state.copyWith(hanafiAsr: value));

  Future<void> setHighLatitudeRule(HighLatitudeRule rule) =>
      update(state.copyWith(highLatitudeRule: rule));

  Future<void> setHijriOffset(int days) =>
      update(state.copyWith(hijriOffsetDays: days));

  Future<void> setOffset(String prayerId, int minutes) {
    final offsets = Map<String, int>.from(state.minuteAdjustments);
    if (minutes == 0) {
      offsets.remove(prayerId);
    } else {
      offsets[prayerId] = minutes;
    }
    return update(state.copyWith(minuteAdjustments: offsets));
  }

  Future<void> resetOffsets() =>
      update(state.copyWith(minuteAdjustments: const {}));
}

/// How the user chose the seasonal look (Settings → Seasonal look).
///
/// Automatic by default; the old preview pref migrates to "pinned" the first
/// time this is read.
class SeasonalSettingsNotifier extends Notifier<SeasonalSettings> {
  @override
  SeasonalSettings build() {
    unawaited(SeasonalSettingsStore.migrate(_globalPrefs));
    return SeasonalSettingsStore.read(_globalPrefs);
  }

  Future<void> _save(SeasonalSettings next) async {
    state = next;
    await SeasonalSettingsStore.write(_globalPrefs, next);
  }

  Future<void> setMode(SeasonalMode mode) {
    // Choosing "pinned" with nothing pinned yet pins what is worn now, or
    // Ramadan, so the segment is never an empty promise.
    var pinned = state.pinned;
    if (mode == SeasonalMode.pinned && pinned == null) {
      final worn = ref.read(seasonalStateProvider).event;
      pinned = worn == SeasonalEvent.none ? SeasonalEvent.ramadan : worn;
    }
    return _save(state.copyWith(mode: mode, pinned: pinned, clearGuest: true));
  }

  Future<void> pin(SeasonalEvent event) => _save(
    state.copyWith(mode: SeasonalMode.pinned, pinned: event, clearGuest: true),
  );

  /// The prompt's answer. [guest] true wears the real season until it ends.
  Future<void> answerPrompt({
    required SeasonalResolution calendar,
    required bool guest,
    required bool neverAsk,
  }) => _save(
    state.copyWith(
      guest: guest ? calendar.event : null,
      clearGuest: !guest,
      promptHandledFor: SeasonalSettingsStore.promptKeyFor(calendar),
      neverAsk: neverAsk,
    ),
  );

  Future<void> setAnimate(bool value) => _save(state.copyWith(animate: value));

  Future<void> setIntensity(SeasonalIntensity value) =>
      _save(state.copyWith(intensity: value));

  Future<void> setUdhiyah(bool value) => _save(state.copyWith(udhiyah: value));

  Future<void> setChip(SeasonalChip chip, bool on) {
    final next = {...state.chips};
    if (on) {
      next.add(chip);
    } else {
      next.remove(chip);
    }
    return _save(state.copyWith(chips: next));
  }
}

final seasonalSettingsProvider =
    NotifierProvider<SeasonalSettingsNotifier, SeasonalSettings>(
      SeasonalSettingsNotifier.new,
    );

/// The moment the seasons are resolved for. Overridden by tests and by the
/// web harness to look at any date; production reads the real clock.
final seasonalNowProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// A once-a-minute tick, so a season turns over at the maghrib without the
/// app being reopened. Dependents only rebuild when the *result* changes.
class _SeasonalClock extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    final now = ref.watch(seasonalNowProvider);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      state = now();
    });
    ref.onDispose(() => _timer?.cancel());
    return now();
  }
}

final _seasonalClockProvider = NotifierProvider<_SeasonalClock, DateTime>(
  _SeasonalClock.new,
);

/// The handful of local times the seasonal cards need: the night's limits for
/// the last third, sunrise for the approximate Eid prayer, maghrib for iftar.
class SeasonalDayTimes {
  const SeasonalDayTimes({
    required this.fajr,
    required this.sunrise,
    required this.maghrib,
    required this.nextFajr,
    required this.previousMaghrib,
  });

  final DateTime fajr;
  final DateTime sunrise;
  final DateTime maghrib;

  /// Tomorrow's fajr, where tonight ends.
  final DateTime nextFajr;

  /// Yesterday's maghrib, where the night that began last evening started.
  final DateTime previousMaghrib;

  /// Start of the last third of the night [now] is in: the night runs from the
  /// maghrib to the next fajr.
  DateTime lastThirdStart(DateTime now) {
    final begins = now.isBefore(fajr) ? previousMaghrib : maghrib;
    final ends = now.isBefore(fajr) ? fajr : nextFajr;
    return begins.add(
      Duration(microseconds: (ends.difference(begins).inMicroseconds * 2) ~/ 3),
    );
  }
}

/// Today's prayer times at the user's place, or null before any location is
/// known (the resolver then falls back to 18:00 for the maghrib).
final seasonalDayTimesProvider = Provider<SeasonalDayTimes?>((ref) {
  final now = ref.watch(_seasonalClockProvider);
  final coordinates =
      ref.watch(currentLocationCoordinatesProvider).value ??
      savedUserCoordinates();
  if (coordinates == null) {
    return null;
  }
  final settings = ref.watch(prayerCalculationSettingsProvider);
  final method = ref.watch(prayerMethodProvider);
  try {
    ComputedPrayerDay day(int offset) => PrayerCalculationService.computeDay(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
      method: method,
      date: DateTime(now.year, now.month, now.day + offset),
      settings: settings,
    );
    final today = day(0);
    return SeasonalDayTimes(
      fajr: today.timeOf(PrayerIds.fajr)!,
      sunrise: today.timeOf(PrayerIds.sunrise)!,
      maghrib: today.timeOf(PrayerIds.maghrib)!,
      nextFajr: day(1).timeOf(PrayerIds.fajr)!,
      previousMaghrib: day(-1).timeOf(PrayerIds.maghrib)!,
    );
  } catch (e) {
    AppLogger.warning('Seasonal prayer times unavailable: $e');
    return null;
  }
});

/// Today's maghrib, which is where the Hijri day turns over.
final seasonalMaghribProvider = Provider<DateTime?>(
  (ref) => ref.watch(seasonalDayTimesProvider.select((t) => t?.maghrib)),
);

/// What the Hijri calendar says, rolled over at the maghrib.
final seasonalCalendarProvider = Provider<SeasonalResolution>((ref) {
  final now = ref.watch(_seasonalClockProvider);
  final maghrib = ref.watch(seasonalMaghribProvider);
  final offset = ref.watch(
    prayerCalculationSettingsProvider.select((s) => s.hijriOffsetDays),
  );
  return SeasonalResolver.resolve(
    now: now,
    maghrib: maghrib,
    offsetDays: offset,
  );
});

/// Today's Hijri date as the seasons read it (after the maghrib, tomorrow's).
final seasonalHijriDateProvider = Provider<({int year, int month, int day})>((
  ref,
) {
  final now = ref.watch(_seasonalClockProvider);
  final maghrib = ref.watch(seasonalMaghribProvider);
  final offset = ref.watch(
    prayerCalculationSettingsProvider.select((s) => s.hijriOffsetDays),
  );
  final hijri = HijriService.fromGregorian(
    SeasonalResolver.effectiveDay(now, maghrib: maghrib),
    offsetDays: offset,
  );
  return (year: hijri.hYear, month: hijri.hMonth, day: hijri.hDay);
});

/// The moment the seasons are being resolved for (the real clock in the app).
final seasonalMomentProvider = Provider<DateTime>(
  (ref) => ref.watch(_seasonalClockProvider),
);

/// What the app wears: the calendar, the user's choice, and the precedence
/// between them (off > guest visit > pinned > automatic).
final seasonalStateProvider = Provider<SeasonalState>((ref) {
  final settings = ref.watch(seasonalSettingsProvider);
  final calendar = ref.watch(seasonalCalendarProvider);
  return SeasonalSettingsStore.resolve(settings, calendar);
});

/// Which season the app should dress for.
final seasonalEventProvider = Provider<SeasonalEvent>(
  (ref) => ref.watch(seasonalStateProvider.select((s) => s.event)),
);

final prayerCalculationSettingsProvider = NotifierProvider<
  PrayerCalculationSettingsNotifier,
  PrayerCalculationSettings
>(PrayerCalculationSettingsNotifier.new);

/// Single source of truth for every reminder the app schedules.
///
/// Any change persists immediately and reschedules the next seven days, so
/// what the user sees in the notification centre is always what the platform
/// will actually deliver.
class NotificationPreferencesNotifier
    extends Notifier<NotificationPreferences> {
  @override
  NotificationPreferences build() {
    return NotificationScheduler.readPreferences(_globalPrefs);
  }

  Future<ScheduleResult> update(NotificationPreferences next) async {
    state = next;
    await NotificationScheduler.savePreferences(_globalPrefs, next);
    final result = await NotificationScheduler.refresh(
      preferences: _globalPrefs,
      overrides: next,
    );
    AppLogger.info('Notification settings saved (${result.scheduled} queued)');
    return result;
  }

  Future<ScheduleResult> setMasterEnabled(bool enabled) =>
      update(state.copyWith(masterEnabled: enabled));

  Future<ScheduleResult> setPrayerMode(String prayerId, PrayerAlertMode mode) {
    final modes = Map<String, PrayerAlertMode>.from(state.prayerModes);
    modes[prayerId] = mode;
    return update(state.copyWith(prayerModes: modes));
  }

  /// Quick on/off used by the compact settings card.
  Future<ScheduleResult> togglePrayer(String prayerId) {
    final current = state.modeFor(prayerId);
    return setPrayerMode(
      prayerId,
      current.isEnabled ? PrayerAlertMode.off : state.modeWhenTurnedOn(prayerId),
    );
  }

  Future<ScheduleResult> setAllPrayers(PrayerAlertMode mode) {
    return update(
      state.copyWith(
        prayerModes: {for (final id in PrayerIds.obligatory) id: mode},
      ),
    );
  }

  /// Re-run scheduling without changing anything (location or method changed).
  Future<ScheduleResult> reschedule() {
    return NotificationScheduler.refresh(
      preferences: _globalPrefs,
      overrides: state,
    );
  }
}

final notificationPreferencesProvider =
    NotifierProvider<NotificationPreferencesNotifier, NotificationPreferences>(
      NotificationPreferencesNotifier.new,
    );

/// Convenience view of the master switch for simple widgets.
final notificationsEnabledProvider = Provider<bool>((ref) {
  return ref.watch(notificationPreferencesProvider).masterEnabled;
});

/// The seasonal opening switch, so a greeting can be turned off for good.
class SeasonalIntroNotifier extends Notifier<bool> {
  @override
  bool build() => SeasonalIntroService.isEnabled(_globalPrefs);

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    await SeasonalIntroService.setEnabled(_globalPrefs, enabled);
  }
}

final seasonalIntroEnabledProvider =
    NotifierProvider<SeasonalIntroNotifier, bool>(SeasonalIntroNotifier.new);

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    final code = _globalPrefs.getString(AppConstants.localeKey);
    if (code == 'ar' || code == 'en') {
      return Locale(code!);
    }
    return const Locale('ar');
  }

  Future<void> setLocale(String languageCode) async {
    if (languageCode != 'ar' && languageCode != 'en') {
      return;
    }

    state = Locale(languageCode);
    await _globalPrefs.setString(AppConstants.localeKey, languageCode);
    AppLogger.info('Locale changed to: $languageCode');
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

class FirstLaunchNotifier extends Notifier<bool> {
  @override
  bool build() {
    return !_hasCompletedOnboarding();
  }

  static bool _hasCompletedOnboarding() {
    return _globalPrefs.getBool(AppConstants.isFirstLaunchKey) == false;
  }

  /// Source of truth from disk — not in-memory state.
  bool get shouldShowOnboarding => !_hasCompletedOnboarding();

  Future<void> completeOnboarding() async {
    await _globalPrefs.setBool(AppConstants.isFirstLaunchKey, false);
    state = false;
    AppLogger.info('Onboarding completed and saved');
  }
}

final firstLaunchProvider = NotifierProvider<FirstLaunchNotifier, bool>(
  FirstLaunchNotifier.new,
);

class MainTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  /// Tabs: 0 home · 1 Quran · 2 azkar · 3 settings · 4 prayer times.
  void setIndex(int index) {
    if (index < 0 || index > 4) {
      return;
    }
    state = index;
  }

  void openHome() => setIndex(0);

  /// Tab 3 is the wird, not Settings — Settings is pushed as a page now, so
  /// there is no tab index to jump to.
  void openWird() => setIndex(3);
}

final mainTabIndexProvider = NotifierProvider<MainTabNotifier, int>(
  MainTabNotifier.new,
);

class UserProfile {
  final String name;
  final String location;

  const UserProfile({required this.name, required this.location});
}

class UserProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() {
    return UserProfile(
      name: _globalPrefs.getString(AppConstants.userNameKey) ?? '',
      location: _globalPrefs.getString(AppConstants.userCityKey) ?? '',
    );
  }

  Future<void> update({required String name, required String location}) async {
    final sanitizedName = InputValidators.sanitizeDisplayName(name);
    final sanitizedLocation = InputValidators.sanitizeLocationLabel(location);
    state = UserProfile(name: sanitizedName, location: sanitizedLocation);
    await _globalPrefs.setString(AppConstants.userNameKey, sanitizedName);
    await _globalPrefs.setString(AppConstants.userCityKey, sanitizedLocation);
    AppLogger.info('Profile updated');
  }

  Future<void> clear() async {
    state = const UserProfile(name: '', location: '');
    await _globalPrefs.remove(AppConstants.userNameKey);
    await _globalPrefs.remove(AppConstants.userCityKey);
  }
}

final userProfileProvider = NotifierProvider<UserProfileNotifier, UserProfile>(
  UserProfileNotifier.new,
);
