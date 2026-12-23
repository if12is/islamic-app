import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/quran/data/bookmark_store.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_backend.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_store.dart';
import 'package:islamic_app/features/quran/domain/entities/passage_progress.dart';
import 'package:islamic_app/features/quran/domain/entities/tilawa_event.dart';
import 'package:islamic_app/features/quran/presentation/controllers/recitation_session.dart';
import 'package:islamic_app/features/quran/presentation/pages/recitation_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/bookmarks_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reading_progress_provider.dart';
import 'package:islamic_app/features/quran/presentation/widgets/recitation_bar.dart';
import 'package:islamic_app/features/quran/presentation/widgets/recitation_layer.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Listener implements TilawaListener {
  final controller = StreamController<TilawaEvent>.broadcast();
  (int?, int?, int?)? asked;
  bool disposed = false;

  @override
  Stream<TilawaEvent> get events => controller.stream;
  @override
  Widget get view => const SizedBox.shrink();
  @override
  Future<void> load(TilawaTier tier) async =>
      controller.add(const TilawaReady('lite'));
  @override
  Future<bool> start({int? surah, int? fromAyah, int? toAyah}) async {
    asked = (surah, fromAyah, toAyah);
    controller.add(const TilawaListening());
    return true;
  }

  @override
  Future<void> stop() async => controller.add(const TilawaDone([]));
  @override
  Future<void> dispose() async => disposed = true;
}

class _Backend implements TilawaBackend {
  _Backend({this.installed = TilawaTier.lite});

  final TilawaTier? installed;
  final listener = _Listener();

  @override
  bool get isSupported => true;
  @override
  Future<TilawaTier?> installedTier() async => installed;
  @override
  Future<bool> isInstalled(TilawaTier tier) async => true;
  @override
  Future<void> preferTier(TilawaTier tier) async {}
  @override
  Stream<TilawaDownloadProgress> download(TilawaTier tier) =>
      const Stream.empty();
  @override
  void cancelDownload() {}
  @override
  int totalBytesFor(TilawaTier tier) => 50000000;
  @override
  TilawaListener createListener() => listener;
}

class _NoBookmarks extends BookmarksNotifier {
  @override
  Future<List<QuranBookmark>> build() async => const [];
}

