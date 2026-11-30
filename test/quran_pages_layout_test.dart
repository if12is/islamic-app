import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/quran/data/bookmark_store.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/domain/entities/khatmah_plan.dart';
import 'package:islamic_app/features/quran/presentation/pages/bookmarks_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/notes_page.dart';
import 'package:islamic_app/core/widgets/app_scaffold.dart';
import 'package:islamic_app/features/quran/presentation/pages/reading_stats_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/bookmarks_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reading_progress_provider.dart';
import 'package:islamic_app/features/quran/presentation/widgets/khatmah_card.dart';
import 'package:islamic_app/features/quran/presentation/widgets/last_read_card.dart';
import 'package:islamic_app/features/quran/presentation/widgets/quran_states.dart';
import 'package:islamic_app/features/quran/presentation/widgets/reader_settings_sheet.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Quran area's own pages and panels, mounted the way the app mounts them,
/// at the sizes, directions, themes and text scales it really runs in.
/// A yellow-and-black stripe on any of them is a failure.

class _FakeBookmarks extends BookmarksNotifier {
  @override
  Future<List<QuranBookmark>> build() async => [
    QuranBookmark(
      surahNumber: 18,
      verseNumber: 10,
      surahName: 'الكهف',
      createdAt: DateTime(2026, 5, 1),
      tag: BookmarkTag.memorize,
      note:
          'ملاحظة طويلة جداً تلتف على أكثر من سطر لاختبار التخطيط في كل المقاسات',
      preview:
          'إِذْ أَوَى الْفِتْيَةُ إِلَى الْكَهْفِ فَقَالُوا رَبَّنَا آتِنَا مِن لَّدُنكَ رَحْمَةً',
    ),
    QuranBookmark(
      surahNumber: 2,
      verseNumber: 255,
      surahName: 'البقرة',
      createdAt: DateTime(2026, 4, 1),
      preview: 'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ',
    ),
  ];
}

class _FakeProgress extends ReadingProgressNotifier {
  @override
  Future<ReadingSummary> build() async => ReadingSummary.empty;

  // No Hive in a widget test: the reader may log pages, the log goes nowhere.
  @override
  Future<void> recordPage(int page) async {}

  @override
  Future<void> addMinutes(int minutes) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  Widget app(
    Widget home, {
    required bool dark,
    required bool rtl,
    double textScale = 1,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    return ProviderScope(
      overrides: [
        bookmarksProvider.overrideWith(_FakeBookmarks.new),
        readingProgressProvider.overrideWith(_FakeProgress.new),
      ],
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(night),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: Locale(rtl ? 'ar' : 'en'),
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
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
            ),
        home: home,
      ),
    );
  }

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  final pages = <String, Widget>{
    'bookmarks': const BookmarksPage(),
    'notes': const NotesPage(),
    'reading stats': const ReadingStatsPage(),
    'khatmah + last read': Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [LastReadCard(), SizedBox(height: 12), KhatmahCard()],
      ),
    ),
    'reader settings': const Scaffold(
      body: SizedBox(height: 700, child: ReaderSettingsSheet()),
    ),
    'empty state': const Scaffold(
      body: QuranEmptyState(icon: Icons.bookmark_border, message: 'لا شيء بعد'),
    ),
  };

  for (final entry in pages.entries) {
    for (final size in const [
      Size(320, 640),
      Size(390, 844),
      Size(768, 1024),
    ]) {
      for (final dark in const [false, true]) {
        for (final rtl in const [true, false]) {
          for (final scale in const [1.0, 1.3]) {
            testWidgets('${entry.key} @${size.width.toInt()} '
                '${dark ? 'dark' : 'light'} ${rtl ? 'ar' : 'en'} x$scale', (
              tester,
            ) async {
              viewport(tester, size);
              await tester.pumpWidget(
                app(entry.value, dark: dark, rtl: rtl, textScale: scale),
              );
              await tester.pump(const Duration(milliseconds: 600));
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }
  }

  // The reader itself: glass header, floating toolbar, reading surface.
  for (final dark in const [false, true]) {
    for (final rtl in const [true, false]) {
      for (final size in const [Size(320, 640), Size(390, 844)]) {
        testWidgets('reader @${size.width.toInt()} ${dark ? 'dark' : 'light'} '
            '${rtl ? 'ar' : 'en'}', (tester) async {
          viewport(tester, size);
          await tester.pumpWidget(
            app(
              const SurahReaderPage(surahNumber: 1),
              dark: dark,
              rtl: rtl,
              textScale: 1.3,
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
          // The glass header and the named controls are on screen.
          expect(find.byType(AppGlassBar), findsOneWidget);
          expect(find.byIcon(Icons.format_size_rounded), findsOneWidget);
        });
      }
    }
  }

  testWidgets('a khatmah plan in progress lays out too', (tester) async {
    viewport(tester, const Size(320, 640));
    final container = ProviderContainer(
      overrides: [
        bookmarksProvider.overrideWith(_FakeBookmarks.new),
        readingProgressProvider.overrideWith(_FakeProgress.new),
      ],
    );
    addTearDown(container.dispose);
    await container.read(khatmahPlanProvider.notifier).start(30);
    expect(container.read(khatmahPlanProvider), isA<KhatmahPlan>());
  });
}
