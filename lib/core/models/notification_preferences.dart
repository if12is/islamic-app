import 'dart:convert';

import '../services/prayer_calculation_service.dart';
import 'adhan_sound.dart';
import '../utils/input_validators.dart';

/// How a single prayer announces itself.
enum PrayerAlertMode {
  /// No notification at all for this prayer.
  off,

  /// Shows up in the shade, makes no sound and does not vibrate.
  silent,

  /// Vibration only.
  vibrate,

  /// Standard notification sound.
  notification,

  /// Full adhan: maximum importance, long vibration, adhan sound when the
  /// `res/raw/adhan` sound file is bundled.
  adhan,
}

extension PrayerAlertModeX on PrayerAlertMode {
  String get storageId => name;

  bool get isEnabled => this != PrayerAlertMode.off;

  bool get playsSound =>
      this == PrayerAlertMode.notification || this == PrayerAlertMode.adhan;

  static PrayerAlertMode fromStorage(Object? value) {
    if (value is bool) {
      // Migration from the old boolean per-prayer switches.
      return value ? PrayerAlertMode.adhan : PrayerAlertMode.off;
    }
    return PrayerAlertMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => PrayerAlertMode.adhan,
    );
  }
}

/// Everything the scheduler needs to know, in one persisted object.
///
/// Stored as JSON under a single preferences key so adding a new reminder type
/// never means adding another loose key.
class NotificationPreferences {
  const NotificationPreferences({
    this.masterEnabled = false,
    this.prayerModes = const {},
    this.preAdhanMinutes = 0,
    this.iqamaMinutes = 0,
    this.morningAzkarEnabled = false,
    this.morningAzkarOffsetMinutes = 30,
    this.eveningAzkarEnabled = false,
    this.eveningAzkarOffsetMinutes = 30,
    this.rizqDuasEnabled = false,
    this.rizqDuasHour = 7,
    this.dailyAyahEnabled = false,
    this.dailyAyahHour = 9,
    this.dailyAyahMinute = 0,
    this.wirdEnabled = false,
    this.wirdHour = 20,
    this.wirdMinute = 0,
    this.wirdAdaptive = false,
    this.quietHoursEnabled = false,
    this.quietStartHour = 23,
    this.quietEndHour = 6,
    this.adhanSound = AdhanSoundSelection.system,
    this.fajrAdhanSound,
    this.islamicEventsEnabled = false,
    this.kahfRemindersEnabled = true,
    this.fridaySalawatEnabled = true,
    this.fastingRemindersEnabled = false,
    this.surahRemindersEnabled = false,
    this.surahReminderHour = 20,
    this.prayerLogRemindersEnabled = true,
    this.prayerLogDelayMinutes = 30,
    this.prayerLogFollowUps = 2,
    this.ongoingNextPrayer = false,
    this.flipToStopAdhan = true,
  });

  /// Android: the next prayer and a countdown, held in the status bar. Also
  /// what keeps a vendor battery manager from force-stopping the app and
  /// with it every alarm. Off unless chosen: it is a notification that stays.
  final bool ongoingNextPrayer;

  /// Android: turning the phone face down stops the adhan. The native player
  /// reads this from storage by name, with no Flutter engine running.
  final bool flipToStopAdhan;

  /// Master switch. When off, nothing is scheduled.
  final bool masterEnabled;

  /// Per-prayer alert mode, keyed by [PrayerIds.obligatory].
  final Map<String, PrayerAlertMode> prayerModes;

  /// Minutes before the adhan for the "get ready" reminder (0 = off).
  final int preAdhanMinutes;

  /// Minutes after the adhan for the iqama reminder (0 = off).
  final int iqamaMinutes;

  /// Morning azkar, anchored to Fajr rather than a fixed clock time.
  final bool morningAzkarEnabled;
  final int morningAzkarOffsetMinutes;

  /// Evening azkar, anchored to Asr.
  final bool eveningAzkarEnabled;
  final int eveningAzkarOffsetMinutes;

  /// Rizq (provision) duas, at a fixed hour in the morning.
  final bool rizqDuasEnabled;
  final int rizqDuasHour;

  /// Verse of the day at a fixed time.
  final bool dailyAyahEnabled;
  final int dailyAyahHour;
  final int dailyAyahMinute;

