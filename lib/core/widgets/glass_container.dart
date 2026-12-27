import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;

import '../localization/app_localizations.dart';
import '../services/seasonal_theme.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_buttons.dart';
import 'app_glass_scope.dart';
import 'seasonal_decor.dart';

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
    this.inContent = false,
  });

  /// For a panel that scrolls with the page: the same tint and rim, with no
  /// backdrop read. Only the smooth wash is behind it, which a blur does not
  /// visibly change. In a season the ornaments are behind it too, so it stays
  /// real glass then.
  final bool inContent;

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

  static const Color _paintedIvory = Color(0xFFFEFFE4);

  /// Matched by eye and by pixel to what the glass shows over the wash: a
  /// faint smoke in the dark, and on a light page an ivory a little yellower
  /// than the surface, which stands in for the saturation glass adds.
  static Color _paintedFill(AppTokens tokens, double intensity) {
    if (tokens.isDark) {
      return Color.alphaBlend(
        tokens.ink.withValues(alpha: (0.06 * intensity).clamp(0.0, 1.0)),
        tokens.surface.withValues(alpha: (0.3 * intensity).clamp(0.0, 1.0)),
      );
    }
    return _paintedIvory.withValues(
      alpha: (0.5 * intensity).clamp(0.25, 0.85),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final glass = AppGlass.of(context);
    final solid = glass.isSolid;

    if (inContent &&
        !solid &&
        (SeasonalDecorScope.of(context) == SeasonalEvent.none ||
            SeasonalDecorScope.quietOf(context))) {
      return Padding(
        padding: margin,
        child: CustomPaint(
          painter: _FlatGlassPainter(
            fill: _paintedFill(tokens, glass.intensity),
            edge: tokens.isDark ? tokens.ink : tokens.surfaceRaised,
            shadow: tokens.isDark ? null : tokens.ink,
            radius: borderRadius,
          ),
          child: Padding(padding: padding, child: child),
        ),
      );
    }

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

/// The look of a pane of glass, painted: a tint, a rim lit from two corners
/// and, on a light page, a soft shadow outside the pane.
class _FlatGlassPainter extends CustomPainter {
  const _FlatGlassPainter({
    required this.fill,
    required this.edge,
    required this.shadow,
    required this.radius,
  });

  final Color fill;
  final Color edge;
  final Color? shadow;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final corner = Radius.circular(radius);
    final pane = RRect.fromRectAndRadius(bounds, corner);
    final path = Path()..addRRect(pane);
    if (shadow case final color?) {
      canvas.save();
      canvas.clipPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(bounds.inflate(40)),
          path,
        ),
      );
      canvas.drawRRect(
        pane.shift(const Offset(0, 4)),
        Paint()
          ..color = color.withValues(alpha: 0.10)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.restore();
    }
    canvas.drawPath(path, Paint()..color = fill);
    final lit = shadow == null ? 0.22 : 0.90;
    canvas.drawRRect(
      pane.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            edge.withValues(alpha: lit),
            edge.withValues(alpha: lit * 0.25),
            edge.withValues(alpha: lit * 0.7),
          ],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_FlatGlassPainter old) =>
      old.fill != fill ||
      old.edge != edge ||
      old.shadow != shadow ||
      old.radius != radius;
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
