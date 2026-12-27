import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/utils/arabic_numerals.dart';
import 'package:islamic_app/core/widgets/app_buttons.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/app_overlays.dart';
import 'package:islamic_app/core/widgets/app_scaffold.dart';
import 'package:islamic_app/features/quran/data/bookmark_store.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/presentation/pages/bookmarks_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/bookmarks_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reader_settings_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reading_progress_provider.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassAppBar;
import 'package:shared_preferences/shared_preferences.dart';

/// The bookmarks in memory, in place of the Hive box.
class _Memory extends BookmarkStore {
  final Map<String, QuranBookmark> items = {};

  @override
  Future<List<QuranBookmark>> all() async => items.values.toList();
  @override
  Future<QuranBookmark?> find(int surahNumber, int verseNumber) async =>
      items['$surahNumber:$verseNumber'];
  @override
  Future<void> save(QuranBookmark bookmark) async =>
      items[bookmark.key] = bookmark;
  @override
  Future<void> remove(int surahNumber, int verseNumber) async =>
      items.remove('$surahNumber:$verseNumber');
}

class _NoProgress extends ReadingProgressNotifier {
  @override
  Future<ReadingSummary> build() async => ReadingSummary.empty;
  @override
  Future<void> recordPage(int page) async {}
  @override
  Future<void> addMinutes(int minutes) async {}
}

