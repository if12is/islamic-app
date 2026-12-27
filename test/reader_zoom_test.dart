import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/quran/data/bookmark_store.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/bookmarks_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reader_settings_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reading_progress_provider.dart';
import 'package:islamic_app/features/quran/presentation/widgets/reader_zoom.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pinching the real reader, the way a hand does it: the fingers rarely land
/// together, and the first one has often already started to scroll.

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

  Widget host({TargetPlatform? platform, Widget? home}) => ProviderScope(
    overrides: [
      bookmarksProvider.overrideWith(_NoBookmarks.new),
      readingProgressProvider.overrideWith(_NoProgress.new),
    ],
    child: MaterialApp(
      theme: AppTheme.from(AppTokens.light).copyWith(platform: platform),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder:
          (context, child) => AppGlassScope(
            lightTokens: AppTokens.light,
            darkTokens: AppTokens.dark,
            child: child!,
          ),
      home: home ?? const SurahReaderPage(surahNumber: 2),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(SurahReaderPage)),
    listen: false,
  );

  double size(WidgetTester tester) =>
      container(tester).read(readerSettingsProvider).fontSize;

  double? storedSize() {
    final raw = appPreferences.getString(AppConstants.readerSettingsKey);
    if (raw == null) return null;
    return ((jsonDecode(raw) as Map<String, dynamic>)['fontSize'] as num?)
        ?.toDouble();
  }

  Future<void> open(
    WidgetTester tester, {
    ReaderViewMode mode = ReaderViewMode.continuous,
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host());
    await settle(tester);
    if (mode != ReaderViewMode.continuous) {
      final settings = container(tester).read(readerSettingsProvider);
      await container(tester)
          .read(readerSettingsProvider.notifier)
          .update(settings.copyWith(viewMode: mode));
      await settle(tester);
    }
    expect(find.byType(ReaderZoom), findsOneWidget);
  }

  ScrollPosition position(WidgetTester tester, Axis axis) => tester
      .stateList<ScrollableState>(
        find.descendant(
          of: find.byType(ReaderZoom),
          matching: find.byType(Scrollable),
        ),
      )
      .map((state) => state.position)
      .firstWhere((p) => axisDirectionToAxis(p.axisDirection) == axis);

  Future<void> move(
    WidgetTester tester,
    TestGesture gesture,
    Offset by, {
    int steps = 8,
  }) async {
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(by / steps.toDouble());
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Two fingers that move apart (positive) or together (negative) sideways.
  Future<void> pinch(
    WidgetTester tester,
    TestGesture first,
    TestGesture second,
    double by,
  ) async {
    for (var i = 0; i < 8; i++) {
      await first.moveBy(Offset(-by / 16, 0));
      await second.moveBy(Offset(by / 16, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Every verse background on the page: non-empty once something is selected.
  bool anyVerseTinted(WidgetTester tester) {
    var tinted = false;
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span is TextSpan && span.style?.backgroundColor != null) {
          tinted = true;
        }
        return !tinted;
      });
    }
    return tinted;
  }

  Finder markers() => find.byWidgetPredicate(
    (widget) =>
        widget is SizedBox && widget.key is GlobalKey && widget.width == 0,
  );

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
  }

  testWidgets('a second finger after the first has scrolled still pinches', (
    tester,
  ) async {
    await open(tester);
    final start = size(tester);
    final first = await tester.startGesture(const Offset(150, 500), pointer: 1);
    await move(tester, first, const Offset(0, -120));
    final scrolled = position(tester, Axis.vertical).pixels;
    expect(scrolled, greaterThan(0));

    final second = await tester.startGesture(
      const Offset(250, 380),
      pointer: 2,
    );
    await pinch(tester, first, second, 100);
    expect(size(tester), greaterThan(start + 3));

    await first.up();
    await second.up();
    await settle(tester);
    await close(tester);
  });

  testWidgets('fingers landing at different times, one of them still', (
    tester,
  ) async {
    await open(tester);
    final start = size(tester);
    final first = await tester.startGesture(const Offset(150, 400), pointer: 1);
    await tester.pump(const Duration(milliseconds: 300));
    final second = await tester.startGesture(
      const Offset(250, 400),
      pointer: 2,
    );
    await tester.pump(const Duration(milliseconds: 700));
    // No jump from merely putting the second finger down.
    expect(size(tester), start);
    await move(tester, second, const Offset(80, 0));
    expect(size(tester), greaterThan(start + 3));
    await first.up();
    await second.up();
    await settle(tester);
    await close(tester);
  });

  testWidgets('a pinch in the margin, on the header and in empty space', (
    tester,
  ) async {
    await open(tester);
    for (final (a, b) in const [
      (Offset(4, 300), Offset(60, 300)), // margin
      (Offset(150, 100), Offset(250, 100)), // surah header
      (Offset(150, 682), Offset(250, 682)), // under the fade, above the toolbar
    ]) {
      container(
        tester,
      ).read(readerSettingsProvider.notifier).previewFontSize(28);
      await settle(tester);
      final start = size(tester);
      final first = await tester.startGesture(a, pointer: 1);
      final second = await tester.startGesture(b, pointer: 2);
      await move(tester, second, const Offset(30, 0));
      expect(size(tester), greaterThan(start), reason: 'pinch at $a');
      await first.up();
      await second.up();
      await settle(tester);
    }
    await close(tester);
  });

  testWidgets('pinching in shrinks, within 18 and 56', (tester) async {
    await open(tester);
    final start = size(tester);
    var first = await tester.startGesture(const Offset(80, 400), pointer: 1);
    var second = await tester.startGesture(const Offset(320, 400), pointer: 2);
    await pinch(tester, first, second, -60);
    expect(size(tester), lessThan(start));
    await pinch(tester, first, second, -170);
    expect(size(tester), 18);
    await first.up();
    await second.up();
    await settle(tester);

    first = await tester.startGesture(const Offset(190, 400), pointer: 3);
    second = await tester.startGesture(const Offset(210, 400), pointer: 4);
    await pinch(tester, first, second, 300);
    expect(size(tester), 56);
    await first.up();
    await second.up();
    await settle(tester);
    await close(tester);
  });

  testWidgets('one finger still scrolls and does not resize', (tester) async {
    await open(tester);
    final start = size(tester);
    await tester.drag(find.byType(ReaderZoom), const Offset(0, -300));
    await settle(tester);
    expect(position(tester, Axis.vertical).pixels, greaterThan(200));
    expect(size(tester), start);
    await close(tester);
  });

  testWidgets('nothing scrolls during a pinch or with the finger left over', (
    tester,
  ) async {
    await open(tester);
    await tester.drag(find.byType(ReaderZoom), const Offset(0, -600));
    await settle(tester);
    final vertical = position(tester, Axis.vertical);
    final before = vertical.pixels;

    final first = await tester.startGesture(const Offset(150, 400), pointer: 1);
    final second = await tester.startGesture(
      const Offset(250, 400),
      pointer: 2,
    );
    // Both fingers slide up together: a scroll, were it one finger.
    for (var i = 0; i < 8; i++) {
      await first.moveBy(const Offset(0, -20));
      await second.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(vertical.pixels, closeTo(before, 1));
    await first.up();
    await move(tester, second, const Offset(0, -150));
    expect(vertical.pixels, closeTo(before, 1));
    await second.up();
    await settle(tester);
    expect(vertical.pixels, closeTo(before, 1));

    // And the next single finger scrolls as usual.
    await tester.drag(find.byType(ReaderZoom), const Offset(0, -200));
    await settle(tester);
    expect(vertical.pixels, greaterThan(before + 100));
    await close(tester);
  });

  testWidgets('a single tap selects a verse, two fingers never do', (
    tester,
  ) async {
    await open(tester);
    // A point on the script itself: between the lines a tap means nothing.
    var onText = const Offset(200, 450);
    while (!tester
        .hitTestOnBinding(onText)
        .path
        .any((entry) => entry.target is TextSpan)) {
      onText += const Offset(0, 4);
      expect(onText.dy, lessThan(640), reason: 'no text to tap');
    }
    final first = await tester.startGesture(onText, pointer: 1);
    final second = await tester.startGesture(
      onText + const Offset(80, 0),
      pointer: 2,
    );
    await tester.pump(const Duration(milliseconds: 40));
    await second.up();
    await first.up();
    await settle(tester);
    expect(anyVerseTinted(tester), isFalse);

    await tester.tapAt(onText);
    await settle(tester);
    expect(anyVerseTinted(tester), isTrue);
    await close(tester);
  });

  testWidgets('the size is written once, when the fingers lift', (
    tester,
  ) async {
    await open(tester);
    final stored = storedSize();
    final first = await tester.startGesture(const Offset(150, 400), pointer: 1);
    final second = await tester.startGesture(
      const Offset(250, 400),
      pointer: 2,
    );
    await pinch(tester, first, second, 80);
    expect(storedSize(), stored);
    await first.up();
    await second.up();
    await settle(tester);
    expect(storedSize(), size(tester));
    await close(tester);
  });

  testWidgets('the verse under the fingers stays under them', (tester) async {
    await open(tester);
    await tester.drag(find.byType(ReaderZoom), const Offset(0, -1500));
    await settle(tester);

    const focalY = 400.0;
    final tops = [
      for (var i = 0; i < markers().evaluate().length; i++)
        tester.getTopLeft(markers().at(i)).dy,
    ];
    final anchor = tops.lastIndexWhere((top) => top <= focalY);
    final next = tops.indexWhere((top) => top > tops[anchor] + 0.5, anchor);
    final share = (focalY - tops[anchor]) / (tops[next] - tops[anchor]);

    final first = await tester.startGesture(
      const Offset(150, focalY),
      pointer: 1,
    );
    final second = await tester.startGesture(
      const Offset(250, focalY),
      pointer: 2,
    );
    await pinch(tester, first, second, 100);
    await first.up();
    await second.up();
    await settle(tester);

    final top = tester.getTopLeft(markers().at(anchor)).dy;
    final bottom = tester.getTopLeft(markers().at(next)).dy;
    expect(top + share * (bottom - top), closeTo(focalY, 2));
    await close(tester);
  });

  testWidgets('pages mode: pinch mid-swipe resizes and settles the page', (
    tester,
  ) async {
    await open(tester, mode: ReaderViewMode.pages);
    final start = size(tester);
    final pages = position(tester, Axis.horizontal);
    final home = pages.pixels;

    final first = await tester.startGesture(const Offset(100, 400), pointer: 1);
    // Right is forward in an Arabic book.
    await move(tester, first, const Offset(90, 0));
    expect(pages.pixels, isNot(home));

    final second = await tester.startGesture(
      const Offset(300, 400),
      pointer: 2,
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(pages.pixels, home);
    await move(tester, second, const Offset(80, 0));
    expect(size(tester), greaterThan(start + 3));
    expect(pages.pixels, home);
    await second.up();
    await move(tester, first, const Offset(150, 0));
    expect(pages.pixels, home);
    await first.up();
    await settle(tester);
    expect(pages.pixels, home);

    // One finger turns the page as before.
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
    await settle(tester);
    expect(pages.pixels, greaterThan(home));
    await close(tester);
  });

  testWidgets('the back swipe from the edge still leaves the page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(platform: TargetPlatform.iOS, home: const Scaffold()),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const SurahReaderPage(surahNumber: 2),
          ),
        );
    await settle(tester);

    // Right to left, so back starts at the right edge.
    await tester.dragFrom(const Offset(397, 400), const Offset(-320, 0));
    await settle(tester);
    expect(find.byType(SurahReaderPage), findsNothing);
    await close(tester);
  });
}