  /// Daily reading wird reminder at a fixed time.
  final bool wirdEnabled;
  final int wirdHour;
  final int wirdMinute;

  /// Move the wird reminder to the hour this person already reads in.
  ///
  /// Learned on the device from nothing but which hour sessions happen in.
  final bool wirdAdaptive;

  /// Quiet hours mute the non-prayer reminders only; prayer alerts keep
  /// whatever mode the user picked for them.
  final bool quietHoursEnabled;
  final int quietStartHour;
  final int quietEndHour;

  /// Which adhan plays for prayers set to [PrayerAlertMode.adhan].
  final AdhanSoundSelection adhanSound;

  /// Optional Fajr-only adhan — the Fajr call has its own extra line, so many
  /// people want a different recording for it. Null means "same as the rest".
  final AdhanSoundSelection? fajrAdhanSound;

  /// Ashura, Arafah, the two Eids, Ramadan, the white days.
  final bool islamicEventsEnabled;

  /// Surah Al-Kahf through Friday, until it has been read.
  ///
  /// This replaced a single Friday reminder an hour after Fajr, which was off
  /// unless someone went looking for it and said its piece once whether the
  /// surah was read or not. On by default, because it now stops by itself.
  final bool kahfRemindersEnabled;

  /// Salawat upon the Prophet ﷺ through Friday, until the day's count is
  /// reached on the salawat counter.
  final bool fridaySalawatEnabled;

  /// The night before Monday, Thursday, and the white days.
  final bool fastingRemindersEnabled;

  /// A daily nudge towards a surah worth reading, with why it is worth it.
  final bool surahRemindersEnabled;
  final int surahReminderHour;

  /// After each prayer, ask how it was prayed — and ask again until it is in
  /// the log, so no prayer of the day slips by unnoticed.
  final bool prayerLogRemindersEnabled;

  /// How long after the adhan the first ask comes: time to pray first.
  final int prayerLogDelayMinutes;

  /// How many more times to ask if it is still not logged. Never past the
  /// end of the day.
  final int prayerLogFollowUps;

  /// The adhan a given prayer should play.
  AdhanSoundSelection soundForPrayer(String prayerId) {
    if (prayerId == PrayerIds.fajr && fajrAdhanSound != null) {
      return fajrAdhanSound!.sanitized;
    }
    return adhanSound.sanitized;
  }

  /// What someone who never touched the settings has: every prayer announced,
  /// in the phone's own notification sound. The full adhan is a choice.
  static const NotificationPreferences defaults = NotificationPreferences(
    masterEnabled: true,
    prayerModes: {
      PrayerIds.fajr: PrayerAlertMode.notification,
      PrayerIds.dhuhr: PrayerAlertMode.notification,
      PrayerIds.asr: PrayerAlertMode.notification,
      PrayerIds.maghrib: PrayerAlertMode.notification,
      PrayerIds.isha: PrayerAlertMode.notification,
    },
    preAdhanMinutes: 10,
    iqamaMinutes: 0,
  );

  PrayerAlertMode modeFor(String prayerId) =>
      prayerModes[prayerId] ?? PrayerAlertMode.off;

  /// The mode a prayer gets when it is switched back on: whatever the others
  /// are using, so one tap off and on does not make it the odd one out.
  PrayerAlertMode modeWhenTurnedOn(String prayerId) {
    for (final id in PrayerIds.obligatory) {
      if (id != prayerId && modeFor(id).isEnabled) {
        return modeFor(id);
      }
    }
    return defaults.modeFor(prayerId);
  }

  /// These preferences with [sound] as the adhan, for Fajr alone or for the
  /// rest.
  ///
  /// Choosing an adhan is asking to hear it. Where none of the prayers it is
  /// for plays an adhan yet, the ones on the plain notification sound move to
  /// it; a mixture somebody set on purpose is left alone.
  NotificationPreferences withAdhanSound(
    AdhanSoundSelection sound, {
    bool forFajr = false,
  }) {
    final next =
        forFajr
            ? copyWith(fajrAdhanSound: sound)
            : copyWith(adhanSound: sound);
    final prayers = [
      for (final id in PrayerIds.obligatory)
        if (forFajr
            ? id == PrayerIds.fajr
            : id != PrayerIds.fajr || fajrAdhanSound == null)
          id,
    ];
    if (sound.sanitized.id == AdhanSoundSelection.systemId ||
        prayers.any((id) => modeFor(id) == PrayerAlertMode.adhan)) {
      return next;
    }
    return next.copyWith(
      prayerModes: {
        ...prayerModes,
        for (final id in prayers)
          if (modeFor(id) == PrayerAlertMode.notification)
            id: PrayerAlertMode.adhan,
      },
    );
  }

