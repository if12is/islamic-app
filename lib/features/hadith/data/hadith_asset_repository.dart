import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/app_logger.dart';
import '../../../core/utils/failure.dart';
import '../../quran/data/services/quran_local_service.dart';
import '../domain/hadith.dart';
import '../domain/hadith_repository.dart';

/// Reads the bundled files that `tool/sync_hadith.py` writes: one index, and
/// the texts in chunks that are loaded only when something in them is wanted.
class HadithAssetRepository implements HadithRepository {
  HadithAssetRepository([AssetBundle? bundle])
    : _bundle = bundle ?? rootBundle;

  static const String _folder = 'assets/data/hadith';

  final AssetBundle _bundle;
  Future<HadithIndex>? _index;
  int _chunkSize = 200;

  /// Where each hadith sits in the index, which says which chunk holds it.
  final Map<int, int> _position = {};
  final Map<String, Future<Map<String, dynamic>>> _chunks = {};
  Future<List<String>>? _haystacks;

  static String normalize(String input) =>
      QuranLocalService.normalizeArabic(input).toLowerCase();

  // Not loadString: above 50 KB it decodes on another isolate, which a widget
  // test's fake clock never hears back from.
  Future<Map<String, dynamic>> _json(String name) async {
    final data = await _bundle.load('$_folder/$name');
    return jsonDecode(utf8.decode(Uint8List.sublistView(data)))
        as Map<String, dynamic>;
  }

  Future<HadithIndex> _loadIndex() => _index ??= _readIndex().onError((
    Object error,
    StackTrace stack,
  ) {
    _index = null;
    return Future<HadithIndex>.error(error, stack);
  });

  Future<HadithIndex> _readIndex() async {
    final raw = await _json('index.json');
    _chunkSize = raw['chunk'] as int;
    final grades = raw['grades'] as List;
    final attributions = raw['attributions'] as List;

    final items = <HadithSummary>[];
    for (final row in raw['items'] as List) {
      final [id, titleAr, titleEn, topics, grade, attribution, version] =
          row as List;
      final g = grades[grade as int] as List;
      final a = attributions[attribution as int] as List;
      _position[id as int] = items.length;
      items.add(
        HadithSummary(
          id: id,
          titleAr: titleAr as String,
          titleEn: titleEn as String,
          topicIds: (topics as List).cast<int>(),
          gradeAr: g[0] as String,
          gradeEn: g[1] as String,
          attributionAr: a[0] as String,
          attributionEn: a[1] as String,
          version: version as int,
        ),
      );
    }

    return HadithIndex(
      items: items,
      topics: [
        for (final row in raw['categories'] as List)
          HadithTopic(
            id: (row as List)[0] as int,
            parentId: row[1] as int,
            titleAr: row[2] as String,
            titleEn: row[3] as String,
          ),
      ],
      dailyPools: {
        for (final entry in (raw['daily'] as Map<String, dynamic>).entries)
          entry.key: (entry.value as List).cast<int>(),
      },
    );
  }

  Future<Map<String, dynamic>> _chunk(String language, int number) {
    final name = '${language}_${number.toString().padLeft(2, '0')}.json';
    return _chunks[name] ??= _json(name).onError((
      Object error,
      StackTrace stack,
    ) {
      _chunks.remove(name);
      return Future<Map<String, dynamic>>.error(error, stack);
    });
  }

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() read) async {
    try {
      return Right(await read());
    } catch (error, stack) {
      AppLogger.warning('Hadith library could not be read: $error');
      return Left(
        DataFailure(message: '$error', stackTrace: stack.toString()),
      );
    }
  }

  @override
  Future<Either<Failure, HadithIndex>> index() => _guard(_loadIndex);

  @override
  Future<Either<Failure, Hadith>> hadith(int id) => _guard(() async {
    final index = await _loadIndex();
    final summary = index.byId[id]!;
    final number = _position[id]! ~/ _chunkSize;
    final ar = (await _chunk('ar', number))['$id'] as Map<String, dynamic>;
    final en =
        (await _chunk('en', number))['$id'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    return Hadith(
      summary: summary,
      textAr: ar['t'] as String,
      textEn: en['t'] as String? ?? '',
      explanationAr: ar['e'] as String? ?? '',
      explanationEn: en['e'] as String? ?? '',
      hints: (ar['h'] as List? ?? const []).cast<String>(),
      words: [
        for (final pair in ar['w'] as List? ?? const [])
          HadithWord((pair as List)[0] as String, pair[1] as String),
      ],
    );
  });

  /// Title and text of every hadith, normalised once, on the first search.
  Future<List<String>> _buildHaystacks() async {
    final index = await _loadIndex();
    final haystacks = <String>[];
    for (var start = 0; start < index.items.length; start += _chunkSize) {
      final number = start ~/ _chunkSize;
      final ar = await _chunk('ar', number);
      final en = await _chunk('en', number);
      for (final item in index.items.skip(start).take(_chunkSize)) {
        final a = ar['${item.id}'] as Map<String, dynamic>;
        final e = en['${item.id}'] as Map<String, dynamic>?;
        haystacks.add(
          normalize(
            '${item.titleAr} ${a['t']} ${item.titleEn} ${e?['t'] ?? ''}',
          ),
        );
      }
      // Let a frame through between chunks.
      await Future<void>.delayed(Duration.zero);
    }
    return haystacks;
  }

  @override
  Future<Either<Failure, List<int>>> search(String query) => _guard(() async {
    final needle = normalize(query);
    if (needle.length < 2) {
      return const <int>[];
    }
    final index = await _loadIndex();
    final haystacks = await (_haystacks ??= _buildHaystacks().onError((
      Object error,
      StackTrace stack,
    ) {
      _haystacks = null;
      return Future<List<String>>.error(error, stack);
    }));
    return [
      for (var i = 0; i < haystacks.length; i++)
        if (haystacks[i].contains(needle)) index.items[i].id,
    ];
  });
}
