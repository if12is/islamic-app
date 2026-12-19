import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seasonal_theme.dart';

/// How the seasonal look is chosen.
enum SeasonalMode {
  /// Follows the Hijri calendar for everyone, and changes at the maghrib.
  auto,

  /// The user wears one theme all year, whatever the date.
  pinned,

  /// No seasonal look at all: no ornament, no banner, no opening.
  off,
}

/// The optional light cards. All off by default: a reminder is something a
/// person asks for, never something the app starts doing on its own.
enum SeasonalChip {
  shaban('seasonal_chip_shaban'),
  ashura('seasonal_chip_ashura'),
  whiteDays('seasonal_chip_white_days'),
  sixShawwal('seasonal_chip_six_shawwal'),
  friday('seasonal_chip_friday');

  const SeasonalChip(this.prefKey);
  final String prefKey;
}

/// How much ornament a season may add.
enum SeasonalIntensity { full, quiet }

/// Everything the user can choose about the seasonal look.
@immutable
class SeasonalSettings {
  const SeasonalSettings({
    this.mode = SeasonalMode.auto,
    this.pinned,
    this.guest,
    this.promptHandledFor,
    this.neverAsk = false,
    this.animate = true,
    this.intensity = SeasonalIntensity.full,
    this.chips = const {},
    this.udhiyah = false,
  });

  final SeasonalMode mode;

  /// The theme worn when [mode] is [SeasonalMode.pinned].
  final SeasonalEvent? pinned;

  /// A pinned user who said "yes, during Eid only": the real season is worn
  /// while it lasts, then [pinned] returns on its own.
  final SeasonalEvent? guest;

  /// `event:year` of the last season the user was asked about. Asked once.
  final String? promptHandledFor;

  /// "Don't ask again" in that prompt.
  final bool neverAsk;

  /// Ambient motion. Reduce-motion and solid glass quality also stop it.
  final bool animate;

  final SeasonalIntensity intensity;

  /// Which optional cards are switched on.
  final Set<SeasonalChip> chips;

  /// "I intend to sacrifice" — shows the hair-and-nails note.
  final bool udhiyah;

  bool chipOn(SeasonalChip chip) => chips.contains(chip);