  bool get hasAnyPrayerAlert =>
      prayerModes.values.any((mode) => mode.isEnabled);

  /// True when [hour] falls inside the quiet window (wraps past midnight).
  bool isQuietHour(int hour) {
    if (!quietHoursEnabled) {
      return false;
    }
    if (quietStartHour == quietEndHour) {
      return false;
    }
    if (quietStartHour < quietEndHour) {
      return hour >= quietStartHour && hour < quietEndHour;
    }
    return hour >= quietStartHour || hour < quietEndHour;
  }

  NotificationPreferences copyWith({
    bool? masterEnabled,
    Map<String, PrayerAlertMode>? prayerModes,
    int? preAdhanMinutes,
    int? iqamaMinutes,
    bool? morningAzkarEnabled,
    int? morningAzkarOffsetMinutes,
    bool? eveningAzkarEnabled,
    int? eveningAzkarOffsetMinutes,
    bool? rizqDuasEnabled,
    int? rizqDuasHour,
    bool? dailyAyahEnabled,
    int? dailyAyahHour,
    int? dailyAyahMinute,
    bool? wirdEnabled,
    int? wirdHour,
    int? wirdMinute,
    bool? wirdAdaptive,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietEndHour,
    AdhanSoundSelection? adhanSound,
    AdhanSoundSelection? fajrAdhanSound,
    bool clearFajrAdhanSound = false,
    bool? islamicEventsEnabled,
    bool? kahfRemindersEnabled,
    bool? fridaySalawatEnabled,
    bool? fastingRemindersEnabled,
    bool? surahRemindersEnabled,
    int? surahReminderHour,
    bool? prayerLogRemindersEnabled,
    int? prayerLogDelayMinutes,
    int? prayerLogFollowUps,
    bool? ongoingNextPrayer,
    bool? flipToStopAdhan,
  }) {
    return NotificationPreferences(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      prayerModes: prayerModes ?? this.prayerModes,
      preAdhanMinutes: preAdhanMinutes ?? this.preAdhanMinutes,
      iqamaMinutes: iqamaMinutes ?? this.iqamaMinutes,
      morningAzkarEnabled: morningAzkarEnabled ?? this.morningAzkarEnabled,
      morningAzkarOffsetMinutes:
          morningAzkarOffsetMinutes ?? this.morningAzkarOffsetMinutes,
      eveningAzkarEnabled: eveningAzkarEnabled ?? this.eveningAzkarEnabled,
      eveningAzkarOffsetMinutes:
          eveningAzkarOffsetMinutes ?? this.eveningAzkarOffsetMinutes,
      rizqDuasEnabled: rizqDuasEnabled ?? this.rizqDuasEnabled,
      rizqDuasHour: rizqDuasHour ?? this.rizqDuasHour,
      dailyAyahEnabled: dailyAyahEnabled ?? this.dailyAyahEnabled,
      dailyAyahHour: dailyAyahHour ?? this.dailyAyahHour,
      dailyAyahMinute: dailyAyahMinute ?? this.dailyAyahMinute,
      wirdEnabled: wirdEnabled ?? this.wirdEnabled,
      wirdHour: wirdHour ?? this.wirdHour,
      wirdMinute: wirdMinute ?? this.wirdMinute,
      wirdAdaptive: wirdAdaptive ?? this.wirdAdaptive,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
      adhanSound: adhanSound ?? this.adhanSound,
      fajrAdhanSound:
          clearFajrAdhanSound ? null : (fajrAdhanSound ?? this.fajrAdhanSound),
      islamicEventsEnabled: islamicEventsEnabled ?? this.islamicEventsEnabled,
      kahfRemindersEnabled: kahfRemindersEnabled ?? this.kahfRemindersEnabled,
      fridaySalawatEnabled: fridaySalawatEnabled ?? this.fridaySalawatEnabled,
      fastingRemindersEnabled:
          fastingRemindersEnabled ?? this.fastingRemindersEnabled,
      surahRemindersEnabled:
          surahRemindersEnabled ?? this.surahRemindersEnabled,
      surahReminderHour: (surahReminderHour ?? this.surahReminderHour).clamp(
        0,
        23,
      ),
      prayerLogRemindersEnabled:
          prayerLogRemindersEnabled ?? this.prayerLogRemindersEnabled,
      prayerLogDelayMinutes:
          (prayerLogDelayMinutes ?? this.prayerLogDelayMinutes).clamp(5, 120),
      prayerLogFollowUps: (prayerLogFollowUps ?? this.prayerLogFollowUps).clamp(
        0,
        maxPrayerLogFollowUps,
      ),
      ongoingNextPrayer: ongoingNextPrayer ?? this.ongoingNextPrayer,
      flipToStopAdhan: flipToStopAdhan ?? this.flipToStopAdhan,
    );
  }

