import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_backend.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_store.dart';
import 'package:islamic_app/features/quran/domain/entities/passage_progress.dart';
import 'package:islamic_app/features/quran/domain/entities/tilawa_event.dart';
import 'package:islamic_app/features/quran/presentation/pages/recitation_page.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A scripted listener: the test pushes the same [TilawaEvent]s the real
/// engine would.
class _FakeListener implements TilawaListener {
  final StreamController<TilawaEvent> controller = StreamController.broadcast();
  int starts = 0;
  int stops = 0;
  TilawaTier? loaded;

  @override
  Stream<TilawaEvent> get events => controller.stream;

  @override
  Widget get view => const SizedBox.shrink();

  @override
  Future<void> load(TilawaTier tier) async {
    loaded = tier;
    controller.add(const TilawaReady('full'));
  }

  @override
  Future<bool> start({int? surah, int? fromAyah, int? toAyah}) async {
    starts++;
    controller.add(const TilawaListening());
    return true;
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {
    await controller.close();
  }
}

class _FakeBackend implements TilawaBackend {
  _FakeBackend({this.installed = TilawaTier.full});

  final TilawaTier? installed;
  final List<_FakeListener> listeners = [];
  TilawaTier? preferred;
  final List<TilawaTier> downloads = [];

  _FakeListener get listener => listeners.last;

  @override
  bool get isSupported => true;

  @override
  Future<TilawaTier?> installedTier() async => installed;

  @override
  Future<bool> isInstalled(TilawaTier tier) async => true;

  @override
  Future<void> preferTier(TilawaTier tier) async => preferred = tier;

  @override
  Stream<TilawaDownloadProgress> download(TilawaTier tier) {
    downloads.add(tier);
    return const Stream.empty();
  }

  @override
  void cancelDownload() {}

  @override
  int totalBytesFor(TilawaTier tier) => 50 * 1024 * 1024;

