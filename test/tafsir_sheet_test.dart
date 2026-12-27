import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_cards.dart';
import 'package:islamic_app/core/widgets/app_controls.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/app_overlays.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/data/services/tafsir_service.dart';
import 'package:islamic_app/features/quran/domain/word_meaning.dart';
import 'package:islamic_app/features/quran/presentation/providers/tafsir_library_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/tafsir_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/word_meanings_provider.dart';
import 'package:islamic_app/features/quran/presentation/widgets/tafsir_sheet.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoLibrary extends TafsirLibraryNotifier {
  @override
  Map<String, LibraryEntry> build() => const {};
}

const double _inset = 48;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    double width = 390,
    double textScale = 1,
    Locale locale = const Locale('ar'),
    Future<void> Function(BuildContext)? show,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: _inset);
    tester.view.padding = const FakeViewPadding(bottom: _inset);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tafsirTextProvider.overrideWith(
            (ref, request) async =>
                TafsirText(List.filled(60, 'تفسير الآية').join(' ')),
          ),
          wordMeaningsProvider.overrideWith((ref) async => WordMeanings.empty),
          tafsirLibraryProvider.overrideWith(_NoLibrary.new),
        ],
        child: MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          locale: locale,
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
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => Center(
                    child: TextButton(
                      onPressed:
                          () =>
                              show == null
                                  ? TafsirSheet.show(
                                    context,
                                    QuranLocalService.verse(112, 1),
                                  )
                                  : show(context),
                      child: const Text('open'),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  ScrollPosition sheetList(WidgetTester tester) =>
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;

  /// Drag the sheet up to full, then read down to the end of it.
  Future<void> toTheEnd(WidgetTester tester) async {
    await tester.dragFrom(const Offset(150, 600), const Offset(0, -500));
    await settle(tester);
    for (var i = 0; i < 3; i++) {
      final list = sheetList(tester);
      list.jumpTo(list.maxScrollExtent);
      await settle(tester);
    }
  }

  /// Large text pushes the row below the fold of the half-open sheet.
  Future<void> toTheRow(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      if (find.byType(AppChipRow).evaluate().isNotEmpty) {
        break;
      }
      final list = sheetList(tester);
      list.jumpTo(list.pixels + 150);
      await tester.pump();
    }
    await Scrollable.ensureVisible(
      tester.element(find.byType(AppChipRow)),
      alignment: 0.5,
    );
    await settle(tester);
  }

  Finder chips() => find.byType(AppChip);

  Rect chipRect(WidgetTester tester, int index) =>
      tester.getRect(chips().at(index));

  for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
    group('at ${width.toInt()} px, text x$scale', () {
      testWidgets('the editions row runs edge to edge of the sheet, the first '
          'one in line with the page', (tester) async {
        await open(tester, width: width, textScale: scale);
        await toTheRow(tester);
        final row = tester.getRect(find.byType(AppChipRow));
        // The content as a whole spans the sheet; the rest of it keeps the
        // page padding, the row does not.
        final sheet = tester.getRect(find.byType(TafsirSheet));
        expect(row.left, closeTo(sheet.left, 0.5));
        expect(row.right, closeTo(sheet.right, 0.5));
        // Arabic: the first chip starts at the right.
        expect(
          chipRect(tester, 0).right,
          closeTo(sheet.right - AppSpacing.page, 0.5),
        );
        final list = tester.widget<SingleChildScrollView>(
          find.descendant(
            of: find.byType(AppChipRow),
            matching: find.byType(SingleChildScrollView),
          ),
        );
        expect(list.clipBehavior, Clip.none);
        final chip = chipRect(tester, 0);
        expect(chip.top - row.top, greaterThanOrEqualTo(4));
        expect(row.bottom - chip.bottom, greaterThanOrEqualTo(4));
        expect(tester.takeException(), isNull);
      });

      testWidgets('the last card ends above the system bar', (tester) async {
        await open(tester, width: width, textScale: scale);
        await toTheEnd(tester);
        final last = tester.getRect(find.byType(AppCard).last);
        expect(last.bottom, lessThanOrEqualTo(800 - _inset - AppSpacing.md));
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('the cards keep the page padding', (tester) async {
    await open(tester);
    final sheet = tester.getRect(find.byType(TafsirSheet));
    final card = tester.getRect(find.byType(AppCard).first);
    expect(card.left, closeTo(sheet.left + AppSpacing.page, 0.5));
    expect(card.right, closeTo(sheet.right - AppSpacing.page, 0.5));
  });

  testWidgets('half open, the list already ends above the system bar', (
    tester,
  ) async {
    await open(tester);
    expect(
      tester.getRect(find.byType(ListView)).bottom,
      lessThanOrEqualTo(800 - _inset + 0.5),
    );
  });

  testWidgets('the last chip lines up with the page too', (tester) async {
    await open(tester, width: 320, locale: const Locale('en'));
    final position =
        tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byType(AppChipRow),
                matching: find.byType(Scrollable),
              ),
            )
            .position;
    position.jumpTo(position.maxScrollExtent);
    await settle(tester);
    final card = tester.getRect(find.byType(AppCard).first);
    final count = TafsirService.editions.length;
    expect(chipRect(tester, count - 1).right, closeTo(card.right, 0.5));
  });

  testWidgets('the edition being read is brought into view', (tester) async {
    final last = TafsirService.editions.last;
    SharedPreferences.setMockInitialValues({'quran_tafsir_edition': last.id});
    await initializeThemeProvider();
    await open(tester, width: 320);

    final row = tester.getRect(find.byType(AppChipRow));
    final selected = chipRect(tester, TafsirService.editions.length - 1);
    expect(selected.left, greaterThanOrEqualTo(row.left));
    expect(selected.right, lessThanOrEqualTo(row.right));
  });

  testWidgets('a choice made elsewhere is brought into view as well', (
    tester,
  ) async {
    await open(tester, width: 320);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TafsirSheet)),
    );
    await container
        .read(tafsirEditionProvider.notifier)
        .select(TafsirService.editions.last.id);
    await settle(tester);

    final row = tester.getRect(find.byType(AppChipRow));
    final selected = chipRect(tester, TafsirService.editions.length - 1);
    expect(selected.left, greaterThanOrEqualTo(row.left));
    expect(selected.right, lessThanOrEqualTo(row.right));
  });

  testWidgets('a short sheet keeps its content above the system bar', (
    tester,
  ) async {
    await open(
      tester,
      show:
          (context) => AppSheet.show<void>(
            context: context,
            builder:
                (_) => const SizedBox(
                  key: Key('content'),
                  height: 100,
                  width: double.infinity,
                ),
          ),
    );
    expect(
      tester.getRect(find.byKey(const Key('content'))).bottom,
      lessThanOrEqualTo(800 - _inset - AppSpacing.md),
    );
  });
}
