import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/services/secure_http_client.dart';
import '../../../../core/utils/app_logger.dart';
import '../../domain/quran_enc.dart';

/// A work kept on the phone.
class InstalledWork {
  const InstalledWork({required this.version, required this.bytes});

  final String version;
  final int bytes;
}

Map<int, Map<int, QuranEncVerse>> _parseBytes(List<int> bytes) =>
    QuranEncCsv.parse(utf8.decode(bytes));

/// Tafsirs and translations from QuranEnc.com, downloaded whole and then read
/// with no connection.
///
/// The site asks three things of whoever shows its texts: leave them as they
/// are, name the source with its version, and move to a new version when one
/// comes out. So the text is stored as published, the version is stored with
/// it, and [latestVersion] says when there is a newer one.
class QuranEncLibrary {
  QuranEncLibrary({Dio? dio}) : _dio = dio ?? SecureHttpClient.create();

  final Dio _dio;

  static const String _site = 'https://quranenc.com';
  static const String _textBox = 'quranenc_texts';
  static const String _metaBox = 'quranenc_meta';

  /// Versions the site has named this session, so opening a verse does not ask
  /// again.
  static final Map<String, String> _knownVersions = {};

  Future<LazyBox<Map>> _texts() async =>
      Hive.isBoxOpen(_textBox)
          ? Hive.lazyBox<Map>(_textBox)
          : Hive.openLazyBox<Map>(_textBox);

  Future<Box<Map>> _meta() async =>
      Hive.isBoxOpen(_metaBox)
          ? Hive.box<Map>(_metaBox)
          : Hive.openBox<Map>(_metaBox);

  /// What is on the phone, by key.
  Future<Map<String, InstalledWork>> installed() async {
    try {
      final box = await _meta();
      return {
        for (final work in QuranEncWork.all)
          if (box.get(work.key) case final Map raw)
            work.key: InstalledWork(
              version: '${raw['version']}',
              bytes: (raw['bytes'] as num?)?.toInt() ?? 0,
            ),
      };
    } catch (e) {
      AppLogger.warning('QuranEnc library unreadable: $e');
      return const {};
    }
  }

  /// A surah of a downloaded work, or null when it is not on the phone.
  Future<Map<int, QuranEncVerse>?> surah(String key, int surahNumber) async {
    try {
      if (!(await _meta()).containsKey(key)) {
        return null;
      }
      final raw = await (await _texts()).get('$key:$surahNumber');
      return raw == null ? null : _decode(raw);
    } catch (e) {
      AppLogger.warning('QuranEnc read failed for $key: $e');
      return null;
    }
  }

  /// The version the site publishes now.
  Future<String> latestVersion(String key) async {
    final response = await _dio.get(
      '$_site/api/v1/translations/updates',
      queryParameters: {'key': key},
    );
    final data = response.data;
    final version = data is Map ? data['version'] : null;
    if (version is! String || !RegExp(r'^\d+(\.\d+)*$').hasMatch(version)) {
      throw const FormatException('No version in the answer');
    }
    return _knownVersions[key] = version;
  }

  /// The version of what [onlineSurah] shows, when the site has named it.
  String? knownVersion(String key) => _knownVersions[key];

