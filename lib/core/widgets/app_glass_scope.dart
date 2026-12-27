import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../../shared/providers/glass_settings_provider.dart';
import '../theme/app_glass_theme.dart';
import '../theme/design_tokens.dart';
import '../theme/glass_settings.dart';
import '../theme/slow_phone_glass.dart';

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

  /// Glass for a floating surface that **carries text** — a sheet, the
  /// mini-player capsule: the ambient theme tinted harder (cream in light,
  /// smoked green in dark) and frosted more, so the words stay legible over
  /// whatever scrolls behind. Pass it as `settings:` to a package glass widget.
  ///
  /// Follows the style (iOS 27 / iOS 26) and the intensity setting.
  static LiquidGlassSettings denseSettingsOf(BuildContext context) {
    final tokens = context.tokens;
    final glass = of(context);
    final base =
        glass.style == GlassStyleMode.ios26
            ? LiquidGlassSettings.ios26(context)
            : LiquidGlassSettings.ios27(context);
    final strength = ((glass.intensity - 1) * 0.5 + 1).clamp(0.8, 1.2);
    // Lightened glass hardly blurs, so the page would show through the words.
    final lightened = SlowPhoneGlass.lightened.value;
    return GlassThemeSettings(
      glassColor:
          tokens.isDark
              ? tokens.surfaceRaised.withValues(
                alpha: lightened ? 0.97 : (0.78 * strength).clamp(0.5, 0.95),
              )
              : tokens.surface.withValues(
                alpha: lightened ? 0.97 : (0.86 * strength).clamp(0.5, 0.95),
              ),
      frost: 16 * glass.intensity,
    ).applyTo(base);
  }

  @override
  bool updateShouldNotify(AppGlass oldWidget) => oldWidget.settings != settings;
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
class AppGlassScope extends ConsumerStatefulWidget {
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
  ConsumerState<AppGlassScope> createState() => _AppGlassScopeState();
}

class _AppGlassScopeState extends ConsumerState<AppGlassScope>
    with WidgetsBindingObserver {
  /// Keeps the app's state when the adaptive scope comes or goes above it.
  final GlobalKey _appKey = GlobalKey();

  /// Held while the app is not in front: those frames are no evidence.
  GlassMeasurementHold? _away;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SlowPhoneGlass.allowed.addListener(_onAllowed);
  }

  void _onAllowed() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _away?.release();
      _away = null;
    } else {
      _away ??= GlassAdaptiveScope.holdMeasurement();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SlowPhoneGlass.allowed.removeListener(_onAllowed);
    _away?.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(glassSettingsProvider);
    final adaptive =
        SlowPhoneGlass.supported
            ? SlowPhoneGlass.configFor(
              settings,
              slow: SlowPhoneGlass.lightened.value,
            )
            : null;

    return AppGlass(
      settings: settings,
      child: GlassAccessibilityScope(
        reduceTransparency: settings.isSolid ? true : null,
        child: LiquidGlassWidgets.wrap(
          theme: AppGlassTheme.build(
            light: widget.lightTokens,
            dark: widget.darkTokens,
            settings: settings,
          ),
          brightnessResolver: Theme.maybeBrightnessOf,
          adaptiveQuality: adaptive != null,
          adaptiveConfig: adaptive,
          child: Material(
            key: _appKey,
            type: MaterialType.transparency,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