  /// The most follow-ups a prayer can have. The notification ids leave room
  /// for this many and no more.
  static const int maxPrayerLogFollowUps = 4;

  Map<String, dynamic> toJson() => {
    'masterEnabled': masterEnabled,
    'prayerModes': {
      for (final entry in prayerModes.entries) entry.key: entry.value.storageId,
    },
    'preAdhanMinutes': preAdhanMinutes,
    'iqamaMinutes': iqamaMinutes,
    'morningAzkarEnabled': morningAzkarEnabled,
    'morningAzkarOffsetMinutes': morningAzkarOffsetMinutes,
    'eveningAzkarEnabled': eveningAzkarEnabled,
    'eveningAzkarOffsetMinutes': eveningAzkarOffsetMinutes,
    'rizqDuasEnabled': rizqDuasEnabled,
    'rizqDuasHour': rizqDuasHour,
    'dailyAyahEnabled': dailyAyahEnabled,
    'dailyAyahHour': dailyAyahHour,
    'dailyAyahMinute': dailyAyahMinute,
    'wirdEnabled': wirdEnabled,
    'wirdHour': wirdHour,
    'wirdMinute': wirdMinute,
    'wirdAdaptive': wirdAdaptive,
    'quietHoursEnabled': quietHoursEnabled,
    'quietStartHour': quietStartHour,
    'quietEndHour': quietEndHour,
    'adhanSound': adhanSound.toJson(),
    if (fajrAdhanSound != null) 'fajrAdhanSound': fajrAdhanSound!.toJson(),
    'islamicEventsEnabled': islamicEventsEnabled,
    'kahfRemindersEnabled': kahfRemindersEnabled,
    'fridaySalawatEnabled': fridaySalawatEnabled,
    'fastingRemindersEnabled': fastingRemindersEnabled,
    'surahRemindersEnabled': surahRemindersEnabled,
    'surahReminderHour': surahReminderHour,
    'prayerLogRemindersEnabled': prayerLogRemindersEnabled,
    'prayerLogDelayMinutes': prayerLogDelayMinutes,
    'prayerLogFollowUps': prayerLogFollowUps,
    'ongoingNextPrayer': ongoingNextPrayer,
    'flipToStopAdhan': flipToStopAdhan,
  };

  String encode() => jsonEncode(toJson());

