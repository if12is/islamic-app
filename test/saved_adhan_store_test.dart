import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/models/adhan_sound.dart';
import 'package:islamic_app/core/models/notification_preferences.dart';
import 'package:islamic_app/core/services/backup_service.dart';
import 'package:islamic_app/core/services/saved_adhan_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _one = 'content://media/external_primary/audio/media/1';
const _two = 'content://media/external_primary/audio/media/2';

AdhanSoundSelection _custom(String uri, [String? title]) => AdhanSoundSelection(
  id: AdhanSoundSelection.customId,
  uri: uri,
  title: title,
);

void main() {
  late SharedPreferences prefs;
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('saved_adhan');
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<SavedAdhan> add(String uri, String? title) =>
      SavedAdhanStore.add(prefs, uri: uri, title: title, fallbackTitle: 'Mine');

  test('a second import keeps the first', () async {
    await add(_one, 'first.mp3');
    await add(_two, 'second.m4a');

    final list = SavedAdhanStore.read(prefs);
    expect([for (final a in list) a.title], ['first', 'second']);
    expect(list.map((a) => a.id).toSet(), hasLength(2));
  });

  test('the same URI is one row, however MediaStore spells it', () async {
    final first = await add(_one, 'a');
    final again = await add('content://media/external/audio/media/1', 'b');

    expect(again.id, first.id);
    expect(SavedAdhanStore.read(prefs), hasLength(1));
  });

  test('the same file imported twice can be told apart', () async {
    await add(_one, 'adhan.mp3');
    await add(_two, 'adhan.mp3');
    await add('content://media/external_primary/audio/media/3', 'adhan.mp3');

    expect(
      [for (final a in SavedAdhanStore.read(prefs)) a.title],
      ['adhan', 'adhan (2)', 'adhan (3)'],
    );
  });

  test('rename and remove', () async {
    final first = await add(_one, null);
    final second = await add(_two, 'two');
    expect(first.title, 'Mine');

    await SavedAdhanStore.rename(prefs, first.id, '  Haram  ');
    await SavedAdhanStore.rename(prefs, second.id, '   ');
    await SavedAdhanStore.remove(prefs, second.id);

    expect([for (final a in SavedAdhanStore.read(prefs)) a.title], ['Haram']);
  });

  test('sounds chosen before the list existed move into it, once', () async {
    final selections = [
      _custom(_one, 'general'),
      _custom(_two, 'fajr'),
      const AdhanSoundSelection(id: 'rifat'),
      null,
    ];
    await SavedAdhanStore.adopt(prefs, selections, fallbackTitle: 'Mine');
    await SavedAdhanStore.adopt(prefs, selections, fallbackTitle: 'Mine');

    expect(
      [for (final a in SavedAdhanStore.read(prefs)) a.title],
      ['general', 'fajr'],
    );
  });

  test('deleting a sound in use falls back to bundled adhans', () {
    final preferences = NotificationPreferences(
      adhanSound: _custom(_one),
      fajrAdhanSound: _custom(_one),
    );
    expect(SavedAdhanStore.usage(preferences, _one), (
      general: true,
      fajr: true,
    ));

    final next = SavedAdhanStore.withoutSound(preferences, _one);
    expect(next.adhanSound.id, SavedAdhanStore.fallbackId);
    expect(next.fajrAdhanSound!.id, SavedAdhanStore.fajrFallbackId);
  });

  test('deleting an unused sound changes nothing', () {
    final preferences = NotificationPreferences(adhanSound: _custom(_one));
    final next = SavedAdhanStore.withoutSound(preferences, _two);

    expect(next.adhanSound, preferences.adhanSound);
    expect(next.fajrAdhanSound, isNull);
  });

  test('a restored backup drops sounds this phone does not have', () async {
    await add(_one, 'here');
    final preferences = NotificationPreferences(
      adhanSound: _custom(_one),
      fajrAdhanSound: _custom(_two),
    );
    final backup = {
      'version': 2,
      'settings': {
        AppConstants.notificationPreferencesKey: preferences.encode(),
      },
      'boxes': <String, dynamic>{},
    };

    await BackupService.restoreFromBytes(
      Uint8List.fromList(utf8.encode(jsonEncode(backup))),
    );

    final restored = NotificationPreferences.decode(
      prefs.getString(AppConstants.notificationPreferencesKey),
    );
    expect(restored.adhanSound.uri, _one);
    expect(restored.fajrAdhanSound!.id, SavedAdhanStore.fajrFallbackId);
  });

  test('restoring keeps the adhan in use before the list was opened', () async {
    final preferences = NotificationPreferences(adhanSound: _custom(_one));
    await prefs.setString(
      AppConstants.notificationPreferencesKey,
      preferences.encode(),
    );
    final payload = await BackupService.buildPayload();

    await BackupService.restoreFromBytes(
      Uint8List.fromList(utf8.encode(jsonEncode(payload))),
    );

    final restored = NotificationPreferences.decode(
      prefs.getString(AppConstants.notificationPreferencesKey),
    );
    expect(restored.adhanSound.uri, _one);
  });

  test('the list itself is not carried in a backup', () async {
    await add(_one, 'here');
    final payload = await BackupService.buildPayload();

    expect(
      (payload['settings'] as Map).containsKey(SavedAdhanStore.key),
      isFalse,
    );
  });
}
