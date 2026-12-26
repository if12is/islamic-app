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
import 'package:islamic_app/features/quran/domain/tajweed_palette.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/bookmarks_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reader_settings_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reading_progress_provider.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Audio extends QuranAudioController {
  @override
  QuranAudioState build() => const QuranAudioState();

  void recite(String key) =>
      state = QuranAudioState(queue: [key], currentIndex: 0, playing: true);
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

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<_Audio> open(
    WidgetTester tester,
    ReaderTheme theme, {
    required bool tajweed,
  }) async {
    SharedPreferences.setMockInitialValues({
      'reader_tour_dismissed': true,
      AppConstants.readerSettingsKey: jsonEncode({
        'theme': theme.name,
        'showTajweed': tajweed,
      }),
    });
    await initializeThemeProvider();
    final audio = _Audio();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quranAudioProvider.overrideWith(() => audio),
          bookmarksProvider.overrideWith(_NoBookmarks.new),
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
              (context, child) => AppGlassScope(
                lightTokens: AppTokens.light,
                darkTokens: AppTokens.dark,
                child: child!,
              ),
          home: const SurahReaderPage(surahNumber: 113),
        ),
      ),
    );
    await settle(tester);
    return audio;
  }

  /// The runs of one verse: what sits between its anchor and the next one,
  /// without the verse marker.
  List<TextSpan> runsOf(WidgetTester tester, int ayah) {
    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      final children = (rich.text as TextSpan).children;
      if (children == null || children.whereType<WidgetSpan>().isEmpty) {
        continue;
      }
      var at = 0;
      final runs = <TextSpan>[];
      for (final span in children) {
        if (span is WidgetSpan) {
          at++;
        } else if (at == ayah && !(span as TextSpan).text!.startsWith('﴿')) {
          runs.add(span);
        }
      }
      return runs;
    }
    fail('no verse paragraph on the page');
  }

  List<String?> textsOf(List<TextSpan> runs) => [for (final r in runs) r.text];

  for (final theme in [ReaderTheme.light, ReaderTheme.dark]) {
    final isDark = theme == ReaderTheme.dark;

    testWidgets('the verse being recited keeps its tajweed, ${theme.name}', (
      tester,
    ) async {
      final audio = await open(tester, theme, tajweed: true);
      final quiet = runsOf(tester, 4);

      audio.recite('113:4');
      await settle(tester);
      final playing = runsOf(tester, 4);

      expect(textsOf(playing), textsOf(quiet));
      expect(
        [for (final r in playing) r.style!.color],
        [for (final r in quiet) r.style!.color],
      );

      final palette = ReaderSettings.paletteOf(
        theme,
        tester.element(find.byType(SurahReaderPage)),
      );
      final rules = TajweedPalette.forGround(isDark: isDark);
      final ruleColours = {for (final r in TajweedPalette.keyOrder) rules.of(r)};
      final seen = {for (final r in playing) r.style!.color};
      expect(seen.intersection(ruleColours).length, greaterThanOrEqualTo(3));
      // Everything without a rule is the page's ink, never the playing gold.
      expect(seen.difference(ruleColours), {palette.text});
      // The tint is what marks the verse.
      for (final run in playing) {
        expect(run.style!.backgroundColor, palette.highlight);
      }
    });
  }

  testWidgets('without tajweed the recited verse is still inked', (
    tester,
  ) async {
    final audio = await open(tester, ReaderTheme.light, tajweed: false);
    audio.recite('113:4');
    await settle(tester);
    final palette = ReaderSettings.paletteOf(
      ReaderTheme.light,
      tester.element(find.byType(SurahReaderPage)),
    );
    expect(
      {for (final r in runsOf(tester, 4)) r.style!.color},
      {palette.playingInk},
    );
  });
}
