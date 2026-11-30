import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/tilawa_event.dart';
import 'tilawa_engine.dart';
import 'tilawa_store.dart';

/// What the recitation page needs from a listening engine. [TilawaEngine] is
/// the real one (a hidden WebView); a test or a design preview supplies a
/// scripted one that emits the same [TilawaEvent]s.
abstract class TilawaListener {
  Stream<TilawaEvent> get events;

  /// Kept in the widget tree so a platform view exists; may be empty.
  Widget get view;

  Future<void> load(TilawaTier tier);
  Future<bool> start({int? surah, int? fromAyah, int? toAyah});
  Future<void> stop();
  Future<void> dispose();
}

/// Everything around the engine the page touches: whether it can run at all,
/// which model files are on the phone, and the one-time download.
abstract class TilawaBackend {
  bool get isSupported;

  /// The model to listen with, or null when nothing is installed.
  Future<TilawaTier?> installedTier();

  /// Whether every file [tier] needs is on the phone.
  Future<bool> isInstalled(TilawaTier tier);

  /// Remember which model the reciter chose (the Lite hint writes this).
  Future<void> preferTier(TilawaTier tier);

  Stream<TilawaDownloadProgress> download(TilawaTier tier);
  void cancelDownload();
  int totalBytesFor(TilawaTier tier);
  TilawaListener createListener();
}

/// The real thing: [TilawaStore] for files, [TilawaEngine] for listening.
class DeviceTilawaBackend implements TilawaBackend {
  const DeviceTilawaBackend();

  static const String _prefKey = 'tilawa_preferred_tier';

  @override
  bool get isSupported => TilawaEngine.isSupported;

  @override
  Future<TilawaTier?> installedTier() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final wanted = switch (prefs.getString(_prefKey)) {
        'lite' => TilawaTier.lite,
        'full' => TilawaTier.full,
        _ => null,
      };
      if (wanted != null && await TilawaStore.isInstalled(wanted)) {
        return wanted;
      }
    } catch (_) {
      // A missing preference is never a reason to refuse to listen.
    }
    return TilawaStore.installedTier();
  }

  @override
  Future<bool> isInstalled(TilawaTier tier) => TilawaStore.isInstalled(tier);

  @override
  Future<void> preferTier(TilawaTier tier) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, tier.name);
    } catch (_) {}
  }

  @override
  Stream<TilawaDownloadProgress> download(TilawaTier tier) =>
      TilawaStore.download(tier);

  @override
  void cancelDownload() => TilawaStore.cancel();

  @override
  int totalBytesFor(TilawaTier tier) => TilawaStore.totalBytesFor(tier);

  @override
  TilawaListener createListener() => TilawaEngine();
}
