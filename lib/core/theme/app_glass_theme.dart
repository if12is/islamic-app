import 'dart:ui' show Color;

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'design_tokens.dart';
import 'glass_settings.dart';

/// Turns the app's tokens and the user's [GlassSettings] into the package's
/// [GlassThemeData].
///
/// Nothing here declares a colour: every tint is derived from [AppTokens], so
/// the seasonal dressing reaches the glass exactly as it reaches the cards, and
/// the one place a palette is tuned stays `design_tokens.dart`.
///
/// The recipe, in one paragraph: **cream glass over the green ground in light
/// mode, smoked-emerald glass in dark mode**, with the brand green as the glow
/// and the accent (selected tab, primary button) and the gold reserved for the
/// things the tokens already reserve it for.
class AppGlassTheme {
  AppGlassTheme._();

  /// The package theme for the current tokens and settings.
  ///
  /// [light] and [dark] are the (possibly season-dressed) token sets; the
  /// package picks between the two variants from the resolved brightness.
  static GlassThemeData build({
    required AppTokens light,
    required AppTokens dark,
    required GlassSettings settings,
  }) {
    return GlassThemeData(
      style: _style(settings.style),
      light: _variant(light, settings),
      dark: _variant(dark, settings),
    );
  }

  static GlassStyle _style(GlassStyleMode mode) => switch (mode) {
    GlassStyleMode.ios27 => GlassStyle.ios27,
    GlassStyleMode.ios26 => GlassStyle.ios26,
  };

  /// The quality every surface is pinned to, or `null` to let each widget use
  /// its own default (premium for floating chrome, standard for the rest —
  /// with premium dropping to standard on its own wherever the engine has no
  /// Impeller shader support, such as the web).
  static GlassQuality? qualityFor(GlassSettings settings) {
    if (settings.isSolid) {
      return GlassQuality.minimal;
    }
    return switch (settings.quality) {
      GlassQualityMode.auto => null,
      GlassQualityMode.premium => GlassQuality.premium,
      GlassQualityMode.standard => GlassQuality.standard,
      GlassQualityMode.solid => GlassQuality.minimal,
    };
  }

  static GlassThemeVariant _variant(AppTokens tokens, GlassSettings settings) {
    final dark = tokens.isDark;
    final style = settings.style;
    final base = switch ((style, dark)) {
      (GlassStyleMode.ios27, false) => GlassThemeSettings.ios27Light,
      (GlassStyleMode.ios27, true) => GlassThemeSettings.ios27Dark,
      (GlassStyleMode.ios26, false) => GlassThemeSettings.ios26Light,
      (GlassStyleMode.ios26, true) => GlassThemeSettings.ios26Dark,
    };

    final i = settings.intensity;

    final GlassThemeSettings tuned;
    if (settings.isSolid) {
      // Opaque and flat: a nearly solid wash, no refraction budget at all.
      tuned = base.copyWith(
        glassColor: tokens.surfaceRaised.withValues(alpha: 0.96),
        blur: 0,
        frost: 0,
        thickness: 0,
        saturation: 1,
        chromaticAberration: 0,
        lightIntensity: 0,
        rimLight: 0.4,
        shadow: const [],
      );
    } else {
      tuned = base.copyWith(
        // The tint comes from the tokens, so the glass belongs to the page.
        glassColor: _tint(tokens, i),
        // Intensity scales how hard the surface frosts and bends.
        blur: _scaled(base.blur, i),
        frost: _scaled(base.frost, i),
        thickness: _scaled(base.thickness, 0.7 + 0.3 * i),
        rimLight: _scaled(base.rimLight, 0.6 + 0.4 * i),
      );
    }

    return GlassThemeVariant(
      settings: tuned,
      quality: qualityFor(settings),
      glowColors: GlassGlowColors.fallback.copyWith(
        primary: tokens.brand,
        secondary: tokens.gold,
        success: tokens.brand,
        warning: tokens.goldBright,
        danger: tokens.danger,
        info: tokens.brand,
        pressLight: tokens.isDark ? tokens.goldBright : tokens.surfaceRaised,
      ),
    );
  }

  /// Cream in light mode, a smoked cream-on-emerald in dark mode.
  static Color _tint(AppTokens tokens, double intensity) {
    if (tokens.isDark) {
      return tokens.ink.withValues(alpha: (0.12 * intensity).clamp(0.05, 0.3));
    }
    return tokens.surface.withValues(
      alpha: (0.55 * intensity).clamp(0.25, 0.85),
    );
  }

  static double? _scaled(double? value, double factor) =>
      value == null ? null : value * factor;
}
