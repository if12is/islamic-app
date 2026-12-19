import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/share/share_background.dart';
import 'package:islamic_app/core/share/share_studio.dart';
import 'package:islamic_app/core/share/share_style.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/widgets/app_section.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/imsakiya_share_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/imsakiya_poster.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/presentation/pages/ayah_share_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/share_translation_provider.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/shared/providers/share_style_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<ImsakiyaEntry> _month() => [
  for (var day = 1; day <= 30; day++)
    ImsakiyaEntry(
      hijriDay: day,
      gregorian: DateTime(2027, 2, 7 + day),
      weekday: 'الأحد',
      imsak: '٤:٣٨ ص',
      fajr: '٤:٤٨ ص',
      maghrib: '٥:٥٣ م',
    ),
];

Widget _host(Widget home, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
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
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
      home: home,
    ),
  );
}

/// A label inside the mode selector (the table also has a column called اليوم).
Finder _mode(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is PillSelector<ImsakiyaShareMode>),
  matching: find.text(label),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  testWidgets('the verse page shows the remembered style and the translation', (
    tester,
  ) async {
    phone(tester);
    SharedPreferences.setMockInitialValues({
      ShareSurface.ayah.prefsKey: jsonEncode(
        ShareSurface.ayah.defaults
            .copyWith(
              background: const ShareBackground.photo('P05'),
              layout: ShareLayout.bottom,
              ratio: ShareRatio.story,
              showTranslation: true,
            )
            .toJson(),
      ),
    });
    await initializeThemeProvider();

    await tester.pumpWidget(
      _host(
        AyahSharePage(verse: QuranLocalService.verse(94, 5)),
        overrides: [
          shareTranslationProvider.overrideWith(
            (ref, surah) async => {
              5: 'For indeed, with hardship [will be] ease.',
            },
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(ShareStudio), findsOneWidget);
    expect(find.textContaining('hardship'), findsOneWidget);
    expect(find.text('سورة الشرح'), findsWidgets);
  });

  testWidgets(
    'a change made in the studio is what the surface opens with next time',
    (tester) async {
      phone(tester);
      await tester.pumpWidget(
        _host(AyahSharePage(verse: QuranLocalService.verse(1, 2))),
      );
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShareStudio)),
      );
      final notifier = container.read(
        shareStyleProvider(ShareSurface.ayah).notifier,
      );
      expect(notifier.hasSaved, isFalse);
      await notifier.set(
        container
            .read(shareStyleProvider(ShareSurface.ayah))
            .copyWith(
              background: const ShareBackground.simple('S06'),
              layout: ShareLayout.minimal,
            ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final prefs = await SharedPreferences.getInstance();
      final stored = ShareStyleStore.read(prefs, ShareSurface.ayah);
      expect(stored.background, const ShareBackground.simple('S06'));
      expect(stored.layout, ShareLayout.minimal);
      expect(
        ShareStyleStore.hasSaved(prefs, ShareSurface.imsakiyaMonth),
        isFalse,
      );
    },
  );

  testWidgets(
    'the imsakiya studio switches between the month, ten days and today',
    (tester) async {
      phone(tester);
      await tester.pumpWidget(
        _host(
          ImsakiyaSharePage(
            entries: _month(),
            hijriYear: 1448,
            hijriMonth: 9,
            locationLabel: 'القاهرة',
            today: 15,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_mode('الشهر كله'), findsOneWidget);

      await tester.tap(_mode('عشرة أيام'));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Three cards: one tab for each ten days.
      expect(find.text('٢١–٣٠'), findsOneWidget);

      await tester.tap(_mode('اليوم'));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('today is not offered when the month is not the current one', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      _host(
        ImsakiyaSharePage(
          entries: _month(),
          hijriYear: 1448,
          hijriMonth: 9,
          locationLabel: 'القاهرة',
        ),
      ),
    );
    await tester.pump();
    expect(_mode('اليوم'), findsNothing);
  });
}
