import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/app_logger.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../domain/quran_enc.dart';
import '../../data/services/quran_enc_library.dart';
import 'tafsir_provider.dart';

/// One work's row in the library.
class LibraryEntry {
  const LibraryEntry({
    this.version,
    this.progress,
    this.updateTo,
    this.failed = false,
  });

  /// The version on the phone, or null when it is not there.
  final String? version;

  /// 0–1 while it is coming down, otherwise null.
  final double? progress;

  /// A newer version the site has published.
  final String? updateTo;

  /// The last download did not finish.
  final bool failed;

  bool get isInstalled => version != null;
  bool get isDownloading => progress != null;
}

class TafsirLibraryNotifier extends Notifier<Map<String, LibraryEntry>> {
  static const String lastCheckKey = 'quranenc_last_check';
  static const Duration checkInterval = Duration(days: 7);

  final Map<String, CancelToken> _running = {};

  QuranEncLibrary get _library => ref.read(quranEncLibraryProvider);

  @override
  Map<String, LibraryEntry> build() {
    Future.microtask(refresh);
    return const {};
  }

  LibraryEntry entryOf(String key) => state[key] ?? const LibraryEntry();

  void _set(String key, LibraryEntry entry) => state = {...state, key: entry};

  /// Reads what is on the phone, and once a week asks whether any of it has a
  /// newer version: the publisher corrects these texts and asks that copies
  /// follow.
  Future<void> refresh() async {
    final installed = await _library.installed();
    if (!ref.mounted) {
      return;
    }
    state = {
      for (final work in QuranEncWork.all)
        work.key:
            entryOf(work.key).isDownloading
                ? entryOf(work.key)
                : LibraryEntry(
                  version: installed[work.key]?.version,
                  updateTo: entryOf(work.key).updateTo,
                ),
    };
    final last = DateTime.fromMillisecondsSinceEpoch(
      appPreferences.getInt(lastCheckKey) ?? 0,
    );
    if (installed.isEmpty ||
        DateTime.now().difference(last).abs() < checkInterval) {
      return;
    }
    try {
      for (final MapEntry(:key, :value) in installed.entries) {
        final latest = await _library.latestVersion(key);
        if (!ref.mounted) {
          return;
        }
        if (latest != value.version) {
          _set(key, LibraryEntry(version: value.version, updateTo: latest));
        }
      }
      // Only a check that reached the site resets the week.
      await appPreferences.setInt(
        lastCheckKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (e) {
      AppLogger.warning('QuranEnc update check failed: $e');
    }
  }

  Future<void> download(String key) async {
    if (_running.containsKey(key)) {
      return;
    }
    final before = entryOf(key);
    final token = _running[key] = CancelToken();
    _set(key, LibraryEntry(version: before.version, progress: 0));
    var shown = 0;
    try {
      final done = await _library.download(
        key,
        cancelToken: token,
        onProgress: (value) {
          // A redraw per percent, not per packet.
          final percent = (value * 100).floor();
          if (percent == shown || token.isCancelled || !ref.mounted) {
            return;
          }
          shown = percent;
          _set(key, LibraryEntry(version: before.version, progress: value));
        },
      );
      if (!ref.mounted) {
        return;
      }
      _set(key, LibraryEntry(version: done.version));
      ref.invalidate(tafsirTextProvider);
    } catch (e) {
      AppLogger.warning('QuranEnc download failed for $key: $e');
      if (ref.mounted) {
        _set(
          key,
          LibraryEntry(
            version: before.version,
            updateTo: before.updateTo,
            failed: !token.isCancelled,
          ),
        );
      }
    } finally {
      _running.remove(key);
    }
  }

  void cancel(String key) => _running[key]?.cancel();

  Future<void> remove(String key) async {
    await _library.remove(key);
    if (!ref.mounted) {
      return;
    }
    _set(key, const LibraryEntry());
    ref.invalidate(tafsirTextProvider);
  }
}

final tafsirLibraryProvider =
    NotifierProvider<TafsirLibraryNotifier, Map<String, LibraryEntry>>(
      TafsirLibraryNotifier.new,
    );