  @override
  TilawaListener createListener() {
    final listener = _FakeListener();
    listeners.add(listener);
    return listener;
  }
}

TilawaPosition _at(int ayah, int word, {int fromAyah = 1}) {
  final at = WordPosition(114, ayah, word);
  return TilawaPosition(
    state: TrackState.locked,
    expected: at,
    observed: at,
    spanStart: WordPosition(114, fromAyah, 1),
    spanEnd: at,
    confidence: 1,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  final total = [
    for (var a = 1; a <= 6; a++)
      PassageProgress.splitWords(QuranLocalService.verse(114, a).text).length,
  ].fold<int>(0, (a, b) => a + b);

  Widget host(
    _FakeBackend backend, {
    String lang = 'en',
    bool dark = false,
    bool identify = false,
    Duration lagSustain = const Duration(seconds: 6),
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(night),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: Locale(lang),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder:
            (context, child) => AppGlassScope(
              lightTokens: light,
              darkTokens: night,
              child: child!,
            ),
        home:
            identify
                ? RecitationPage.identify(
                  backend: backend,
                  lagSustain: lagSustain,
                )
                : RecitationPage(
                  surahNumber: 114,
                  fromAyah: 1,
                  toAyah: 6,
                  backend: backend,
                  lagSustain: lagSustain,
                ),
      ),
    );
  }

  void viewport(WidgetTester tester, [Size size = const Size(390, 844)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> boot(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder hiddenWords() => find.bySemanticsLabel('Hidden word');

  testWidgets('the words start hidden, one pill per word', (tester) async {
    final semantics = tester.ensureSemantics();
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);

    expect(hiddenWords(), findsNWidgets(total));
    expect(find.text('Hide the words'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a word appears as it is recited; unheard words stay hidden', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);

    await tester.tap(find.bySemanticsLabel('Start reciting'));
    await tester.pump();
    final engine = backend.listener;
    expect(engine.starts, 1);

    engine.controller.add(_at(1, 4));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    // Three words are settled; the fourth is only a faint preview, not shown.
    expect(hiddenWords(), findsNWidgets(total - 3));

    // The reciter moves on to ayah 3 without the span ever covering ayah 2:
    // the words in between stay hidden (amber, "not heard").
    engine.controller.add(
      TilawaPosition(
        state: TrackState.locked,
        expected: null,
        observed: const WordPosition(114, 3, 2),
        spanStart: const WordPosition(114, 3, 1),
        spanEnd: const WordPosition(114, 3, 2),
        confidence: 1,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final stillHidden = hiddenWords().evaluate().length;
    expect(stillHidden, lessThan(total - 3));
    expect(stillHidden, greaterThan(total - 3 - 4));
    semantics.dispose();
  });

  testWidgets('a confirmed wrong word is revealed', (tester) async {
    final semantics = tester.ensureSemantics();
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);
    await tester.tap(find.bySemanticsLabel('Start reciting'));
    await tester.pump();

    backend.listener.controller.add(
      const TilawaChecker(
        id: 'w',
        state: CheckerState.confirmed,
        kind: MistakeKind.wrongWord,
        location: WordPosition(114, 4, 1),
        confidence: 0.9,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(hiddenWords(), findsNWidgets(total - 1));
    semantics.dispose();
  });

  testWidgets('switching the hiding off shows every word', (tester) async {
    final semantics = tester.ensureSemantics();
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);

    await tester.tap(find.text('Hide the words'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(hiddenWords(), findsNothing);
    // The first-letter switch only makes sense while words are hidden.
    expect(find.text('First-letter hint'), findsNothing);
    semantics.dispose();
  });

  testWidgets('the first-letter hint switch appears with hiding', (
    tester,
  ) async {
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);
    expect(find.text('First-letter hint'), findsOneWidget);
  });

  testWidgets(
    'the end of a session shows an honest summary and recites again',
    (tester) async {
      viewport(tester, const Size(390, 1400));
      final backend = _FakeBackend();
      await tester.pumpWidget(host(backend));
      await boot(tester);
      await tester.tap(find.bySemanticsLabel('Start reciting'));
      await tester.pump();

      backend.listener.controller
        ..add(_at(2, 2))
        ..add(
          const TilawaDone([
            TilawaMistake(MistakeKind.wrongWord, WordPosition(114, 4, 1)),
          ]),
        );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('This session'), findsOneWidget);
      expect(find.text('Check this word'), findsWidgets);
      expect(find.textContaining('A mirror, not a judge'), findsOneWidget);

      await tester.ensureVisible(find.text('Recite again'));
      // Scroll the button clear of the floating mic.
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump();
      await tester.tap(find.text('Recite again'));
      await tester.pump();
      expect(backend.listener.starts, 2);
      expect(find.text('This session'), findsNothing);
    },
  );

  testWidgets('a laggy engine suggests Lite, and only suggests it', (
    tester,
  ) async {
    viewport(tester, const Size(390, 1400));
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend, lagSustain: Duration.zero));
    await boot(tester);
    await tester.tap(find.bySemanticsLabel('Start reciting'));
    await tester.pump();

    expect(find.text('Use Lite'), findsNothing);
    backend.listener.controller.add(const TilawaLevel(-30, 4200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Your phone is a little behind you'), findsOneWidget);
    // Nothing switched by itself.
    expect(backend.listeners, hasLength(1));
    expect(backend.preferred, isNull);

    await tester.tap(find.text('Not now'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Your phone is a little behind you'), findsNothing);
  });

  testWidgets('choosing Lite swaps the listener and remembers the choice', (
    tester,
  ) async {
    viewport(tester, const Size(390, 1400));
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend, lagSustain: Duration.zero));
    await boot(tester);
    await tester.tap(find.bySemanticsLabel('Start reciting'));
    await tester.pump();
    backend.listener.controller.add(const TilawaLevel(-30, 4200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Use Lite'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(backend.preferred, TilawaTier.lite);
    expect(backend.listeners, hasLength(2));
    expect(backend.listener.loaded, TilawaTier.lite);
  });

  testWidgets('the lag indicator shows while listening', (tester) async {
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);
    await tester.tap(find.bySemanticsLabel('Start reciting'));
    await tester.pump();
    backend.listener.controller.add(const TilawaLevel(-30, 800));
    await tester.pump();
    expect(find.textContaining('Delay 0.8 s'), findsOneWidget);
  });

  testWidgets('an engine failure shows its detail text on demand', (
    tester,
  ) async {
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);

    backend.listener.controller.add(
      const TilawaFailure(
        stage: 'load',
        name: 'TilawaLoadError',
        message: 'model missing',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Listening could not start. Try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.textContaining('model missing'), findsNothing);
    await tester.tap(find.text('Details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.textContaining('load · TilawaLoadError: model missing'),
      findsOneWidget,
    );
  });

  testWidgets('when the listener’s page dies, trying again makes a new one', (
    tester,
  ) async {
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend));
    await boot(tester);
    await tester.tap(find.bySemanticsLabel('Start reciting'));
    await tester.pump();
    final dead = backend.listener;

    dead.controller.add(
      const TilawaFailure(
        stage: 'load',
        name: TilawaFailure.pageGone,
        message: 'crashed',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('The listener stopped'), findsOneWidget);
    expect(dead.controller.isClosed, isTrue);

    await tester.tap(find.text('Try again'));
    await boot(tester);
    expect(backend.listeners, hasLength(2));
    expect(backend.listener.loaded, TilawaTier.full);
    expect(find.bySemanticsLabel('Start reciting'), findsOneWidget);
  });

  testWidgets('the download card offers full and lite and starts one', (
    tester,
  ) async {
    viewport(tester);
    viewport(tester, const Size(390, 1400));
    final backend = _FakeBackend(installed: null);
    await tester.pumpWidget(host(backend));
    await boot(tester);

    expect(find.text('Download the listener'), findsOneWidget);
    expect(find.text('Full'), findsOneWidget);
    expect(find.text('Lite'), findsOneWidget);
    await tester.tap(find.text('Lite'));
    await tester.pump();
    expect(backend.downloads, [TilawaTier.lite]);
  });

  testWidgets('free recitation names the verses as they are heard', (
    tester,
  ) async {
    viewport(tester);
    final backend = _FakeBackend();
    await tester.pumpWidget(host(backend, identify: true));
    await boot(tester);

    expect(find.text('Hide the words'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Start reciting'));
    await tester.pump();
    backend.listener.controller
      ..add(
        const TilawaPosition(
          state: TrackState.locked,
          expected: null,
          observed: WordPosition(112, 1, 1),
          confidence: 1,
        ),
      )
      ..add(
        const TilawaPosition(
          state: TrackState.locked,
          expected: null,
          observed: WordPosition(112, 2, 1),
          confidence: 1,
        ),
      );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('112:1'), findsOneWidget);
    expect(find.text('112:2'), findsOneWidget);
    expect(find.text('You are at'), findsOneWidget);
  });

  group('no overflow', () {
    for (final (name, size) in [
      ('320', const Size(320, 640)),
      ('390', const Size(390, 844)),
      ('768', const Size(768, 1024)),
    ]) {
      for (final lang in ['ar', 'en']) {
        for (final dark in [false, true]) {
          testWidgets('$name $lang ${dark ? 'dark' : 'light'} 1.3x', (
            tester,
          ) async {
            viewport(tester, size);
            tester.platformDispatcher.textScaleFactorTestValue = 1.3;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            final backend = _FakeBackend();
            await tester.pumpWidget(host(backend, lang: lang, dark: dark));
            await boot(tester);
            // Idle.
            expect(tester.takeException(), isNull);

            // Mid-session, with a lag hint and a wrong word.
            final mic =
                lang == 'ar'
                    ? find.bySemanticsLabel('ابدأ التسميع')
                    : find.bySemanticsLabel('Start reciting');
            await tester.tap(mic, warnIfMissed: false);
            await tester.pump();
            backend.listener.controller
              ..add(_at(3, 1))
              ..add(const TilawaLevel(-30, 800))
              ..add(
                const TilawaChecker(
                  id: 'w',
                  state: CheckerState.confirmed,
                  kind: MistakeKind.wrongWord,
                  location: WordPosition(114, 2, 1),
                  confidence: 0.9,
                ),
              );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 700));
            expect(tester.takeException(), isNull);

            // The end, with the summary.
            backend.listener.controller.add(
              const TilawaDone([
                TilawaMistake(MistakeKind.wrongWord, WordPosition(114, 2, 1)),
                TilawaMistake(MistakeKind.omittedWord, WordPosition(114, 4, 1)),
              ]),
            );
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('download and error states at 320 wide, Arabic, 1.3x', (
      tester,
    ) async {
      viewport(tester, const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final backend = _FakeBackend(installed: null);
      await tester.pumpWidget(host(backend, lang: 'ar'));
      await boot(tester);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      final failing = _FakeBackend();
      await tester.pumpWidget(host(failing, lang: 'ar', dark: true));
      await boot(tester);
      failing.listener.controller.add(
        TilawaFailure(
          stage: 'load',
          name: 'TilawaLoadError',
          message: 'a long engine message ' * 6,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  });
}
