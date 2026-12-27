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
/// most, so one bad reading is not for ever. A second one, measured after that
/// week, stays for the version: the look does not go on changing week by week.
///
/// The verdict is kept out of the backup: it describes this phone, not the
/// reader. The [allowed] switch is the reader's choice, so it goes along.
class SlowPhoneGlass {
  SlowPhoneGlass._();

  static const String prefsKey = 'slow_phone_glass';
  static const String allowedKey = 'glass_auto_lighten';
  static const Duration memory = Duration(days: 7);

  /// Whether the glass is lightened on this phone right now.
  static final ValueNotifier<bool> lightened = ValueNotifier<bool>(false);

  /// The reader's say: off keeps the glass they chose, however it measures.
  static final ValueNotifier<bool> allowed = ValueNotifier<bool>(true);

  static String _version = '';

  /// Skia and the web draw another shader, and the package's probe would take
  /// their glass away without measuring, so they are left alone.
  static bool get supported =>
      supportedOverride ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS) &&
          ui.ImageFilter.isShaderFilterSupported);

  @visibleForTesting
  static bool? supportedOverride;

  static Future<void> load() async {
    try {
      _version = (await PackageInfo.fromPlatform()).buildNumber;
      final prefs = await SharedPreferences.getInstance();
      allowed.value = prefs.getBool(allowedKey) ?? true;
      lightened.value =
          allowed.value &&
          remembered(
            prefs.getString(prefsKey),
            version: _version,
            now: DateTime.now(),
          );
    } catch (e) {
      AppLogger.debug('No remembered glass verdict: $e');
    }
  }

  /// Turning it off brings the full glass back at once and forgets the
  /// verdict, so turning it on again measures afresh.
  static Future<void> setAllowed(bool value) async {
    if (!value) {
      lightened.value = false;
    }
    allowed.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(allowedKey, value);
      if (!value) {
        await prefs.remove(prefsKey);
      }
    } catch (e) {
      AppLogger.warning('Could not keep the glass choice: $e');
    }
  }

  static bool remembered(
    String? stored, {
    required String version,
    required DateTime now,
  }) {
    final parts = stored?.split('|') ?? const <String>[];
    if (parts.length < 2 || parts[0] != version) {
      return false;
    }
    if (parts.length == 3) {
      return parts[2] == _confirmed;
    }
    final at = int.tryParse(parts[1]);
    if (at == null) {
      return false;
    }
    final age = now.difference(DateTime.fromMillisecondsSinceEpoch(at));
    return !age.isNegative && age < memory;
  }

  static const String _confirmed = '2';

  /// The verdict to store. [previous] is what was stored before this one was
  /// measured: a verdict for the same version there makes this the second.
  static String stamp(String version, DateTime now, {String? previous}) {
    final again = previous?.split('|').first == version;
    return '$version|${now.millisecondsSinceEpoch}'
        '${again ? '|$_confirmed' : ''}';
  }

  /// The scope's configuration for [settings], or `null` where the reader's
  /// choice stands: `premium`, solid, reduced transparency, and [allowed] off.
  static GlassAdaptiveScopeConfig? configFor(
    GlassSettings settings, {
    required bool slow,
  }) {
    if (!allowed.value ||
        settings.isSolid ||
        settings.quality == GlassQualityMode.premium) {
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
    if (!allowed.value || diagnostic.to != GlassQuality.minimal) {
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
      await prefs.setString(
        prefsKey,
        stamp(_version, DateTime.now(), previous: prefs.getString(prefsKey)),
      );
    } catch (e) {
      AppLogger.warning('Could not remember the glass verdict: $e');
    }
  }
}