  factory NotificationPreferences.fromJson(Map<dynamic, dynamic> json) {
    final modes = <String, PrayerAlertMode>{};
    final rawModes = json['prayerModes'];
    if (rawModes is Map) {
      for (final entry in rawModes.entries) {
        final id = InputValidators.sanitizePrayerId(entry.key.toString());
        if (PrayerIds.obligatory.contains(id)) {
          modes[id] = PrayerAlertModeX.fromStorage(entry.value);
        }
      }
    }

    int intOr(String key, int fallback, {int min = 0, int max = 240}) {
      final value = json[key];
      if (value is num) {
        return value.toInt().clamp(min, max);
      }
      return fallback;
    }

    return NotificationPreferences(
      masterEnabled: json['masterEnabled'] == true,
      prayerModes: modes.isEmpty ? defaults.prayerModes : modes,
      preAdhanMinutes: intOr('preAdhanMinutes', 10, max: 60),
      iqamaMinutes: intOr('iqamaMinutes', 0, max: 60),
      morningAzkarEnabled: json['morningAzkarEnabled'] == true,
      morningAzkarOffsetMinutes: intOr(
        'morningAzkarOffsetMinutes',
        30,
        max: 180,
      ),
      eveningAzkarEnabled: json['eveningAzkarEnabled'] == true,
      eveningAzkarOffsetMinutes: intOr(
        'eveningAzkarOffsetMinutes',
        30,
        max: 180,
      ),
      rizqDuasEnabled: json['rizqDuasEnabled'] == true,
      rizqDuasHour: intOr('rizqDuasHour', 7, max: 23),
      dailyAyahEnabled: json['dailyAyahEnabled'] == true,
      dailyAyahHour: intOr('dailyAyahHour', 9, max: 23),
      dailyAyahMinute: intOr('dailyAyahMinute', 0, max: 59),
      wirdEnabled: json['wirdEnabled'] == true,
      wirdHour: intOr('wirdHour', 20, max: 23),
      wirdMinute: intOr('wirdMinute', 0, max: 59),
      wirdAdaptive: json['wirdAdaptive'] == true,
      quietHoursEnabled: json['quietHoursEnabled'] == true,
      quietStartHour: intOr('quietStartHour', 23, max: 23),
      quietEndHour: intOr('quietEndHour', 6, max: 23),
      adhanSound: _readSound(json['adhanSound']) ?? AdhanSoundSelection.system,
      fajrAdhanSound: _readSound(json['fajrAdhanSound']),
      islamicEventsEnabled: json['islamicEventsEnabled'] == true,
      // New in this version, so absent from every stored file: absent means
      // on. The old single "Friday reminder" key is not carried over — it was
      // off by default and meant something smaller, and a false there says
      // nothing about whether someone wants a reminder that stops by itself.
      kahfRemindersEnabled: json['kahfRemindersEnabled'] != false,
      fridaySalawatEnabled: json['fridaySalawatEnabled'] != false,
      fastingRemindersEnabled: json['fastingRemindersEnabled'] == true,
      surahRemindersEnabled: json['surahRemindersEnabled'] == true,
      surahReminderHour: (json['surahReminderHour'] as num?)?.toInt() ?? 20,
      prayerLogRemindersEnabled: json['prayerLogRemindersEnabled'] != false,
      prayerLogDelayMinutes: intOr(
        'prayerLogDelayMinutes',
        30,
        min: 5,
        max: 120,
      ),
      prayerLogFollowUps: intOr(
        'prayerLogFollowUps',
        2,
        max: maxPrayerLogFollowUps,
      ),
      ongoingNextPrayer: json['ongoingNextPrayer'] == true,
      flipToStopAdhan: json['flipToStopAdhan'] != false,
    );
  }

  static AdhanSoundSelection? _readSound(Object? raw) {
    if (raw is Map) {
      return AdhanSoundSelection.fromJson(raw);
    }
    // Older builds stored just the id.
    if (raw is String && raw.isNotEmpty) {
      return AdhanSoundSelection(id: raw).sanitized;
    }
    return null;
  }

  /// Decode from storage, tolerating the legacy `{"fajr": true}` format.
  /// Nothing stored means nothing was chosen, and so the [defaults].
  static NotificationPreferences decode(String? raw, {bool? legacyMaster}) {
    if (raw == null || raw.isEmpty) {
      return defaults.copyWith(masterEnabled: legacyMaster ?? defaults.masterEnabled);
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return defaults;
      }
      if (decoded.containsKey('prayerModes') ||
          decoded.containsKey('masterEnabled')) {
        return NotificationPreferences.fromJson(decoded);
      }

      // Legacy shape: a flat map of prayer id -> bool.
      final migrated = <String, PrayerAlertMode>{};
      for (final entry in decoded.entries) {
        final id = InputValidators.sanitizePrayerId(entry.key.toString());
        if (PrayerIds.obligatory.contains(id)) {
          migrated[id] = PrayerAlertModeX.fromStorage(entry.value);
        }
      }
      return defaults.copyWith(
        masterEnabled: legacyMaster ?? defaults.masterEnabled,
        prayerModes: migrated.isEmpty ? defaults.prayerModes : migrated,
      );
    } catch (_) {
      return defaults;
    }
  }
}
