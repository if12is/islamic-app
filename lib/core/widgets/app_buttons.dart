import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../localization/app_localizations.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_glass_scope.dart';

/// How loud an [AppGlassButton] is.
enum AppButtonStyle {
  /// The screen's one primary action: brand-green glass, light label. Use at
  /// most one per screen.
  primary,

  /// The accent: gold glass with ink text. Reserved for the single hero action
  /// (the same place the gold card is allowed).
  accent,

  /// Neutral refractive glass. The everyday secondary button.
  glass,

  /// No surface, just a label that lifts on press — tertiary actions.
  quiet,
}

/// The shared button — a drop-in for `FilledButton`, `ElevatedButton`,
/// `OutlinedButton` and `TextButton`.
///
/// ```dart
/// AppGlassButton(
///   label: context.tr('retry'),
///   icon: Icons.refresh_rounded,
///   onPressed: _reload,
/// )
/// ```
///
/// It is real glass, so keep it on the *page platter* — not inside a glass
/// card. Inside an `AppCard` (a solid surface) it automatically drops to a flat
/// well, which is what you want in a list.
class AppGlassButton extends StatelessWidget {
  const AppGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style = AppButtonStyle.glass,
    this.expand = false,
    this.loading = false,
    this.height = 48,
    this.semanticLabel,
  });

  final String label;

  /// `null` disables the button.
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonStyle style;

  /// Stretch to the full width of the parent.
  final bool expand;

  /// Shows a spinner in place of the icon and ignores taps.
  final bool loading;

  /// Never below 48 — the touch-target minimum.
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final enabled = onPressed != null && !loading;
    final solid = AppGlass.of(context).isSolid;

    final (Color? tint, Color foreground, GlassButtonStyle glassStyle) =
        switch (style) {
          AppButtonStyle.primary => (
            tokens.brand,
            tokens.isDark ? tokens.ground : tokens.surfaceRaised,
            GlassButtonStyle.prominent,
          ),
          AppButtonStyle.accent => (
            tokens.gold,
            tokens.onGold,
            GlassButtonStyle.prominent,
          ),
          AppButtonStyle.glass => (
            null,
            tokens.ink,
            GlassButtonStyle.filled,
          ),
          AppButtonStyle.quiet => (
            null,
            tokens.brand,
            GlassButtonStyle.transparent,
          ),
        };

    final textStyle = TextStyle(
      fontFamily: AppTextStyles.bodyFamily,
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: enabled ? foreground : foreground.withValues(alpha: 0.5),
    );

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation(foreground),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ] else if (icon != null) ...[
          Icon(icon, size: 19, color: textStyle.color),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textStyle,
          ),
        ),
      ],
    );

    final button = GlassButton.custom(
      onTap: enabled ? onPressed! : () {},
      enabled: enabled,
      label: semanticLabel ?? label,
      height: height < 48 ? 48 : height,
      width: expand ? double.infinity : null,
      shape: const LiquidRoundedSuperellipse(borderRadius: 100),
      style: glassStyle,
      tintColor: tint,
      surfaceStyle: solid ? GlassSurfaceStyle.solid : null,
      color: solid ? (tint ?? tokens.surfaceRaised) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        child: content,
      ),
    );

    return expand
        ? SizedBox(width: double.infinity, child: button)
        : ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 96),
            child: button,
          );
  }
}

/// A round glass icon button — a drop-in for `IconButton`.
///
/// ```dart
/// AppIconButton(
///   icon: Icons.refresh_rounded,
///   tooltip: context.tr('retry'),
///   onPressed: _reload,
/// )
/// ```
///
/// Set [flat] when the button sits inside a list row or a card: it then draws a
/// flat well instead of a refractive disc, which is cheaper and avoids glass in
/// glass.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 44,
    this.iconSize,
    this.color,
    this.prominent = false,
    this.flat = false,
    this.badge,
  });

  final IconData icon;
  final VoidCallback? onPressed;

  /// Also the accessibility label — always give one.
  final String? tooltip;

  /// Diameter. 44 reads well in a bar; the touch target is never smaller.
  final double size;
  final double? iconSize;

  /// Icon colour; defaults to the ink.
  final Color? color;

  /// Brand-filled glass, for the one confirming action in a bar.
  final bool prominent;

  /// No refraction: a flat circular well (lists, cards, dense rows).
  final bool flat;

  /// A small count shown on the corner, e.g. unread items.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = flat || AppGlass.of(context).isSolid;

    Widget button = GlassIconButton(
      icon: Icon(icon, color: color ?? (prominent ? null : tokens.ink)),
      onPressed: onPressed ?? () {},
      size: size,
      iconSize: iconSize ?? (size >= 44 ? 21 : 19),
      style: prominent ? GlassButtonStyle.prominent : GlassButtonStyle.filled,
      tintColor: prominent ? tokens.brand : null,
      surfaceStyle: solid ? GlassSurfaceStyle.solid : null,
      color: solid ? tokens.surfaceRaised : null,
      semanticLabel: tooltip,
    );

    if (badge != null) {
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          PositionedDirectional(
            top: -2,
            end: -2,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tokens.gold,
                  borderRadius: AppRadii.pillAll,
                ),
                child: Text(
                  badge!,
                  style: TextStyle(
                    fontFamily: AppTextStyles.bodyFamily,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: tokens.onGold,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final target = size < 48 ? 48.0 : size;
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: SizedBox(
        width: target,
        height: target,
        child: Center(child: button),
      ),
    );
  }
}

/// The glass back button every pushed page's header carries.
///
/// Points the right way for the current direction. [AppScaffold] mounts it when
/// `showBack` is set; use it directly for custom headers.
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon:
          context.isAppRtl
              ? Icons.arrow_forward_ios_rounded
              : Icons.arrow_back_ios_new_rounded,
      iconSize: 18,
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}
