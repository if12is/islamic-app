import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassPullDownButton;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/theme/slow_phone_glass.dart';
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

  Future<void> pumpPage(WidgetTester tester, Widget body) => tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.from(AppTokens.light),
        builder:
            (context, child) => AppGlassScope(
              lightTokens: AppTokens.light,
              darkTokens: AppTokens.dark,
              child: child!,
            ),
        home: const Text('first'),
        routes: {'/page': (_) => Scaffold(body: Center(child: body))},
        initialRoute: '/page',
      ),
    ),
  );

  testWidgets('back closes an open menu, and only then the page', (
    tester,
  ) async {
    await pumpPage(
      tester,
      AppMenuButton(items: [AppMenuItem(label: 'row', onTap: () {})]),
    );
    await tester.tap(find.byType(AppMenuButton));
    await tester.pumpAndSettle();
    expect(find.text('row'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('row'), findsNothing);
    expect(find.byType(AppMenuButton), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AppMenuButton), findsNothing);
  });

  testWidgets('the menu is dense where the glass was lightened', (
    tester,
  ) async {
    SlowPhoneGlass.lightened.value = true;
    addTearDown(() => SlowPhoneGlass.lightened.value = false);
    await pumpPage(
      tester,
      AppMenuButton(items: [AppMenuItem(label: 'row', onTap: () {})]),
    );
    GlassPullDownButton button() =>
        tester.widget(find.byType(GlassPullDownButton));
    expect(button().settings, isNotNull);

    SlowPhoneGlass.lightened.value = false;
    await tester.pump();
    expect(button().settings, isNull);
  });

  testWidgets('a dialog is written in the app\'s own fonts', (tester) async {
    late BuildContext page;
    await pumpPage(
      tester,
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    AppDialog.show<void>(
      context: page,
      title: 'title',
      message: 'message',
      actions: [const AppDialogAction(label: 'ok')],
    );
    await tester.pumpAndSettle();
    for (final text in ['title', 'message']) {
      expect(
        tester.widget<Text>(find.text(text)).style?.fontFamily,
        isNotNull,
      );
    }
  });
}
