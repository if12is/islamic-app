import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/share/share_background.dart';
import 'package:islamic_app/core/share/share_studio.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_share_page.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  Widget host(AzkarShareSet set) => ProviderScope(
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
      home: AzkarSharePage(set: set),
    ),
  );

  testWidgets('the share page fits a narrow phone, for a list and for one dua', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(AzkarShareSet.period(AzkarSharePeriod.morning)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(ShareStudio), findsOneWidget);
    expect(find.text('أذكار الصباح'), findsWidgets);

    await tester.pumpWidget(
      host(
        const AzkarShareSet(
          title: 'دعاء للرزق',
          items: [
            ShareableZikr(
              id: 'dua:rizq:1',
              text:
                  'اللَّهُمَّ اكْفِنِي بِحَلَالِكَ عَنْ حَرَامِكَ وَأَغْنِنِي بِفَضْلِكَ عَمَّنْ سِوَاكَ',
              count: 3,
              reference: 'رواه الترمذي',
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('دعاء للرزق'), findsWidgets);
  });

  testWidgets('a first-time evening card opens on the dusk crescent', (
    tester,
  ) async {
    final evening = AzkarSharePage.firstStyle(
      AzkarShareSet.period(AzkarSharePeriod.evening),
    );
    expect(evening.background, const ShareBackground.photo('P05'));
    final morning = AzkarSharePage.firstStyle(
      AzkarShareSet.period(AzkarSharePeriod.morning),
    );
    expect(morning.background, const ShareBackground.photo('P02'));
  });
}
