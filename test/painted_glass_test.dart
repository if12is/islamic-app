import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/seasonal_settings.dart';
import 'package:islamic_app/core/services/seasonal_theme.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/glass_container.dart';
import 'package:islamic_app/core/widgets/seasonal_decor.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(SeasonalState season, {required bool inContent}) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.from(AppTokens.light),
    builder:
        (context, child) => AppGlassScope(
          lightTokens: AppTokens.light,
          darkTokens: AppTokens.dark,
          child: SeasonalDecorScope(state: season, child: child!),
        ),
    home: Scaffold(
      body: GlassContainer(inContent: inContent, child: const Text('x')),
    ),
  ),
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  const ramadan = SeasonalState(
    event: SeasonalEvent.ramadan,
    phase: SeasonalPhase.none,
    calendarEvent: SeasonalEvent.ramadan,
    mode: SeasonalMode.auto,
    offSeason: false,
  );

  testWidgets('a panel in the page reads no backdrop', (tester) async {
    await tester.pumpWidget(_app(SeasonalState.none, inContent: true));
    expect(find.byType(lg.GlassContainer), findsNothing);
  });

  testWidgets('it stays real glass over a season\'s ornaments', (tester) async {
    await tester.pumpWidget(_app(ramadan, inContent: true));
    expect(find.byType(lg.GlassContainer), findsOneWidget);
  });

  testWidgets('a floating panel is always real glass', (tester) async {
    await tester.pumpWidget(_app(SeasonalState.none, inContent: false));
    expect(find.byType(lg.GlassContainer), findsOneWidget);
  });
}