  /// Downloads a work and puts it in place of any older copy.
  ///
  /// The old copy stays until the new one is complete and checked.
  Future<InstalledWork> download(
    String key, {
    ValueChanged<double>? onProgress,
    CancelToken? cancelToken,
  }) async {
    final version = await latestVersion(key);
    Map<int, Map<int, QuranEncVerse>> surahs;
    try {
      final response = await _dio.get<List<int>>(
        '$_site/downloads/csv/${key}_v$version-csv.1.csv',
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 90),
          headers: const {'Accept': '*/*'},
        ),
        onReceiveProgress: (received, total) {
          if (total > 0) {
            onProgress?.call(received / total);
          }
        },
      );
      surahs = await compute(_parseBytes, response.data ?? const <int>[]);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || e.response?.statusCode != 404) {
        rethrow;
      }
      // The file's address carries a revision the site may move on from. The
      // documented API holds the same text, a surah at a time.
      surahs = await _viaApi(key, onProgress, cancelToken);
    }
    if (cancelToken?.isCancelled ?? false) {
      throw cancelToken!.cancelError!;
    }

    final entries = {
      for (final MapEntry(key: number, :value) in surahs.entries)
        '$key:$number': _encode(value),
    };
    final bytes = entries.values.fold(
      0,
      (sum, surah) => sum + utf8.encode(jsonEncode(surah)).length,
    );
    await (await _texts()).putAll(entries);
    await (await _meta()).put(key, {
      'version': version,
      'bytes': bytes,
      'savedAt': DateTime.now().toIso8601String(),
    });
    return InstalledWork(version: version, bytes: bytes);
  }

  Future<Map<int, Map<int, QuranEncVerse>>> _viaApi(
    String key,
    ValueChanged<double>? onProgress,
    CancelToken? cancelToken,
  ) async {
    final surahs = <int, Map<int, QuranEncVerse>>{};
    var count = 0;
    for (var number = 1; number <= 114; number++) {
      final verses = await _fetchSurah(key, number, cancelToken);
      surahs[number] = verses;
      count += verses.length;
      onProgress?.call(number / 114);
    }
    if (count != QuranEncCsv.verseCount) {
      throw FormatException('Incomplete text: $count verses');
    }
    return surahs;
  }

  /// One surah straight from the site, for a work that is not downloaded.
  Future<Map<int, QuranEncVerse>> onlineSurah(String key, int number) async {
    if (!_knownVersions.containsKey(key)) {
      await latestVersion(key);
    }
    return _fetchSurah(key, number, null);
  }

  Future<Map<int, QuranEncVerse>> _fetchSurah(
    String key,
    int number,
    CancelToken? cancelToken,
  ) async {
    final response = await _dio.get(
      '$_site/api/v1/translation/sura/$key/$number',
      cancelToken: cancelToken,
    );
    return parseApiSurah(response.data);
  }

  @visibleForTesting
  static Map<int, QuranEncVerse> parseApiSurah(dynamic data) {
    final rows = data is Map ? data['result'] : null;
    if (rows is! List) {
      return const {};
    }
    final verses = <int, QuranEncVerse>{};
    for (final row in rows) {
      if (row is! Map) {
        continue;
      }
      // The API writes its numbers as text.
      final ayah = int.tryParse('${row['aya']}');
      final text = row['translation'];
      if (ayah != null && text is String && text.trim().isNotEmpty) {
        verses[ayah] = QuranEncVerse(
          QuranEncCsv.stripNumber(text, ayah),
          '${row['footnotes'] ?? ''}'.trim(),
        );
      }
    }
    return verses;
  }

  Future<void> remove(String key) async {
    await (await _meta()).delete(key);
    final texts = await _texts();
    await texts.deleteAll([for (var n = 1; n <= 114; n++) '$key:$n']);
    await texts.compact();
  }

  Future<void> removeAll() async {
    await (await _meta()).clear();
    final texts = await _texts();
    await texts.clear();
    await texts.compact();
  }

  Future<int> installedBytes() async =>
      (await installed()).values.fold<int>(0, (sum, work) => sum + work.bytes);

  static Map<String, List<String>> _encode(Map<int, QuranEncVerse> verses) => {
    for (final MapEntry(:key, :value) in verses.entries)
      '$key': [value.text, if (value.footnotes.isNotEmpty) value.footnotes],
  };

  static Map<int, QuranEncVerse> _decode(Map raw) => {
    for (final MapEntry(:key, :value) in raw.entries)
      int.parse('$key'): QuranEncVerse(
        (value as List).first as String,
        value.length > 1 ? value[1] as String : '',
      ),
  };
}
