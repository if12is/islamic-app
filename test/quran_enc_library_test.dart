import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/services/secure_http_client.dart';
import 'package:islamic_app/features/quran/data/services/quran_enc_library.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/data/services/tafsir_service.dart';
import 'package:islamic_app/features/quran/domain/quran_enc.dart';

/// A file as the site writes it: a note at the top, quoted fields, quotes
/// inside quotes, line breaks inside a field, and the verse number in front.
String _csv({int drop = 0}) {
  final out = StringBuffer(
    '"Translation Info:\n# Last update: 2026 (v1.0.0-csv.1)",,,,\n'
    'id,sura,aya,translation,footnotes\n',
  );
  var id = 0;
  for (var surah = 1; surah <= 114; surah++) {
    final count = QuranLocalService.surahInfo(surah).versesCount;
    for (var ayah = 1; ayah <= count; ayah++) {
      id++;
      if (id > 6236 - drop) {
        break;
      }
      out.write(
        surah == 18 && ayah == 45
            ? '$id,18,45,"(45) Dry ""remnants"",\nscattered[791]","[791] A note"\n'
            : '$id,$surah,$ayah,text $surah:$ayah,\n',
      );
    }
  }
  return out.toString();
}

/// Answers like quranenc.com, without a network.
class _Site implements HttpClientAdapter {
  _Site({this.csv, this.down = false});

  String? csv;
  String version = '1.0.0';
  bool down;
  final List<String> asked = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    asked.add(options.uri.path);
    ResponseBody json(Object data) => ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
    if (down) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    if (options.uri.path.endsWith('/updates')) {
      return json({'version': version});
    }
    if (options.uri.path.contains('/sura/')) {
      final surah = int.parse(options.uri.pathSegments.last);
      return json({
        'result': [
          for (
            var ayah = 1;
            ayah <= QuranLocalService.surahInfo(surah).versesCount;
            ayah++
          )
            {
              'aya': '$ayah',
              'translation': 'api $surah:$ayah',
              'footnotes': '',
            },
        ],
      });
    }
    return csv == null
        ? ResponseBody.fromString('', 404)
        : ResponseBody.fromBytes(utf8.encode(csv!), 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  const key = 'arabic_mokhtasar';

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('quranenc');
    Hive.init(folder.path);
  });
  tearDown(() async {
    await Hive.deleteFromDisk();
    await Hive.close();
    await folder.delete(recursive: true);
  });

  QuranEncLibrary library(_Site site) =>
      QuranEncLibrary(dio: Dio()..httpClientAdapter = site);

  test('the site is on the list of hosts the app may ask', () {
    expect(SecureHttpClient.isAllowedHost('quranenc.com'), isTrue);
  });

  test('reads a published file, and keeps its words as they are', () {
    final verse = QuranEncCsv.parse(_csv())[18]![45]!;
    expect(verse.text, 'Dry "remnants",\nscattered[791]');
    expect(verse.footnotes, '[791] A note');
    expect(verse.withoutMarks, 'Dry "remnants",\nscattered');
  });

  test('only the verse\'s own number is taken off the front', () {
    expect(QuranEncCsv.stripNumber('255- أخبر الله', 255), 'أخبر الله');
    expect(QuranEncCsv.stripNumber('1 - (الله) ثم', 7), '1 - (الله) ثم');
    expect(QuranEncCsv.stripNumber('12 springs', 12), '12 springs');
  });

  test('a cut-off file is refused', () {
    expect(() => QuranEncCsv.parse(_csv(drop: 1)), throwsFormatException);
    expect(() => QuranEncCsv.parse('<html>'), throwsFormatException);
  });

  test('a download is read back with no connection, then removed', () async {
    final site = _Site(csv: _csv());
    final shelf = library(site);
    expect(await shelf.surah(key, 18), isNull);

    expect((await shelf.download(key)).version, '1.0.0');
    site.down = true;
    final read = await TafsirService(
      library: shelf,
    ).forVerse(editionId: 'qe.mokhtasar', surahNumber: 18, verseNumber: 45);
    expect(read!.text, contains('Dry "remnants"'));
    expect(read.footnotes, '[791] A note');
    expect(read.version, '1.0.0');
    expect(await shelf.installedBytes(), greaterThan(100000));

    await shelf.remove(key);
    expect(await shelf.installed(), isEmpty);
    expect(await shelf.surah(key, 18), isNull);
  });

  test(
    'it is still there after the app is closed and opened offline',
    () async {
      await library(_Site(csv: _csv())).download(key);
      await Hive.close();
      Hive.init(folder.path);
      final read = await TafsirService(
        library: library(_Site(down: true)),
      ).forVerse(editionId: 'qe.mokhtasar', surahNumber: 18, verseNumber: 45);
      expect(read!.text, contains('Dry "remnants"'));
      expect(read.footnotes, '[791] A note');
      expect(read.version, '1.0.0');
    },
  );

  test('a failed update leaves the copy that was there', () async {
    final site = _Site(csv: _csv());
    final shelf = library(site);
    await shelf.download(key);
    site
      ..version = '2.0.0'
      ..csv = _csv(drop: 40);
    await expectLater(shelf.download(key), throwsFormatException);
    expect((await shelf.installed())[key]!.version, '1.0.0');
    expect((await shelf.surah(key, 114))!, isNotEmpty);
  });

  test('if the file has moved, the API gives the same text', () async {
    final shelf = library(_Site());
    await shelf.download(key);
    expect((await shelf.surah(key, 2))![286]!.text, 'api 2:286');
  });

  test('not downloaded: one surah is read from the site, once', () async {
    final site = _Site();
    final service = TafsirService(library: library(site));
    for (final ayah in [1, 2]) {
      final read = await service.forVerse(
        editionId: 'qe.mokhtasar',
        surahNumber: 112,
        verseNumber: ayah,
      );
      expect(read!.text, 'api 112:$ayah');
    }
    expect(site.asked.where((path) => path.contains('/sura/')), hasLength(1));
  });

  test('offline with nothing downloaded is null, not a crash', () async {
    final service = TafsirService(library: library(_Site(down: true)));
    expect(
      await service.forVerse(
        editionId: 'qe.bayan',
        surahNumber: 3,
        verseNumber: 1,
      ),
      isNull,
    );
  });
}
