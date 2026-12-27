import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/adhan_sound.dart';
import '../models/notification_preferences.dart';
import '../utils/app_logger.dart';

/// One adhan the user brought: imported, picked from the phone, or downloaded
/// from the library.
class SavedAdhan {
  const SavedAdhan({
    required this.id,
    required this.uri,
    required this.title,
    required this.addedAt,
  });

  final String id;
  final String uri;
  final String title;
  final DateTime addedAt;

  AdhanSoundSelection get selection => AdhanSoundSelection(
    id: AdhanSoundSelection.customId,
    uri: uri,
    title: title,
  );

  SavedAdhan renamed(String title) =>
      SavedAdhan(id: id, uri: uri, title: title, addedAt: addedAt);

  Map<String, dynamic> toJson() => {
    'id': id,
    'uri': uri,
    'title': title,
    'added': addedAt.toIso8601String(),
  };

  static SavedAdhan? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final id = raw['id'];
    final uri = raw['uri'];
    if (id is! String || uri is! String || uri.isEmpty) {
      return null;
    }
    return SavedAdhan(
      id: id,
      uri: uri,
      title: raw['title'] is String ? raw['title'] as String : '',
      addedAt:
          DateTime.tryParse('${raw['added']}') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// The list of the user's own adhans, so adding one never drops another.
///
/// The URIs are `content://` addresses on this phone only, which is why this
/// key is deliberately not part of the backup file.
class SavedAdhanStore {
  SavedAdhanStore._();

  static const String key = 'saved_adhans_v1';

  /// Bundled sounds that stand in for a deleted one.
  static const String fallbackId = 'rifat';
  static const String fajrFallbackId = 'fajr_abu_rahiq';

  /// Bumped on every write, so an open list can reload itself.
  static final ValueNotifier<int> revision = ValueNotifier(0);

  static List<SavedAdhan> read(SharedPreferences prefs) {
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return [];
      }
      return [
        for (final item in decoded)
          if (SavedAdhan.fromJson(item) case final adhan?) adhan,
      ];
    } catch (e) {
      AppLogger.warning('Saved adhan list unreadable: $e');
      return [];
    }
  }

  static Future<void> _write(SharedPreferences prefs, List<SavedAdhan> list) {
    final done = prefs.setString(
      key,
      jsonEncode([for (final adhan in list) adhan.toJson()]),
    );
    revision.value++;
    return done;
  }

  /// Whether two URIs name the same file. MediaStore answers to both
  /// `external` and `external_primary` for one item.
  static bool sameSound(String? a, String? b) {
    String normal(String uri) =>
        uri.split('?').first.replaceFirst('/external_primary/', '/external/');
    return a != null && b != null && normal(a) == normal(b);
  }

  /// Add a sound, or return the row it already has.
  ///
  /// A second file under a name already in the list gets a number, so the two
  /// can be told apart.
  static Future<SavedAdhan> add(
    SharedPreferences prefs, {
    required String uri,
    required String? title,
    required String fallbackTitle,
    DateTime? now,
  }) async {
    final list = read(prefs);
    for (final adhan in list) {
      if (sameSound(adhan.uri, uri)) {
        return adhan;
      }
    }

    var base = (title ?? '').trim();
    base = base.replaceFirst(
      RegExp(
        r'\.(mp3|m4a|aac|ogg|wav|flac|mp4|mpeg|opus)$',
        caseSensitive: false,
      ),
      '',
    );
    if (base.isEmpty) {
      base = fallbackTitle;
    }
    final taken = {for (final adhan in list) adhan.title};
    var name = base;
    for (var n = 2; taken.contains(name); n++) {
      name = '$base ($n)';
    }

    final added = now ?? DateTime.now();
    var id = added.microsecondsSinceEpoch.toRadixString(36);
    while (list.any((adhan) => adhan.id == id)) {
      id = '${id}x';
    }
    final adhan = SavedAdhan(id: id, uri: uri, title: name, addedAt: added);
    await _write(prefs, [...list, adhan]);
    return adhan;
  }

  static Future<void> rename(
    SharedPreferences prefs,
    String id,
    String title,
  ) async {
    final name = title.trim();
    if (name.isEmpty) {
      return;
    }
    await _write(prefs, [
      for (final adhan in read(prefs))
        adhan.id == id ? adhan.renamed(name) : adhan,
    ]);
  }

  static Future<void> remove(SharedPreferences prefs, String id) async {
    await _write(prefs, [
      for (final adhan in read(prefs))
        if (adhan.id != id) adhan,
    ]);
  }

  /// Put sounds chosen before the list existed (or restored since) into it.
  static Future<void> adopt(
    SharedPreferences prefs,
    Iterable<AdhanSoundSelection?> selections, {
    required String fallbackTitle,
  }) async {
    for (final selection in selections) {
      if (selection == null || !selection.isCustom) {
        continue;
      }
      await add(
        prefs,
        uri: selection.uri!,
        title: selection.title,
        fallbackTitle: fallbackTitle,
      );
    }
  }

  static bool _uses(AdhanSoundSelection? selection, String uri) =>
      selection != null && selection.isCustom && sameSound(selection.uri, uri);

  /// Which choices play [uri]: the general adhan and the Fajr one.
  static ({bool general, bool fajr}) usage(
    NotificationPreferences preferences,
    String uri,
  ) => (
    general: _uses(preferences.adhanSound, uri),
    fajr: _uses(preferences.fajrAdhanSound, uri),
  );

  /// [preferences] with every choice of [uri] moved to a bundled adhan.
  static NotificationPreferences withoutSound(
    NotificationPreferences preferences,
    String uri,
  ) {
    final used = usage(preferences, uri);
    return preferences.copyWith(
      adhanSound:
          used.general ? const AdhanSoundSelection(id: fallbackId) : null,
      fajrAdhanSound:
          used.fajr ? const AdhanSoundSelection(id: fajrFallbackId) : null,
    );
  }

  /// A restored backup can name files from another phone; they would leave the
  /// adhan silent. Keep only custom sounds this phone already knows.
  static NotificationPreferences dropUnknown(
    NotificationPreferences preferences,
    Iterable<String> knownUris,
  ) {
    var next = preferences;
    for (final selection in [
      preferences.adhanSound,
      preferences.fajrAdhanSound,
    ]) {
      if (selection == null || !selection.isCustom) {
        continue;
      }
      if (!knownUris.any((uri) => sameSound(uri, selection.uri))) {
        next = withoutSound(next, selection.uri!);
      }
    }
    return next;
  }
}
