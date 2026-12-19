import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/app_overlays.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  for (final dark in [false, true]) {
    testWidgets('menu labels use the page tokens, not the glass default '
        '(${dark ? 'dark' : 'light'} tokens)', (tester) async {
      final tokens = dark ? AppTokens.dark : AppTokens.light;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.from(tokens),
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
            home: Scaffold(
              body: Center(
                child: AppMenuButton(
                  tooltip: 'more',
                  items: [
                    AppMenuItem(label: 'الحفظ', onTap: () {}),
                    AppMenuItem(label: 'حذف', destructive: true, onTap: () {}),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(AppMenuButton));
      await tester.pumpAndSettle();

      final label = tester.widget<Text>(find.text('الحفظ'));
      expect(label.style?.color, tokens.ink);
      final danger = tester.widget<Text>(find.text('حذف'));
      expect(danger.style?.color, tokens.danger);
    });
  }
}