class _NoProgress extends ReadingProgressNotifier {
  @override
  Future<ReadingSummary> build() async => ReadingSummary.empty;
  @override
  Future<void> recordPage(int page) async {}
  @override
  Future<void> addMinutes(int minutes) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'reader_tour_dismissed': true});
    await initializeThemeProvider();
  });

  const passage = RecitationPassage(114, 1, 6);

  Widget host(
    _Backend backend, {
    RecitationPassage? recite = passage,
    double textScale = 1,
    bool dark = false,
  }) => ProviderScope(
    overrides: [
      tilawaBackendProvider.overrideWithValue(backend),
      bookmarksProvider.overrideWith(_NoBookmarks.new),
      readingProgressProvider.overrideWith(_NoProgress.new),
    ],
    child: MaterialApp(
      theme: AppTheme.from(dark ? AppTokens.dark : AppTokens.light),
      locale: const Locale('ar'),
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
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: AppGlassScope(
              lightTokens: dark ? AppTokens.dark : AppTokens.light,
              darkTokens: AppTokens.dark,
              child: child!,
            ),
          ),
      home: SurahReaderPage(surahNumber: 114, initialVerse: 1, recite: recite),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  TilawaPosition at(int ayah, int word) => TilawaPosition(
    state: TrackState.locked,
    expected: WordPosition(114, ayah, word),
    observed: WordPosition(114, ayah, word),
    spanStart: const WordPosition(114, 1, 1),
    spanEnd: WordPosition(114, ayah, word),
    confidence: 1,
  );

  RecitationSession session(WidgetTester tester) =>
      tester.widget<RecitationBar>(find.byType(RecitationBar)).session;

  test('each word covers exactly itself in the page text', () {
    for (final (surah, ayah) in [(2, 255), (18, 45), (114, 4), (36, 1)]) {
      final text = QuranLocalService.verseText(surah, ayah);
      final words = RecitationWord.of(text, offset: 7, firstIndex: 3);
      final expected = PassageProgress.splitWords(text);
      expect(words, hasLength(expected.length));
      for (final (i, word) in words.indexed) {
        expect(word.index, 3 + i);
        // A stop mark may trail the word; the word itself comes first.
        expect(
          text.substring(word.start - 7, word.end - 7),
          startsWith(expected[i]),
        );
      }
    }
  });

  testWidgets('the surah stays on the page and is recited there', (
    tester,
  ) async {
    final backend = _Backend();
    await tester.pumpWidget(host(backend));
    await settle(tester);

    expect(find.byType(SurahReaderPage), findsOneWidget);
    expect(find.byType(RecitationPage), findsNothing);
    expect(find.byType(RecitationLayer), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('ابدأ التسميع'));
    await settle(tester);
    expect(backend.listener.asked, (114, 1, 6));

    // Reciting repaints the cover; it must not lay the surah out again.
    final paragraph =
        tester.widget<RecitationLayer>(find.byType(RecitationLayer)).child;
    backend.listener.controller.add(at(2, 1));
    await settle(tester);
    expect(session(tester).progress!.heardCount, greaterThan(2));
    expect(
      identical(
        tester.widget<RecitationLayer>(find.byType(RecitationLayer)).child,
        paragraph,
      ),
      isTrue,
    );

    await tester.tap(find.bySemanticsLabel('إيقاف'));
    await settle(tester);
    expect(session(tester).summary, isNotNull);
  });

  testWidgets('the bar changing height tells the header nothing', (
    tester,
  ) async {
    final backend = _Backend();
    await tester.pumpWidget(host(backend));
    await settle(tester);
    // What the glass header listens to, to know if text is behind it.
    final heard = <ScrollMetrics>[];
    ScrollNotificationObserver.of(
      tester.element(find.byType(RecitationBar)),
    ).addListener((n) => heard.add(n.metrics));

    backend.listener.controller.add(
      const TilawaFailure(
        stage: 'load',
        name: TilawaFailure.pageGone,
        message: 'crashed',
      ),
    );
    await settle(tester);
    expect(find.textContaining('توقّف المستمع'), findsOneWidget);
    expect(heard, isEmpty);
  });

  testWidgets('a hint shows the next word without crediting it', (
    tester,
  ) async {
    final backend = _Backend();
    await tester.pumpWidget(host(backend));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('ابدأ التسميع'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('أظهر الكلمة التالية'));
    await settle(tester);
    expect(session(tester).peeked, {0});
    expect(session(tester).progress!.heardCount, 0);
  });

  testWidgets('closing gives the reading page back and frees the engine', (
    tester,
  ) async {
    final backend = _Backend();
    await tester.pumpWidget(host(backend));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('إغلاق التسميع'));
    await settle(tester);
    expect(find.byType(RecitationBar), findsNothing);
    expect(find.byType(RecitationLayer), findsNothing);
    expect(backend.listener.disposed, isTrue);
  });

  testWidgets('from the toolbar: a passage to choose, on the same page', (
    tester,
  ) async {
    final backend = _Backend();
    await tester.pumpWidget(host(backend, recite: null));
    await settle(tester);
    await tester.tap(find.text('تسميع'));
    await settle(tester);
    expect(find.byType(RecitationBar), findsOneWidget);
    expect(session(tester).passage, passage);
    await tester.tap(find.text('هذه الآية'));
    await settle(tester);
    expect(session(tester).passage, const RecitationPassage(114, 1, 1));
  });

  for (final width in [320.0, 412.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'fits $width ${dark ? 'dark' : 'light'} at 1.3x, all states',
        (tester) async {
          tester.view.physicalSize = Size(width, 780);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final asks = _Backend(installed: null);
          await tester.pumpWidget(host(asks, textScale: 1.3, dark: dark));
          await settle(tester);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox());
          final backend = _Backend();
          await tester.pumpWidget(host(backend, textScale: 1.3, dark: dark));
          await settle(tester);
          await tester.tap(find.bySemanticsLabel('ابدأ التسميع'));
          await settle(tester);
          backend.listener.controller.add(at(3, 2));
          await settle(tester);
          await tester.tap(find.bySemanticsLabel('إيقاف'));
          await settle(tester);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
