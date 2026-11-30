import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;

import '../localization/app_localizations.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_buttons.dart';
import 'app_glass_scope.dart';

/// A floating glass surface — a panel, a callout, a hero block.
///
/// Since the Liquid Glass redesign this is a thin wrapper over the package's
/// `GlassContainer`, so it refracts and frosts for real instead of faking it
/// with a blur and a tint. The class name and constructor are unchanged, so
/// every existing caller upgrades by itself.
///
/// Use it for **floating** things only (one or two per screen). A card in a
/// scrolling list is an `AppCard`, which is flat on purpose. Do not put an
/// `AppGlassButton` or `AppIconButton` inside a glass container: glass in glass
/// double-refracts (pass `flat: true` to the button, or put it outside).
///
/// [blur], [showBorder] and [shadow] are kept for source compatibility; the
/// package's theme (see `AppGlassTheme`) owns blur, rim and shadow now.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = AppRadii.lg,
    this.blur = 18,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.opacity,
    this.showBorder = true,
    this.shadow = true,
  });

  final Widget child;
  final double borderRadius;

  /// Ignored — the glass theme decides. Kept so old call sites still compile.
  final double blur;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  /// Tint strength; defaults to what the glass theme uses for the brightness.
  final double? opacity;

  /// Ignored — the package draws the rim. Kept for source compatibility.
  final bool showBorder;

  /// Ignored — the package draws the shadow. Kept for source compatibility.
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = AppGlass.of(context).isSolid;

    return lg.GlassContainer.card(
      padding: padding,
      margin: margin,
      shape: lg.LiquidRoundedSuperellipse(borderRadius: borderRadius),
      surfaceStyle:
          solid ? lg.GlassSurfaceStyle.solid : lg.GlassSurfaceStyle.glass,
      color: solid ? tokens.surfaceRaised : null,
      settings:
          opacity == null || solid
              ? null
              : lg.LiquidGlassSettings(
                glassColor: tokens.glassTint.withValues(alpha: opacity!),
              ),
      child: child,
    );
  }
}

/// A glass search field, so search looks the same everywhere it appears.
///
/// Built on the package's `GlassSearchBar` (clear button, native feel) with an
/// optional microphone button beside it.
class GlassSearchField extends StatelessWidget {
  const GlassSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.onChanged,
    this.onClear,
    this.onVoiceSearch,
    this.voiceTooltip,
    this.flat = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  /// Shown as a mic beside the field when given.
  final VoidCallback? onVoiceSearch;
  final String? voiceTooltip;

  /// A flat (non-refractive) field, for a field that lives inside a card or a
  /// scrolling list.
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = flat || AppGlass.of(context).isSolid;

    final field = lg.GlassSearchBar(
      controller: controller,
      placeholder: hintText,
      height: 48,
      surfaceStyle: solid ? lg.GlassSurfaceStyle.solid : null,
      color: solid ? tokens.surfaceRaised : null,
      searchIconColor: tokens.inkFaint,
      clearIconColor: tokens.inkFaint,
      textStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontSize: 14.5,
        color: tokens.ink,
      ),
      placeholderStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontSize: 14,
        color: tokens.inkFaint,
      ),
      clearButtonSemanticLabel: context.tr('clear'),
      onChanged: (value) {
        onChanged?.call(value);
        if (value.isEmpty) {
          onClear?.call();
        }
      },
    );

    if (onVoiceSearch == null) {
      return field;
    }
    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: AppSpacing.sm),
        AppIconButton(
          icon: Icons.mic_none_rounded,
          tooltip: voiceTooltip,
          flat: flat,
          color: tokens.brand,
          onPressed: onVoiceSearch,
        ),
      ],
    );
  }
}