const _save = 'حفظ الآية في المرجعيات';
const _remove = 'إزالة الآية من المرجعيات';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Memory store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'reader_tour_dismissed': true});
    await initializeThemeProvider();
    store = _Memory();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    int surah = 2,
    int? verse,
    double width = 390,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookmarkStoreProvider.overrideWithValue(store),
          readingProgressProvider.overrideWith(_NoProgress.new),
        ],
        child: MaterialApp(
          theme: AppTheme.from(AppTokens.light),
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
                  lightTokens: AppTokens.light,
                  darkTokens: AppTokens.dark,
                  child: child!,
                ),
              ),
          home: SurahReaderPage(surahNumber: surah, initialVerse: verse),
        ),
      ),
    );
    await settle(tester);
  }

  /// Let the toasts and the reader's own timers run out.
  Future<void> close(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Finder button(String tooltip) => find.byWidgetPredicate(
    (widget) => widget is AppIconButton && widget.tooltip == tooltip,
  );

  Future<void> press(WidgetTester tester, String tooltip) async {
    await tester.tap(button(tooltip));
    await settle(tester);
  }

  ScrollController page(WidgetTester tester) =>
      tester
          .widget<SingleChildScrollView>(
            find.byType(SingleChildScrollView).first,
          )
          .controller!;

  testWidgets('one press saves the verse on screen, the next removes it', (
    tester,
  ) async {
    await open(tester, surah: 112);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);

    await press(tester, _save);

    expect(find.byType(BookmarksPage), findsNothing);
    expect(store.items.keys, ['112:1']);
    expect(store.items['112:1']!.tag, BookmarkTag.favorite);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    expect(
      find.text('حُفظت الآية ${toArabicDigits('1')} · الإخلاص'),
      findsOneWidget,
    );

    await press(tester, _remove);

    expect(store.items, isEmpty);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
    expect(
      find.text('أُزيلت الآية ${toArabicDigits('1')} · الإخلاص'),
      findsOneWidget,
    );
    await close(tester);
  });

  testWidgets('the icon follows the scroll, and the first visible verse is '
      'the one saved', (tester) async {
    store.items['2:1'] = QuranBookmark(
      surahNumber: 2,
      verseNumber: 1,
      surahName: 'البقرة',
      createdAt: DateTime(2026),
    );
    await open(tester);
    expect(button(_remove), findsOneWidget);

    page(tester).jumpTo(1500);
    await settle(tester);
    expect(button(_save), findsOneWidget);

    await press(tester, _save);
    expect(store.items, hasLength(2));
    final saved = store.items.values.firstWhere((b) => b.verseNumber != 1);
    expect(saved.verseNumber, greaterThan(1));
    await close(tester);
  });

  testWidgets('a selected verse outranks the top of the screen', (
    tester,
  ) async {
    await open(tester, surah: 112);
    // The reader's own tap on the third verse.
    TapGestureRecognizer? tap;
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span is TextSpan && span.text == '﴿${toArabicDigits('3')}﴾ ') {
          tap = span.recognizer as TapGestureRecognizer?;
        }
        return true;
      });
    }
    tap!.onTap!();
    await settle(tester);

    await press(tester, _save);
    expect(store.items.keys, ['112:3']);
    await close(tester);
  });

  testWidgets('page by page, it is the leaf in front that is saved', (
    tester,
  ) async {
    await open(tester);
    await ProviderScope.containerOf(
      tester.element(find.byType(SurahReaderPage)),
    ).read(readerSettingsProvider.notifier).setViewMode(ReaderViewMode.pages);
    await settle(tester);
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await settle(tester);

    await press(tester, _save);

    final leaf = QuranLocalService.versesOfPage(3);
    expect(store.items.keys, ['2:${leaf.first.numberInSurah}']);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    await close(tester);
  });

  testWidgets('a note is not lost to the button', (tester) async {
    final noted = QuranBookmark(
      surahNumber: 112,
      verseNumber: 1,
      surahName: 'الإخلاص',
      createdAt: DateTime(2025, 3, 4),
      tag: BookmarkTag.reflect,
      note: 'تأمل',
    );
    store.items[noted.key] = noted;
    await open(tester, surah: 112);

    await press(tester, _remove);
    expect(store.items, isEmpty);
    expect(find.textContaining('وملاحظتها'), findsOneWidget);
    await tester.tap(find.text('تراجع'));
    await settle(tester);
    expect(store.items['112:1']!.toJson(), noted.toJson());

    // Or by pressing the button again, after the toast has gone.
    await press(tester, _remove);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    await press(tester, _save);
    expect(store.items['112:1']!.toJson(), noted.toJson());
    await close(tester);
  });

  testWidgets('the saved toast opens the bookmarks', (tester) async {
    await open(tester, surah: 112);
    await press(tester, _save);
    await tester.tap(find.text('عرض'));
    await settle(tester);
    expect(find.byType(BookmarksPage), findsOneWidget);
    await close(tester);
  });

  testWidgets('the bookmarks page is first under More', (tester) async {
    await open(tester, surah: 112);
    await tester.tap(find.byType(AppMenuButton));
    await settle(tester);
    final item = find.text('المرجعيات');
    expect(item, findsOneWidget);
    expect(
      tester.getTopLeft(item).dy,
      lessThan(tester.getTopLeft(find.text('تدبّراتي')).dy),
    );
    await tester.tap(item);
    await settle(tester);
    expect(find.byType(BookmarksPage), findsOneWidget);
    await close(tester);
  });

  testWidgets('the header holds at 320 px with the largest text', (
    tester,
  ) async {
    await open(tester, surah: 112, width: 320, textScale: 2);
    await press(tester, _save);
    expect(store.items, hasLength(1));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('both lines of the header stay inside it at the largest text', (
    tester,
  ) async {
    await open(tester, textScale: 1.6);
    final bar = tester.getRect(find.byType(AppGlassBar));
    final place = tester.getRect(
      find.descendant(
        of: find.byType(AppGlassBar),
        matching: find.textContaining(' · '),
      ),
    );
    expect(place.bottom, lessThanOrEqualTo(bar.bottom + 0.5));
  });

  testWidgets('opening the menu does not clear the header over the text', (
    tester,
  ) async {
    await open(tester);
    final predicate =
        tester
            .widget<GlassAppBar>(find.byType(GlassAppBar))
            .notificationPredicate;
    final heard = <bool>[];
    final observer = ScrollNotificationObserver.of(
      tester.element(find.byType(AppMenuButton)),
    );
    void listen(ScrollNotification n) => heard.add(predicate(n));
    observer.addListener(listen);

    await tester.tap(find.byType(AppMenuButton));
    await settle(tester);
    expect(heard, isNot(contains(true)));
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tester.drag(find.byType(SurahReaderPage), const Offset(0, -200));
    await settle(tester);
    expect(heard, contains(true));
    observer.removeListener(listen);
  });
}
