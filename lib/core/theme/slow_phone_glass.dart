import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_logger.dart';
import 'glass_settings.dart';

/// Lightens the glass on a phone that measures slow: the package's adaptive
/// scope steps `standard` down to `minimal` (blur and rim, no shader) and
/// never back up. The verdict is remembered for this app version, a week at
/// most, so one bad reading is not for ever.
///
/// Kept out of the backup: it describes this phone, not the reader.
class SlowPhoneGlass {
  SlowPhoneGlass._();

  static const String prefsKey = 'slow_phone_glass';
  static const Duration memory = Duration(days: 7);

  /// Whether the glass is lightened on this phone right now.
  static final ValueNotifier<bool> lightened = ValueNotifier<bool>(false);

  static String _version = '';

  /// Skia and the web draw another shader, and the package's probe would take
  /// their glass away without measuring, so they are left alone.
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) &&
      ui.ImageFilter.isShaderFilterSupported;

  static Future<void> load() async {
    try {
      _version = (await PackageInfo.fromPlatform()).buildNumber;
      final prefs = await SharedPreferences.getInstance();
      lightened.value = remembered(
        prefs.getString(prefsKey),
        version: _version,
        now: DateTime.now(),
      );
    } catch (e) {
      AppLogger.debug('No remembered glass verdict: $e');
    }
  }

  static bool remembered(
    String? stored, {
    required String version,
    required DateTime now,
  }) {
    final parts = stored?.split('|') ?? const <String>[];
    if (parts.length != 2 || parts[0] != version) {
      return false;
    }
    final at = int.tryParse(parts[1]);
    if (at == null) {
      return false;
    }
    final age = now.difference(DateTime.fromMillisecondsSinceEpoch(at));
    return !age.isNegative && age < memory;
  }

  static String stamp(String version, DateTime now) =>
      '$version|${now.millisecondsSinceEpoch}';

  /// The scope's configuration for [settings], or `null` where the reader's
  /// choice stands: `premium`, solid and reduced transparency.
  static GlassAdaptiveScopeConfig? configFor(
    GlassSettings settings, {
    required bool slow,
  }) {
    if (settings.isSolid || settings.quality == GlassQualityMode.premium) {
      return null;
    }
    return GlassAdaptiveScopeConfig(
      minQuality: GlassQuality.minimal,
      maxQuality:
          settings.quality == GlassQualityMode.auto
              ? GlassQuality.premium
              : GlassQuality.standard,
      initialQuality: slow ? GlassQuality.minimal : null,
      allowStepUp: false,
      // Raster time, not the gap between frames, so a phone holding 60 on a
      // 120 Hz display is not slow. Only past 30 ms does a running app step
      // down, and past 28 ms while it warms up.
      targetFrameMs: 20,
      onDiagnostic: record,
    );
  }

  /// Keeps a verdict the scope measured. A restored one is not stamped again,
  /// so it still expires.
  static Future<void> record(GlassAdaptiveDiagnostic diagnostic) async {
    if (diagnostic.to != GlassQuality.minimal) {
      return;
    }
    lightened.value = true;
    // The package measures again after every resume; only a real step down
    // renews the memory.
    final measured =
        diagnostic.from != diagnostic.to &&
        (diagnostic.reason == GlassQualityChangeReason.warmupComplete ||
            diagnostic.reason == GlassQualityChangeReason.thermalDegradation);
    if (!measured) {
      return;
    }
    AppLogger.info('Glass lightened on this phone: $diagnostic');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, stamp(_version, DateTime.now()));
    } catch (e) {
      AppLogger.warning('Could not remember the glass verdict: $e');
    }
  }
}
