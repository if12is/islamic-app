import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/localization/app_localizations.dart';
import 'package:islamic_app/core/services/backup_service.dart';
import 'package:islamic_app/core/services/code_push.dart';
import 'package:islamic_app/core/services/crash_reporting.dart';
import 'package:islamic_app/core/services/crash_scrubber.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/utils/app_logger.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/settings/presentation/pages/settings_page.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Backend implements CrashBackend {
  _Backend({this.hasConfig = true});

  final bool hasConfig;
  bool? collecting;
  int deletions = 0;
  final sent = <String>[];
  final keys = <String, Object>{};

  @override
  Future<void> initialize() async {
    if (!hasConfig) throw StateError('no default options');
  }

  @override
  Future<void> setCollectionEnabled(bool enabled) async => collecting = enabled;

  @override
  Future<void> deleteUnsentReports() async => deletions++;

  @override
  Future<void> record(String error, StackTrace? stack, {required bool fatal}) {
    sent.add(error);
    return Future.value();
  }

  @override
  Future<void> setKey(String key, Object value) async => keys[key] = value;
}

/// Run [body] and put the global error handlers back afterwards.
Future<void> _keepingHandlers(Future<void> Function() body) async {
  final flutter = FlutterError.onError;
  final platform = WidgetsBinding.instance.platformDispatcher.onError;
  try {
    await body();
  } finally {
    FlutterError.onError = flutter;
    WidgetsBinding.instance.platformDispatcher.onError = platform;
    AppLogger.onError = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('crash_test');
    Hive.init(hiveDir.path);
  });
  tearDownAll(() async {
    await Hive.close();
    await hiveDir.delete(recursive: true);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Fajr',
      packageName: 'com.if12is.fajr',
      version: '1.9.0',
      buildNumber: '50',
      buildSignature: '',
    );
  });
  tearDown(() => CrashReporting.instance = CrashReporting());

  group('A build without the Firebase configuration', () {
    test('is a silent no-op', () async {
      await _keepingHandlers(() async {
        final before = FlutterError.onError;
        final backend = _Backend(hasConfig: false);
        final reporting = CrashReporting(backend: backend, supported: true);

        await reporting.start();

        expect(reporting.configured.value, isFalse);
        expect(FlutterError.onError, same(before));
        expect(AppLogger.onError, isNull);
        expect(backend.collecting, isNull);
        expect(backend.keys, isEmpty);
      });
    });

    test('a debug or desktop run never touches Firebase', () async {
      final backend = _Backend();
      final reporting = CrashReporting(backend: backend);
      await reporting.start();
      expect(reporting.configured.value, isFalse);
      expect(backend.collecting, isNull);
    });
  });

  test('a configured build collects, and keeps the earlier handlers', () async {
    await _keepingHandlers(() async {
      var earlier = 0;
      FlutterError.onError = (_) => earlier++;
      final backend = _Backend();

      await CrashReporting(backend: backend, supported: true).start();
      FlutterError.onError!(FlutterErrorDetails(exception: StateError('x')));
      AppLogger.onError!('Failed to record page 41', StateError('y'), null);

      expect(backend.collecting, isTrue);
      expect(earlier, 1);
      expect(backend.sent, hasLength(2));
      expect(backend.sent.last, startsWith('Failed to record page #'));
      expect(backend.keys['edition'], 'github');
      expect(backend.keys['version'], '1.9.0+50');
      expect(backend.keys['shorebird_patch'], 0);
    });
  });

  test('switching it off stops, deletes, and is remembered', () async {
    await _keepingHandlers(() async {
      final backend = _Backend();
      final reporting = CrashReporting(backend: backend, supported: true);
      await reporting.start();

      await reporting.setEnabled(false);
      reporting.report(StateError('x'), null);

      expect(backend.collecting, isFalse);
      expect(backend.deletions, 1);
      expect(backend.sent, isEmpty);

      final next = _Backend();
      final again = CrashReporting(backend: next, supported: true);
      await again.start();
      expect(again.enabled.value, isFalse);
      expect(next.collecting, isFalse);
      expect(next.deletions, 1);
    });
  });

  test('the choice travels in the backup like other device settings', () async {
    SharedPreferences.setMockInitialValues({CrashReporting.prefsKey: false});
    final payload = await BackupService.buildPayload();
    expect((payload['settings'] as Map)[CrashReporting.prefsKey], isFalse);
  });

  group('What is sent', () {
    test('a repeated error is sent once, and a launch is capped', () {
      final backend = _Backend();
      final reporting = CrashReporting(backend: backend, supported: true);
      final stack = StackTrace.current;

      for (var i = 0; i < 5; i++) {
        reporting.report(StateError('same'), stack);
      }
      expect(backend.sent, hasLength(1));

      for (var i = 0; i < 50; i++) {
        reporting.report(StateError('different $i'), stack);
      }
      expect(backend.sent, hasLength(CrashReporting.maxReports));
    });

    test('being offline is not reported', () {
      final request = RequestOptions(path: 'https://api.aladhan.com/v1');
      for (final error in <Object>[
        const SocketException('Failed host lookup'),
        TimeoutException('slow'),
        DioException(
          requestOptions: request,
          type: DioExceptionType.connectionError,
        ),
      ]) {
        expect(CrashScrubber.isExpected(error), isTrue, reason: '$error');
      }
      expect(CrashScrubber.isExpected(StateError('bug')), isFalse);
    });

    test('query strings and coordinates are removed', () {
      final out = CrashScrubber.scrub(
        'GET https://api.aladhan.com/v1/timings?latitude=30.04442&x=1 failed at '
        '30.04442, 31.23571 lat: 30.1 city=Cairo',
      );
      expect(out, contains('https://api.aladhan.com/v1/timings'));
      for (final secret in ['?', '30.04442', '31.23571', '30.1', 'Cairo']) {
        expect(out, isNot(contains(secret)), reason: secret);
      }
    });

    test('paths, Arabic text and quoted sources are removed', () {
      expect(
        CrashScrubber.scrub(r'Cannot open C:\Users\Someone\a.json'),
        isNot(contains('Someone')),
      );
      expect(
        CrashScrubber.scrub('Cannot open /data/user/0/com.if12is.fajr/x'),
        'Cannot open <path>',
      );
      expect(
        CrashScrubber.scrub('No city مدينة نصر here'),
        'No city <text> here',
      );
      expect(
        CrashScrubber.describe(
          const FormatException('Unexpected character', 'my private note'),
        ),
        'FormatException: Unexpected character',
      );
      final dio = DioException(
        requestOptions: RequestOptions(
          path: 'https://overpass-api.de/api?data=around:30.04442,31.23571',
        ),
        type: DioExceptionType.badResponse,
      );
      expect(
        CrashScrubber.describe(dio),
        'DioException badResponse - overpass-api.de',
      );
    });
  });

  test('a test or GitHub build has no patch number', () async {
    expect(await CodePush.currentPatch(), isNull);
  });

  group('The setting', () {
    Future<void> openSettings(WidgetTester tester) async {
      await initializeThemeProvider();
      tester.view.physicalSize = const Size(390, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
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
            home: const SettingsPage(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
    }

    final title = AppLocalizations.translate('ar', 'crash_reports');

    testWidgets('is hidden when reporting is not configured', (tester) async {
      await openSettings(tester);
      expect(find.text(title), findsNothing);
    });

    testWidgets('appears when configured, and switches off', (tester) async {
      final backend = _Backend();
      final reporting = CrashReporting(backend: backend, supported: true);
      CrashReporting.instance = reporting;
      reporting.configured.value = true;
      await openSettings(tester);

      await tester.ensureVisible(find.text(title));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text(title));
      await tester.pump(const Duration(milliseconds: 600));

      expect(backend.collecting, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(CrashReporting.prefsKey), isFalse);
    });
  });
}
