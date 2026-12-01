import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    as lg
    show GlassContainer, GlassSurfaceStyle, LiquidGlassSettings, LiquidOval;

import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_glass_scope.dart';
import 'ring_counter.dart';
import 'azkar_motion.dart';

/// The misbaha: a glass bezel carrying a ring of beads that light one by one,
/// and a green jewel in the middle that holds the number.
///
/// This is the one refractive surface of the Azkar tab (everything around it is
/// flat), so it is the thing that catches the light of the page behind it.
class TasbeehDial extends StatelessWidget {
  const TasbeehDial({
    super.key,
    required this.value,
    required this.beads,
    required this.litBeads,
    required this.onTap,
    required this.centre,
    this.milestone,
    this.semanticLabel,
    this.size = 232,
  });

  final int value;
  final int beads;
  final int litBeads;
  final VoidCallback onTap;

  /// The number and its caption; painted in [onJewel] colour by the caller.
  final Widget centre;
  final bool Function(int previous, int current)? milestone;
  final String? semanticLabel;
  final double size;

  /// Text colour that reads on the jewel in the current theme.
  static Color onJewel(AppTokens tokens) =>
      tokens.isDark ? tokens.ink : tokens.surfaceRaised;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = AppGlass.of(context).isSolid;
    final jewelSize = size * 0.60;
    final jewel =
        tokens.isDark
            ? [
              Color.lerp(tokens.brandDeep, tokens.brand, 0.42)!,
              tokens.brandDeep,
            ]
            : [tokens.brand, tokens.brandDeep];

    return Semantics(
      button: true,
      label: semanticLabel,
      onTap: onTap,
      child: SpringPress(
        pressedScale: 0.955,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // A soft shadow under the bezel, so the glass sits on the page
                // rather than melting into it.
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: AppShadows.soft(tokens.ink),
                  ),
                  child: SizedBox(width: size, height: size),
                ),
                lg.GlassContainer.card(
                  width: size,
                  height: size,
                  padding: EdgeInsets.zero,
                  shape: const lg.LiquidOval(),
                  surfaceStyle:
                      solid
                          ? lg.GlassSurfaceStyle.solid
                          : lg.GlassSurfaceStyle.glass,
                  color: solid ? tokens.surfaceRaised : null,
                  settings:
                      solid
                          ? null
                          : lg.LiquidGlassSettings(
                            glassColor: tokens.glassTint.withValues(
                              alpha: tokens.isDark ? 0.34 : 0.40,
                            ),
                          ),
                  child: const SizedBox.expand(),
                ),
                RingCounter(
                  size: size,
                  strokeWidth: 17,
                  value: value,
                  progress: 0,
                  beads: beads,
                  litBeads: litBeads,
                  milestone: milestone,
                  center: Container(
                    width: jewelSize,
                    height: jewelSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: jewel,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                      boxShadow: AppShadows.glow(tokens.brand, alpha: 0.30),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(-0.45, -0.6),
                          radius: 0.9,
                          colors: [
                            Colors.white.withValues(alpha: 0.20),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                      child: Center(child: centre),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