  SeasonalSettings copyWith({
    SeasonalMode? mode,
    SeasonalEvent? pinned,
    bool clearPinned = false,
    SeasonalEvent? guest,
    bool clearGuest = false,
    String? promptHandledFor,
    bool? neverAsk,
    bool? animate,
    SeasonalIntensity? intensity,
    Set<SeasonalChip>? chips,
    bool? udhiyah,
  }) {
    return SeasonalSettings(
      mode: mode ?? this.mode,
      pinned: clearPinned ? null : (pinned ?? this.pinned),
      guest: clearGuest ? null : (guest ?? this.guest),
      promptHandledFor: promptHandledFor ?? this.promptHandledFor,
      neverAsk: neverAsk ?? this.neverAsk,
      animate: animate ?? this.animate,
      intensity: intensity ?? this.intensity,
      chips: chips ?? this.chips,
      udhiyah: udhiyah ?? this.udhiyah,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SeasonalSettings &&
      other.mode == mode &&
      other.pinned == pinned &&
      other.guest == guest &&
      other.promptHandledFor == promptHandledFor &&
      other.neverAsk == neverAsk &&
      other.animate == animate &&
      other.intensity == intensity &&
      setEquals(other.chips, chips) &&
      other.udhiyah == udhiyah;

  @override
  int get hashCode => Object.hash(
    mode,
    pinned,
    guest,
    promptHandledFor,
    neverAsk,
    animate,
    intensity,
    Object.hashAllUnordered(chips),
    udhiyah,
  );
}

/// What the app actually wears right now, and why.
@immutable
class SeasonalState {
  const SeasonalState({
    required this.event,
    required this.phase,
    required this.calendarEvent,
    required this.mode,
    required this.offSeason,
  });

  static const SeasonalState none = SeasonalState(
    event: SeasonalEvent.none,
    phase: SeasonalPhase.none,
    calendarEvent: SeasonalEvent.none,
    mode: SeasonalMode.auto,
    offSeason: false,
  );

  /// The theme being worn.
  final SeasonalEvent event;

  /// The calendar's phase. When [offSeason] it describes some *other* season,
  /// so day counters must not be shown (see [counters]).
  final SeasonalPhase phase;

  /// What the Hijri calendar says today, whatever is worn.
  final SeasonalEvent calendarEvent;

  final SeasonalMode mode;

  /// A pinned theme worn outside its own days: the banner shows the greeting
  /// instead of "day 12 of 30", and date-bound cards stay hidden.
  final bool offSeason;

  bool get active => event != SeasonalEvent.none;

  /// Whether the theme worn is the one the calendar is in, so day numbers and
  /// date-bound cards are true.
  bool get counters => active && !offSeason;

  /// Pinned by hand: Home shows a quiet "pinned" chip.
  bool get pinnedByUser => mode == SeasonalMode.pinned && active;

  @override
  bool operator ==(Object other) =>
      other is SeasonalState &&
      other.event == event &&
      other.phase == phase &&
      other.calendarEvent == calendarEvent &&
      other.mode == mode &&
      other.offSeason == offSeason;

  @override
  int get hashCode => Object.hash(event, phase, calendarEvent, mode, offSeason);
}

/// Storage and rules for the seasonal choice. Pure Dart over
/// [SharedPreferences], so it is tested without a widget tree.
class SeasonalSettingsStore {
  SeasonalSettingsStore._();

  static const String modeKey = 'seasonal_mode';
  static const String pinnedKey = 'seasonal_pinned';
  static const String guestKey = 'seasonal_guest';
  static const String promptKey = 'seasonal_prompt_handled';
  static const String neverAskKey = 'seasonal_never_ask';
  static const String animateKey = 'seasonal_animate';
  static const String intensityKey = 'seasonal_intensity';
  static const String udhiyahKey = 'seasonal_udhiyah';

  /// The old QA preview pref. Those users chose a theme by hand, knowingly or
  /// not: they become *pinned*.
  static const String legacyPreviewKey = 'seasonal_preview_event';

  static SeasonalEvent? _event(String? name) {
    if (name == null) {
      return null;
    }
    for (final event in SeasonalEvent.values) {
      if (event.name == name && event != SeasonalEvent.none) {
        return event;
      }
    }
    return null;
  }

  /// Reads the settings, migrating the legacy preview pref on the way.
  static SeasonalSettings read(SharedPreferences prefs) {
    final legacy = _event(prefs.getString(legacyPreviewKey));
    SeasonalMode? stored;
    final storedName = prefs.getString(modeKey);
    for (final mode in SeasonalMode.values) {
      if (mode.name == storedName) {
        stored = mode;
      }
    }

    var mode = stored ?? SeasonalMode.auto;
    var pinned = _event(prefs.getString(pinnedKey));
    if (stored == null && legacy != null) {
      mode = SeasonalMode.pinned;
      pinned = legacy;
    }
    if (mode == SeasonalMode.pinned && pinned == null) {
      mode = SeasonalMode.auto;
    }

    var intensity = SeasonalIntensity.full;
    if (prefs.getString(intensityKey) == SeasonalIntensity.quiet.name) {
      intensity = SeasonalIntensity.quiet;
    }

    return SeasonalSettings(
      mode: mode,
      pinned: pinned,
      guest: _event(prefs.getString(guestKey)),
      promptHandledFor: prefs.getString(promptKey),
      neverAsk: prefs.getBool(neverAskKey) ?? false,
      animate: prefs.getBool(animateKey) ?? true,
      intensity: intensity,
      chips: {
        for (final chip in SeasonalChip.values)
          if (prefs.getBool(chip.prefKey) ?? false) chip,
      },
      udhiyah: prefs.getBool(udhiyahKey) ?? false,
    );
  }

  /// Persists the migration once, so the legacy key is not read again.
  static Future<void> migrate(SharedPreferences prefs) async {
    if (prefs.containsKey(modeKey) || !prefs.containsKey(legacyPreviewKey)) {
      return;
    }
    final settings = read(prefs);
    await write(prefs, settings);
    await prefs.remove(legacyPreviewKey);
  }

  static Future<void> write(
    SharedPreferences prefs,
    SeasonalSettings settings,
  ) async {
    await prefs.setString(modeKey, settings.mode.name);
    await _optional(prefs, pinnedKey, settings.pinned?.name);
    await _optional(prefs, guestKey, settings.guest?.name);
    await _optional(prefs, promptKey, settings.promptHandledFor);
    await prefs.setBool(neverAskKey, settings.neverAsk);
    await prefs.setBool(animateKey, settings.animate);
    await prefs.setString(intensityKey, settings.intensity.name);
    await prefs.setBool(udhiyahKey, settings.udhiyah);
    for (final chip in SeasonalChip.values) {
      await prefs.setBool(chip.prefKey, settings.chips.contains(chip));
    }
  }

  static Future<void> _optional(
    SharedPreferences prefs,
    String key,
    String? value,
  ) async {
    if (value == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, value);
    }
  }

  /// The precedence: `Off` > guest visit > pinned > automatic > none.
  static SeasonalState resolve(
    SeasonalSettings settings,
    SeasonalResolution calendar,
  ) {
    if (settings.mode == SeasonalMode.off) {
      return SeasonalState(
        event: SeasonalEvent.none,
        phase: SeasonalPhase.none,
        calendarEvent: calendar.event,
        mode: settings.mode,
        offSeason: false,
      );
    }

    var worn = calendar.event;
    if (settings.mode == SeasonalMode.pinned && settings.pinned != null) {
      worn = settings.pinned!;
      // A guest visit lasts exactly as long as the season it was accepted for.
      if (settings.guest != null && settings.guest == calendar.event) {
        worn = settings.guest!;
      }
    }

    return SeasonalState(
      event: worn,
      phase: worn == calendar.event ? calendar.phase : SeasonalPhase.none,
      calendarEvent: calendar.event,
      mode: settings.mode,
      offSeason: worn != calendar.event,
    );
  }

  /// The key a "season started while pinned" prompt is remembered under.
  static String promptKeyFor(SeasonalResolution calendar) =>
      '${calendar.event.name}:${calendar.phase.hijriYear}';

  /// Whether the one-time prompt is due: pinned, a real season has started
  /// that is not the pinned one, and the user has neither answered for this
  /// season nor asked never to be asked.
  static bool promptDue(
    SeasonalSettings settings,
    SeasonalResolution calendar,
  ) {
    if (settings.mode != SeasonalMode.pinned ||
        settings.pinned == null ||
        settings.neverAsk) {
      return false;
    }
    if (calendar.event == SeasonalEvent.none ||
        calendar.event == settings.pinned) {
      return false;
    }
    return settings.promptHandledFor != promptKeyFor(calendar);
  }
}
