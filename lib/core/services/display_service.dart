import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_logger.dart';

/// How fast the app asks the screen to run. Stored by [id].
enum RefreshRateMode {
  /// The fastest the screen offers at its resolution. The default.
  highest('max'),

  /// Held at 60 Hz, to save the battery.
  sixty('60');

  const RefreshRateMode(this.id);

  final String id;

  /// SharedPreferences key, also carried by `BackupService`.
  static const String prefsKey = 'display_refresh_rate';

  static RefreshRateMode read(SharedPreferences prefs) {
    final stored = prefs.get(prefsKey);
    return values.firstWhere(
      (mode) => mode.id == stored,
      orElse: () => highest,
    );
  }
}

/// What only the Android window can do: its refresh rate, and telling the
/// system which theme to paint before Flutter starts. Elsewhere every call
/// does nothing.
class DisplayService {
  DisplayService._();

  static const MethodChannel channel = MethodChannel('islamic_app/display');

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// The rates offered at the current resolution, in whole Hz.
  static Future<List<int>> refreshRates() async {
    if (!_android) {
      return const [];
    }
    try {
      return await channel.invokeListMethod<int>('refreshRates') ?? const [];
    } on MissingPluginException {
      return const [];
    } catch (e) {
      AppLogger.debug('Refresh rates unavailable: $e');
      return const [];
    }
  }

  static Future<void> setRefreshRate(RefreshRateMode mode) => _send(
    'setRefreshRate',
    {'rate': mode == RefreshRateMode.sixty ? 60 : null},
  );

  static Future<void> setNightMode({required bool dark}) =>
      _send('setNightMode', {'dark': dark});

  static Future<void> _send(String method, Map<String, Object?> args) async {
    if (!_android) {
      return;
    }
    try {
      await channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // No activity behind the engine (a test, a background isolate).
    } catch (e) {
      AppLogger.debug('Display call $method failed: $e');
    }
  }
}
