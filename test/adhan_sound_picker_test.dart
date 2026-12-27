import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/localization/app_localizations.dart';
import 'package:islamic_app/core/models/adhan_sound.dart';
import 'package:islamic_app/core/models/notification_preferences.dart';
import 'package:islamic_app/core/services/adhan_library.dart';
import 'package:islamic_app/core/services/saved_adhan_store.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/settings/presentation/widgets/adhan_sound_picker.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Importing a second adhan used to replace the first in the picker.
void main() {
  const channel = MethodChannel('islamic_app/adhan_sound');
  const longName =
      'A very long recording name that goes on and on, أذان طويل الاسم جدا';

  var imports = 0;
  final deleted = <String>[];
  late NotificationPreferences preferences;

  final released = <Object?>[];

  setUpAll(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  setUp(() async {
    released.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (call) async => 'Africa/Cairo',
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async {
        if (call.method == 'deleteNotificationChannel') {
          released.add(call.arguments);
        }
        return call.method == 'initialize' ? true : null;
      },
    );
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
    AdhanLibrary.resetForTest();
    imports = 0;
    deleted.clear();
    preferences = const NotificationPreferences();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'importAudioFile') {
            imports++;
            return {
              'uri': 'content://media/external_primary/audio/media/$imports',
              'title': '$longName.mp3',
            };
          }
          if (call.method == 'deleteSound') {
            deleted.add((call.arguments as Map)['uri'] as String);
          }
          return null;
        });
  });

  Future<void> open(WidgetTester tester, String language) async {
    tester.view.physicalSize = const Size(320, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          locale: Locale(language),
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
                child: AppGlassScope(
                  lightTokens: AppTokens.light,
                  darkTokens: AppTokens.dark,
                  child: child!,
                ),
              ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: StatefulBuilder(
                builder:
                    (context, setState) => AdhanSoundPicker(
                      preferences: preferences,
                      onSelected:
                          (selection) => setState(
                            () =>
                                preferences = preferences.copyWith(
                                  adhanSound: selection,
                                ),
                          ),
                      onPreferencesChanged:
                          (next) async => setState(() => preferences = next),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> importOne(WidgetTester tester, String language) async {
    final label = AppLocalizations.translate(language, 'import_adhan');
    if (find.text(label).evaluate().isEmpty) {
      await tester.tap(
        find.text(AppLocalizations.translate(language, 'adhan_own_sound')),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(label));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    // Let the toast leave.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  }

  for (final language in ['en', 'ar']) {
    testWidgets('two imports both stay, and one can be deleted ($language)', (
      tester,
    ) async {
      String tr(String key) => AppLocalizations.translate(language, key);
      await open(tester, language);

      await importOne(tester, language);
      await importOne(tester, language);

      expect(find.text(longName), findsOneWidget);
      expect(find.text('$longName (2)'), findsOneWidget);
      expect(preferences.adhanSound.uri, endsWith('/2'));
      expect(tester.takeException(), isNull);

      // The second is in use, so the dialog says what takes its place.
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).last);
      await tester.pumpAndSettle();
      expect(find.textContaining(tr('adhan_sound_rifat')), findsWidgets);
      await tester.tap(find.text(tr('delete')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      expect(find.text('$longName (2)'), findsNothing);
      expect(find.text(longName), findsOneWidget);
      expect(preferences.adhanSound.id, SavedAdhanStore.fallbackId);
      expect(deleted, ['content://media/external_primary/audio/media/2']);
      expect(released, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a custom sound chosen before the update is listed', (
    tester,
  ) async {
    preferences = const NotificationPreferences(
      adhanSound: AdhanSoundSelection(
        id: AdhanSoundSelection.customId,
        uri: 'content://media/external_primary/audio/media/9',
        title: 'Old one.mp3',
      ),
    );
    await open(tester, 'en');

    expect(find.text('Old one'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
