import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How much of the glass pipeline the app is allowed to spend.
///
/// The user-facing "glass mode". Stored by [id], never by index, so reordering
/// this enum cannot silently change anyone's choice.
enum GlassQualityMode {
  /// Let the platform decide: the full lens shader on an Impeller phone, the
  /// lighter single-pass shader on the web and on Skia. The default.
  auto('auto'),

  /// Always ask for the full refractive lens. Falls back to [standard] by
  /// itself wherever the engine cannot run it.
  premium('premium'),

  /// The lighter single-pass shader everywhere. Cheaper, no real refraction.
  standard('standard'),

  /// Opaque surfaces and zero shaders — for weak phones, or for anyone who
  /// simply prefers a flat interface.
  solid('solid');

  const GlassQualityMode(this.id);

  final String id;

  /// Translation key naming the mode in the settings section.
  String get labelKey => 'glass_quality_$id';

  static GlassQualityMode fromId(String? id) => values.firstWhere(
    (mode) => mode.id == id,
    orElse: () => GlassQualityMode.standard,
  );
}

/// Which generation of Apple's optics the glass imitates.
enum GlassStyleMode {
  ios27('ios27'),
  ios26('ios26');

  const GlassStyleMode(this.id);

  final String id;

  String get labelKey => 'glass_style_$id';

  static GlassStyleMode fromId(String? id) => values.firstWhere(
    (mode) => mode.id == id,
    orElse: () => GlassStyleMode.ios27,
  );
}

/// The user's glass preferences. Immutable; see `glassSettingsProvider`.
@immutable
class GlassSettings {
  const GlassSettings({
    this.quality = GlassQualityMode.standard,
    this.style = GlassStyleMode.ios27,
    this.intensity = defaultIntensity,
    this.reduceTransparency = false,
  });

  static const double minIntensity = 0.6;
  static const double maxIntensity = 1.4;
  static const double defaultIntensity = 1.0;

  /// SharedPreferences keys. All share the `glass_` prefix, which is also what
  /// `BackupService` carries, so the choice survives a restore.
  static const String qualityKey = 'glass_quality';
  static const String styleKey = 'glass_style';
  static const String intensityKey = 'glass_intensity';
  static const String reduceTransparencyKey = 'glass_reduce_transparency';

  /// Set once the stored choice has been reset to the current defaults (1.8.1:
  /// quality Standard, style iOS 27, intensity 100 %, reduce transparency off).
  static const String defaultsVersionKey = 'glass_defaults_v2';

  static const List<String> allKeys = [
    qualityKey,
    styleKey,
    intensityKey,
    reduceTransparencyKey,
  ];

  /// One time only: drops whatever was stored so every install starts from the
  /// current defaults. Called from `main()` before the first frame.
  static Future<void> migrateToCurrentDefaults(SharedPreferences prefs) async {
    if (prefs.getBool(defaultsVersionKey) == true) {
      return;
    }
    for (final key in allKeys) {
      await prefs.remove(key);
    }
    await prefs.setBool(defaultsVersionKey, true);
  }

  final GlassQualityMode quality;
  final GlassStyleMode style;

  /// Blur and tint strength, clamped to [minIntensity]..[maxIntensity].
  final double intensity;

  /// Replaces glass with frosted opaque panels, like the OS setting of the
  /// same name. Layered on top of whatever [quality] is.
  final bool reduceTransparency;

  /// Whether surfaces should be opaque and shader-free: the `solid` mode, or
  /// "reduce transparency".
  bool get isSolid => quality == GlassQualityMode.solid || reduceTransparency;

  GlassSettings copyWith({
    GlassQualityMode? quality,
    GlassStyleMode? style,
    double? intensity,
    bool? reduceTransparency,
  }) {
    return GlassSettings(
      quality: quality ?? this.quality,
      style: style ?? this.style,
      intensity: _clampIntensity(intensity ?? this.intensity),
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
    );
  }

  static double _clampIntensity(double value) =>
      value.isNaN ? defaultIntensity : value.clamp(minIntensity, maxIntensity);

  /// Reads the stored choice; anything missing or malformed falls back to the
  /// default rather than throwing, because this runs before the first frame.
  factory GlassSettings.read(SharedPreferences prefs) {
    final storedIntensity = prefs.get(intensityKey);
    return GlassSettings(
      quality: GlassQualityMode.fromId(_string(prefs, qualityKey)),
      style: GlassStyleMode.fromId(_string(prefs, styleKey)),
      intensity: _clampIntensity(
        storedIntensity is num ? storedIntensity.toDouble() : defaultIntensity,
      ),
      reduceTransparency: prefs.get(reduceTransparencyKey) == true,
    );
  }

  static String? _string(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    return value is String ? value : null;
  }

  Future<void> write(SharedPreferences prefs) async {
    await prefs.setString(qualityKey, quality.id);
    await prefs.setString(styleKey, style.id);
    await prefs.setDouble(intensityKey, intensity);
    await prefs.setBool(reduceTransparencyKey, reduceTransparency);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassSettings &&
      other.quality == quality &&
      other.style == style &&
      other.intensity == intensity &&
      other.reduceTransparency == reduceTransparency;

  @override
  int get hashCode =>
      Object.hash(quality, style, intensity, reduceTransparency);

  @override
  String toString() =>
      'GlassSettings(${quality.id}, ${style.id}, '
      'intensity: ${intensity.toStringAsFixed(2)}, '
      'reduceTransparency: $reduceTransparency)';
}
