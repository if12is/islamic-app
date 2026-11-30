import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../../shared/providers/glass_settings_provider.dart';
import '../theme/app_glass_theme.dart';
import '../theme/design_tokens.dart';
import '../theme/glass_settings.dart';

/// What the glass layer of the app currently looks like, for any widget that
/// has to decide between *glass* and *solid* itself.
///
/// ```dart
/// final glass = AppGlass.of(context);
/// if (glass.isSolid) { /* flat card */ }
/// ```
///
/// Shared widgets (`AppCard`, `AppSheet`, …) already do this; page code rarely
/// needs it.
class AppGlass extends InheritedWidget {
  const AppGlass({super.key, required this.settings, required super.child});

  final GlassSettings settings;

  /// The settings in effect, or the defaults when no scope is mounted (a bare
  /// widget test).
  static GlassSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppGlass>()?.settings ??
      const GlassSettings();

  /// `GlassSurfaceStyle.solid` when the user (or "reduce transparency") asked
  /// for opaque surfaces, otherwise [preferred].
  static GlassSurfaceStyle surfaceStyleOf(
    BuildContext context, {
    GlassSurfaceStyle preferred = GlassSurfaceStyle.glass,
  }) => of(context).isSolid ? GlassSurfaceStyle.solid : preferred;

  @override
  bool updateShouldNotify(AppGlass oldWidget) =>
      oldWidget.settings != settings;
}

/// Mounts the glass system for the whole app. Place it **inside**
/// `MaterialApp.builder` (it needs `Theme` and `MediaQuery`), once.
///
/// It does four things:
///  1. builds the package theme from the tokens and the user's
///     [glassSettingsProvider] ([AppGlassTheme]) and applies it with
///     `LiquidGlassWidgets.wrap`, bridging Material's brightness;
///  2. forces "reduce transparency" on the package's accessibility scope when
///     the setting (or the solid mode) asks for it;
///  3. publishes [AppGlass] so shared widgets can pick solid vs glass;
///  4. gives Material widgets a transparent `Material` ancestor, which the
///     package requires wherever a route has no Material `Scaffold`.
class AppGlassScope extends ConsumerWidget {
  const AppGlassScope({
    super.key,
    required this.lightTokens,
    required this.darkTokens,
    required this.child,
  });

  /// The (season-dressed) token sets the two themes were built from.
  final AppTokens lightTokens;
  final AppTokens darkTokens;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);

    return AppGlass(
      settings: settings,
      child: GlassAccessibilityScope(
        reduceTransparency: settings.isSolid ? true : null,
        child: LiquidGlassWidgets.wrap(
          theme: AppGlassTheme.build(
            light: lightTokens,
            dark: darkTokens,
            settings: settings,
          ),
          brightnessResolver: Theme.maybeBrightnessOf,
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
  }
}
