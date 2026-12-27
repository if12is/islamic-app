import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/distribution.dart';
import '../utils/app_logger.dart';
import 'code_push.dart';
import 'crash_scrubber.dart';

/// Where reports go. The app talks to this, and tests stand in for it.
abstract class CrashBackend {
  /// Throws when this build carries no Firebase configuration.
  Future<void> initialize();
  Future<void> setCollectionEnabled(bool enabled);
  Future<void> deleteUnsentReports();
  Future<void> record(String error, StackTrace? stack, {required bool fatal});
  Future<void> setKey(String key, Object value);
}

class FirebaseCrashBackend implements CrashBackend {
  const FirebaseCrashBackend();

  FirebaseCrashlytics get _crashlytics => FirebaseCrashlytics.instance;

  @override
  Future<void> initialize() async {
    // No options: they come from google-services.json, when the build had one.
    await Firebase.initializeApp();
  }

  @override
  Future<void> setCollectionEnabled(bool enabled) =>
      _crashlytics.setCrashlyticsCollectionEnabled(enabled);

  @override
  Future<void> deleteUnsentReports() => _crashlytics.deleteUnsentReports();

  @override
  Future<void> record(String error, StackTrace? stack, {required bool fatal}) =>
      _crashlytics.recordError(error, stack, fatal: fatal);

  @override
  Future<void> setKey(String key, Object value) =>
      _crashlytics.setCustomKey(key, value);
}

/// Crash reports through Firebase Crashlytics.
///
/// Dormant unless the build is a release on Android or iOS that was given a
/// Firebase configuration. Nothing here may delay or break a launch, and
/// nothing about the person is attached: see [CrashScrubber].
class CrashReporting {
  CrashReporting({CrashBackend? backend, bool? supported})
    : _backend = backend ?? const FirebaseCrashBackend(),
      _supported = supported ?? _isSupportedBuild;

  static CrashReporting instance = CrashReporting();

  /// Device preference; on until switched off.
  static const String prefsKey = 'crash_reports_enabled';

  /// A launch never sends more than this many reports.
  static const int maxReports = 20;

  static const Duration _initTimeout = Duration(seconds: 5);

  static bool get _isSupportedBuild =>
      kReleaseMode &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final CrashBackend _backend;
  final bool _supported;
  final Set<String> _seen = {};

  /// True once Firebase answered, which is when the setting is worth showing.
  final ValueNotifier<bool> configured = ValueNotifier(false);

  final ValueNotifier<bool> enabled = ValueNotifier(true);

  Future<void> start() async {
    if (!_supported) return;
    try {
      await _backend.initialize().timeout(_initTimeout);
      await _apply(await _storedChoice());
      _hook();
      configured.value = true;
    } catch (e) {
      // The ordinary case for a build made without the configuration.
      AppLogger.info('Crash reporting is off in this build: ${e.runtimeType}');
      return;
    }
    await _setKeys();
  }

  Future<void> setEnabled(bool value) async {
    enabled.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, value);
      if (configured.value) await _apply(value);
    } catch (e) {
      AppLogger.warning('Crash report choice was not applied: $e');
    }
  }

  /// Read the choice again, after a restored backup may have changed it.
  Future<void> reload() async {
    await setEnabled(await _storedChoice());
  }

  Future<bool> _storedChoice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefsKey) ?? true;
  }

  Future<void> _apply(bool value) async {
    enabled.value = value;
    await _backend.setCollectionEnabled(value);
    if (!value) await _backend.deleteUnsentReports();
  }

  /// Chain onto whatever already handles errors, so it keeps doing so.
  void _hook() {
    final previousFlutter = FlutterError.onError;
    FlutterError.onError = (details) {
      previousFlutter?.call(details);
      if (!details.silent) {
        report(details.exception, details.stack);
      }
    };

    final previousPlatform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      report(error, stack, fatal: true);
      return previousPlatform?.call(error, stack) ?? false;
    };

    AppLogger.onError = (message, error, stack) {
      report(error, stack, context: message);
    };
  }

  /// Send one error, unless it is expected, already sent this launch, or
  /// switched off. Never throws: it runs inside the error handlers.
  void report(
    Object? error,
    StackTrace? stack, {
    String? context,
    bool fatal = false,
  }) {
    if (!enabled.value || _seen.length >= maxReports) return;
    try {
      if (error != null && CrashScrubber.isExpected(error)) return;

      final text = [
        if (context != null) CrashScrubber.describeLog(context),
        if (error != null) CrashScrubber.describe(error),
      ].join(' | ');
      if (text.isEmpty) return;

      final lines = stack?.toString().split('\n') ?? const <String>[];
      // Obfuscated traces open with a header; the frames start at "#00".
      final frame = lines.firstWhere(
        (line) => line.trimLeft().startsWith('#'),
        orElse: () => '',
      );
      if (!_seen.add('$text\n$frame')) return;

      unawaited(
        _backend.record(text, stack, fatal: fatal).catchError((Object e) {
          AppLogger.warning('Crash report was not recorded: $e');
        }),
      );
    } catch (e) {
      AppLogger.warning('Crash report was not prepared: ${e.runtimeType}');
    }
  }

  Future<void> _setKeys() async {
    Future<void> set(String key, Future<Object> Function() value) async {
      try {
        await _backend.setKey(key, await value());
      } catch (e) {
        AppLogger.warning('Crash report key $key was not set: $e');
      }
    }

    await set(
      'edition',
      () async => AppDistribution.isPlayStore ? 'play' : 'github',
    );
    await set('version', () async {
      final info = await PackageInfo.fromPlatform();
      return '${info.version}+${info.buildNumber}';
    });
    await set(
      'shorebird_patch',
      () async => await CodePush.currentPatch() ?? 0,
    );
  }
}
