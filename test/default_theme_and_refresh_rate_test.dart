import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/services/display_service.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/refresh_rate_card.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/shared/providers/refresh_rate_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];
  var rates = <int>[60, 120];

  setUp(() {
    calls.clear();
    rates = [60, 120];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DisplayService.channel, (call) async {
          calls.add(call);
          return call.method == 'refreshRates' ? rates : null;
        });
  });

  Future<ProviderContainer> start([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    await initializeThemeProvider();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  group('default theme', () {
    test('is light when nothing is stored', () async {
      final container = await start();
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    test('is light when the stored value is unknown', () async {
      final container = await start({AppConstants.themeModeKey: 'sepia'});
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    test('stays dark for someone who chose dark', () async {
      final container = await start({
        AppConstants.themeModeKey: ThemeMode.dark.toString(),
      });
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });
  });

  group('refresh rate', () {
    test('asks for the fastest rate unless 60 was chosen', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      var container = await start();
      expect(container.read(refreshRateProvider), RefreshRateMode.highest);
      expect(
        calls.singleWhere((c) => c.method == 'setRefreshRate').arguments,
        {'rate': null},
      );

      calls.clear();
      await container
          .read(refreshRateProvider.notifier)
          .setMode(RefreshRateMode.sixty);
      expect(calls.single.arguments, {'rate': 60});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(RefreshRateMode.prefsKey), '60');

      container = await start({RefreshRateMode.prefsKey: '60'});
      expect(container.read(refreshRateProvider), RefreshRateMode.sixty);
    });

    Future<void> pumpCard(WidgetTester tester) async {
      await start();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.from(AppTokens.light),
            builder:
                (context, child) => AppGlassScope(
                  lightTokens: AppTokens.light,
                  darkTokens: AppTokens.dark,
                  child: child!,
                ),
            home: const Scaffold(body: RefreshRateCard()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final cases = <String, (List<int>, TargetPlatform, String?)>{
      'offers 120 and 60 on a 120 Hz screen': (
        [60, 90, 120],
        TargetPlatform.android,
        '120',
      ),
      'names the real fastest rate': ([60, 90], TargetPlatform.android, '90'),
      'is hidden on a 60 Hz screen': ([60], TargetPlatform.android, null),
      'is hidden on iOS': ([60, 120], TargetPlatform.iOS, null),
    };

    for (final MapEntry(key: name, value: (offered, platform, fastest))
        in cases.entries) {
      testWidgets(name, (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        rates = offered;
        await pumpCard(tester);
        if (fastest == null) {
          expect(find.textContaining('refresh_rate'), findsNothing);
          expect(find.byType(Text), findsNothing);
        } else {
          expect(find.textContaining(fastest), findsWidgets);
          expect(find.textContaining('60'), findsWidgets);
        }
        debugDefaultTargetPlatformOverride = null;
      });
    }
  });
}
