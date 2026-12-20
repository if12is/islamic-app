import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/localization/app_localizations.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/haramain/presentation/pages/haramain_imams_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/design_gallery_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/seasonal_settings_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/settings_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/storage_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/zakat_page.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The redesigned "settings and the rest" pages, mounted the way the app
/// mounts them, in both languages and themes, on a cramped phone with large
/// text and on an ordinary one. A single overflow stripe fails the test.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  Widget host(
    Widget page, {
    required bool arabic,
    required bool dark,
    ProviderContainer? container,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    final app = MaterialApp(
      theme: AppTheme.from(light),
      darkTheme: AppTheme.from(night),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(arabic ? 'ar' : 'en'),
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
      home: page,
    );
    return container == null
        ? ProviderScope(child: app)
        : UncontrolledProviderScope(container: container, child: app);
  }

  final pages = <String, Widget Function()>{
    'settings': () => const SettingsPage(),
    'storage': () => const StoragePage(),
    'zakat': () => const ZakatPage(),
    'seasonal': () => const SeasonalSettingsPage(),
    'gallery': () => const DesignGalleryPage(),
    'haramain': () => const HaramainImamsPage(),
  };

  final sizes = <String, (Size, double)>{
    'tight 320 @1.3x': (const Size(320, 640), 1.3),
    'phone 390': (const Size(390, 844), 1.0),
  };

  for (final entry in pages.entries) {
    for (final size in sizes.entries) {
      for (final arabic in [true, false]) {
        for (final dark in [false, true]) {
          final name =
              '${entry.key} · ${size.key} · ${arabic ? 'ar' : 'en'} · '
              '${dark ? 'dark' : 'light'}';
          testWidgets(name, (tester) async {
            tester.view.physicalSize = size.value.$1;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(
              MediaQuery(
                data: MediaQueryData(
                  size: size.value.$1,
                  textScaler: TextScaler.linear(size.value.$2),
                ),
                child: host(entry.value(), arabic: arabic, dark: dark),
              ),
            );
            // The staggered entrance and the page's own loads.
            await tester.pump(const Duration(milliseconds: 100));
            await tester.pump(const Duration(milliseconds: 900));

            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  testWidgets('settings: the grouped sections are all there', (tester) async {
    // The seasonal-look row now sits in Appearance, above the data section.
    tester.view.physicalSize = const Size(390, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(const SettingsPage(), arabic: true, dark: false),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    String ar(String key) => AppLocalizations.translate('ar', key);
    for (final key in const [
      'settings_section_notifications',
      'settings_section_prayer',
      'settings_section_appearance',
      'settings_section_tools',
      'settings_section_data',
      'glass_section_title',
    ]) {
      expect(find.text(ar(key)), findsWidgets, reason: key);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'settings: the method sheet lists the authorities and saves one',
    (tester) async {
      tester.view.physicalSize = const Size(390, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        host(
          const SettingsPage(),
          arabic: true,
          dark: false,
          container: container,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));

      String ar(String key) => AppLocalizations.translate('ar', key);
      await tester.tap(find.text(ar('calculation_method')).first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text(ar('calc_method_makkah')), findsWidgets);
      await tester.tap(find.text(ar('calc_method_makkah')).first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      expect(container.read(prayerMethodProvider), 4);
      expect(tester.takeException(), isNull);
    },
  );
}
