import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/glass_settings.dart';
import '../../core/utils/app_logger.dart';
import 'app_providers.dart';

/// The user's glass choices — quality, style, intensity, reduce transparency —
/// persisted under `glass_*` preference keys.
///
/// Read it with `ref.watch(glassSettingsProvider)`; change it through the
/// notifier. `AppGlassScope` (mounted once in `main.dart`) turns it into the
/// package theme, so a change repaints the whole app immediately.
class GlassSettingsNotifier extends Notifier<GlassSettings> {
  @override
  GlassSettings build() {
    try {
      return GlassSettings.read(appPreferences);
    } catch (e) {
      // Preferences are not open yet (a widget test, an early read).
      AppLogger.debug('Glass settings fell back to defaults: $e');
      return const GlassSettings();
    }
  }

  Future<void> setQuality(GlassQualityMode quality) =>
      _apply(state.copyWith(quality: quality));

  Future<void> setStyle(GlassStyleMode style) =>
      _apply(state.copyWith(style: style));

  Future<void> setIntensity(double intensity) =>
      _apply(state.copyWith(intensity: intensity));

  Future<void> setReduceTransparency(bool value) =>
      _apply(state.copyWith(reduceTransparency: value));

  Future<void> reset() => _apply(const GlassSettings());

  Future<void> _apply(GlassSettings next) async {
    if (next == state) {
      return;
    }
    state = next;
    try {
      await next.write(appPreferences);
      AppLogger.info('Glass settings: $next');
    } catch (e) {
      AppLogger.warning('Could not persist glass settings: $e');
    }
  }
}

final glassSettingsProvider =
    NotifierProvider<GlassSettingsNotifier, GlassSettings>(
      GlassSettingsNotifier.new,
    );
