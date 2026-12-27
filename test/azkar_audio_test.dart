import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/localization/app_localizations.dart';
import 'package:islamic_app/core/services/secure_http_client.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/features/azkar/data/models/azkar_models.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_details_page.dart';
import 'package:islamic_app/features/broadcasts/data/recordings_catalogue.dart';
import 'package:islamic_app/features/broadcasts/domain/broadcast.dart';
import 'package:islamic_app/features/broadcasts/domain/recording.dart';
import 'package:islamic_app/features/broadcasts/presentation/pages/broadcasts_page.dart';
import 'package:islamic_app/features/broadcasts/presentation/pages/recording_collection_page.dart';
import 'package:islamic_app/features/broadcasts/presentation/providers/radio_provider.dart';
import 'package:islamic_app/features/broadcasts/presentation/providers/recordings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Call =
    ({RecordingCollection collection, List<RecordingTrack> tracks, int index});

class _PlaySpy extends RecordingsController {
  final calls = <_Call>[];

  @override
  RecordingsState build() => const RecordingsState();

  @override
  Future<void> play(
    RecordingCollection collection,
    List<RecordingTrack> tracks,
    int index,
  ) async {
    calls.add((collection: collection, tracks: tracks, index: index));
  }

  void fail(String key) => state = RecordingsState(errorKey: key);

  @override
  void clearError() => state = const RecordingsState();
}

Widget _wrap(Widget home, _PlaySpy spy, {String language = 'ar'}) {
  return ProviderScope(
    overrides: [
      recordingsProvider.overrideWith(() => spy),
      broadcastsProvider.overrideWith((ref) async => const <Broadcast>[]),
    ],
    child: MaterialApp(
      theme: AppTheme.from(AppTokens.light),
      locale: Locale(language),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
      home: home,
    ),
  );
}

void _narrow(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _openShelf(
  WidgetTester tester,
  _PlaySpy spy, {
  String language = 'ar',
}) async {
  _narrow(tester);
  await tester.pumpWidget(
    _wrap(const BroadcastsPage(), spy, language: language),
  );
  await tester.pump();
  // At 320px the selector scrolls, and the third pill starts off screen.
  final pill = find.byIcon(Icons.album_rounded).first;
  await tester.ensureVisible(pill);
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(pill);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

final _morning = RecordingsCatalogue.azkar(AzkarSharePeriod.morning);
final _evening = RecordingsCatalogue.azkar(AzkarSharePeriod.evening);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RecordingsCatalogue.resetForTest();
  });

  group('catalogue', () {
    test('morning and evening are separate, one file per reader', () {
      expect(_morning.length, greaterThanOrEqualTo(2));
      expect(
        _evening.map((c) => c.reciterAr),
        _morning.map((c) => c.reciterAr),
      );
      final all = [..._morning, ..._evening];
      expect(all.map((c) => c.id).toSet(), hasLength(all.length));
      expect(
        all.map((c) => '${c.identifier}/${c.file}').toSet(),
        hasLength(all.length),
      );
      expect(
        RecordingsCatalogue.of(RecordingCategory.azkar),
        hasLength(all.length),
      );
      for (final c in _morning) {
        expect(c.titleAr, 'أذكار الصباح');
      }
      for (final c in _evening) {
        expect(c.titleAr, 'أذكار المساء');
      }
    });

    test(
      'a single recording is one track, known without the network',
      () async {
        for (final collection in [..._morning, ..._evening]) {
          final tracks = await RecordingsCatalogue.tracks(collection);
          final track = tracks.single;
          final uri = Uri.parse(track.url);
          expect(uri.scheme, 'https');
          expect(SecureHttpClient.isAllowedHost(uri.host), isTrue);
          expect(track.duration, greaterThan(const Duration(minutes: 5)));
          expect(track.titleAr, collection.titleAr);
          expect(RecordingsCatalogue.byId(collection.id), same(collection));
        }
      },
    );
  });

  for (final language in ['ar', 'en']) {
    testWidgets('the shelf fits 320px at 1.3x text ($language)', (
      tester,
    ) async {
      await _openShelf(tester, _PlaySpy(), language: language);

      for (final key in ['azkar_audio_morning', 'azkar_audio_evening']) {
        expect(
          find.text(AppLocalizations.translate(language, key)),
          findsWidgets,
        );
      }
      for (final collection in _morning) {
        expect(find.text(collection.reciterAr), findsWidgets);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('one tap on a row plays that recording', (tester) async {
    final spy = _PlaySpy();
    await _openShelf(tester, spy);

    final evening = _evening.first;
    // Morning rows come first, so the reader's second row is the evening one.
    final row = find.text(evening.reciterAr).at(1);
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();

    expect(spy.calls.single.collection.id, evening.id);
    expect(spy.calls.single.tracks.single.titleAr, 'أذكار المساء');
    expect(spy.calls.single.index, 0);
    expect(find.byType(RecordingCollectionPage), findsNothing);
  });

  testWidgets('with no network the shelf stays and says so', (tester) async {
    final spy = _PlaySpy();
    await _openShelf(tester, spy);

    spy.fail('audio_no_network');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text(AppLocalizations.translate('ar', 'audio_no_network')),
      findsOneWidget,
    );
    expect(find.text(_morning.first.reciterAr), findsWidgets);
    // Let the toast leave, so no timer outlives the test.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('the evening azkar page offers the evening readers', (
    tester,
  ) async {
    final spy = _PlaySpy();
    _narrow(tester);
    await tester.pumpWidget(
      _wrap(
        AzkarDetailsPage(
          category: AzkarCategory(
            id: 'evening',
            nameAr: 'أذكار المساء',
            nameEn: 'Evening',
            azkar: const [],
          ),
        ),
        spy,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.headphones_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_evening.first.reciterAr));
    await tester.pumpAndSettle();

    expect(spy.calls.single.collection.id, _evening.first.id);
    expect(find.byType(RecordingCollectionPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
