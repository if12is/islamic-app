import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/quran_media.dart';
import 'package:islamic_app/core/services/reciter_artwork.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/photo_credits.dart';
import 'package:islamic_app/features/broadcasts/data/recordings_catalogue.dart';
import 'package:islamic_app/features/quran/data/services/verse_reciters.dart';

/// The now-playing artwork: that every id leads to a real voice and the right
/// man's photograph, that the photographs are what the credits say they are,
/// and that anything without one keeps the cover.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final photos = ReciterArtwork.photoByVoice.values.toSet();

  /// The provider's reciter numbers and names, copied from its public list.
  final providerNames =
      (jsonDecode(
                File(
                  'test/fixtures/mp3quran_photo_reciters.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>)
          .cast<String, String>();

  Future<ui.Image> decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    return (await codec.getNextFrame()).image;
  }

  group('The map', () {
    test('every id is one the app really uses', () {
      final collections = {
        for (final collection in RecordingsCatalogue.collections) collection.id,
      };
      for (final id in ReciterArtwork.photoByVoice.keys) {
        if (id.startsWith('mp3quran:')) {
          expect(providerNames, contains(id.split(':')[1]), reason: id);
        } else if (id.startsWith('archive:')) {
          expect(collections, contains(id));
        } else {
          expect(VerseReciters.all.map((r) => r.id), contains(id));
        }
      }
    });

    test('one photograph never stands for two names', () {
      String plain(String name) => name.replaceAll(' ', '');
      for (final photo in photos) {
        final names = <String>{};
        for (final entry in ReciterArtwork.photoByVoice.entries) {
          if (entry.value != photo) {
            continue;
          }
          final id = entry.key;
          if (id.startsWith('mp3quran:')) {
            names.add(plain(providerNames[id.split(':')[1]]!));
          } else if (id.startsWith('archive:')) {
            names.add(
              plain(
                RecordingsCatalogue.collections
                    .firstWhere((c) => c.id == id)
                    .reciterAr,
              ),
            );
          } else {
            names.add(plain(VerseReciters.byId(id).nameAr));
          }
        }
        expect(names, hasLength(1), reason: '$photo: $names');
      }
    });

    test('old ids and every recording of a reciter share the photograph', () {
      expect(ReciterArtwork.photoFor('ar.husary'), 'husary');
      expect(ReciterArtwork.photoFor('ar.abdurrahmaansudais'), 'sudais');
      expect(ReciterArtwork.photoFor('mp3quran:31:31'), 'shuraim');
      expect(ReciterArtwork.photoFor('ar.minshawi'), 'minshawi');
      expect(ReciterArtwork.photoFor('mp3quran:112:10924'), 'minshawi');
      expect(ReciterArtwork.photoFor('mp3quran:51:53'), 'abdulbasit');
    });

    test('anyone else has none', () {
      for (final id in [
        'alafasy',
        'ar.alafasy',
        'mp3quran:123:123',
        'mp3quran:1210:1',
        'abdulsamad-qe',
        'archive:MakkahTaraweeh1438',
        'radio:109',
        'nobody',
        '',
      ]) {
        expect(ReciterArtwork.photoFor(id), isNull, reason: id);
      }
    });
  });

  group('The photograph files', () {
    test('every mapped one is a 512 px square WebP, and small', () async {
      var total = 0;
      for (final photo in photos) {
        final bytes = File(ReciterArtwork.assetFor(photo)).readAsBytesSync();
        total += bytes.length;
        expect(bytes.length, lessThan(100 * 1024), reason: photo);
        final image = await decode(bytes);
        expect((image.width, image.height), (512, 512), reason: photo);
      }
      expect(total, lessThan(1024 * 1024));
    });

    test('every one is credited, in the file and in the app', () {
      final credits =
          File('assets/images/reciters/CREDITS.md').readAsStringSync();
      expect({for (final c in kReciterPhotoCredits) c.photo}, photos);
      expect(kReciterPhotoCredits, hasLength(photos.length));
      for (final credit in kReciterPhotoCredits) {
        expect(credits, contains('`${credit.photo}.webp`'));
        expect(credits, contains(credit.author));
        expect(credits, contains(credit.source));
        expect(
          credit.licence,
          anyOf(
            startsWith('CC0'),
            startsWith('Public domain'),
            startsWith('CC BY 4'),
            startsWith('CC BY-SA 4'),
            'GODL-India',
          ),
        );
        expect(credit.licenceUrl, startsWith('https://'));
        expect(credit.source, startsWith('https://commons.wikimedia.org/'));
      }
    });

    test('there is no stray file in assets/images/reciters', () {
      expect(
        {
          for (final entity in Directory('assets/images/reciters').listSync())
            entity.uri.pathSegments.last,
        },
        {for (final photo in photos) '$photo.webp', 'CREDITS.md'},
      );
    });
  });

  test('the composed artwork is 512 px and carries the badge', () async {
    final source = File(ReciterArtwork.assetFor('qatami')).readAsBytesSync();
    final before = await decode(source);
    final after = await decode(await ReciterArtwork.compose(source));
    expect((after.width, after.height), (512, 512));

    final a = (await after.toByteData())!;
    final b = (await before.toByteData())!;
    int rgb(ByteData data, int x, int y) =>
        data.getUint32((y * 512 + x) * 4) >> 8;

    final gold = AppTokens.dark.gold.toARGB32() & 0xFFFFFF;
    final centre = ReciterArtwork.badgeCentre;
    // On the ring, left of the centre; and nothing changed away from it.
    expect(
      rgb(
        a,
        (centre.dx - ReciterArtwork.badgeRadius + 3).round(),
        centre.dy.round(),
      ),
      gold,
    );
    expect(rgb(a, 100, 100), rgb(b, 100, 100));
    // Inside the circle a launcher may cut the square to.
    expect(
      (centre - const ui.Offset(256, 256)).distance +
          ReciterArtwork.badgeRadius,
      lessThan(256),
    );
  });

  group('On a device', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('reciter_art');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => temp.path,
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          );
      temp.deleteSync(recursive: true);
    });

    test('a reciter with a photograph gets a versioned file', () async {
      final watch = Stopwatch()..start();
      var uri = await ReciterArtwork.uriFor('husary');
      // A slow machine may pass the patience; composing carries on.
      while (uri == null && watch.elapsed < const Duration(seconds: 10)) {
        uri = await ReciterArtwork.uriFor('husary');
      }
      final first = watch.elapsedMilliseconds;
      expect(uri, isNotNull);
      expect(uri!.pathSegments.last, ReciterArtwork.fileNameFor('husary'));
      watch.reset();
      expect(await ReciterArtwork.uriFor('husary-mujawwad'), uri);
      printOnFailure('first $first ms, cached ${watch.elapsedMilliseconds} ms');
    });

    test('an unknown reciter falls back to the cover', () async {
      final cover = await QuranMedia.coverUri();
      expect(cover, isNotNull);
      expect(await QuranMedia.artUriFor('nobody'), cover);
    });
  });
}
