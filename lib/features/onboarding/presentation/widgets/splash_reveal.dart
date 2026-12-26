import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/fajr_mark.dart';

/// The numbers behind the opening animation, as pure functions of progress
/// `t` in `0..1`, so the whole sequence can be unit-tested without a frame.
///
/// The story, in order:
///  1. the logo rests on the brand backdrop (the splash, before `t = 0`);
///  2. it *pops*: scales up while it blurs and dissolves, like a droplet
///     letting go ([logoScale], [logoBlur], [logoOpacity]);
///  3. as it goes, a soft-edged circular window opens from where it was and
///     widens past the screen, uncovering the real app built underneath
///     ([irisRadius]);
///  4. the floating glass bar materializes last ([chromeAt]).
class SplashTimeline {
  SplashTimeline._();

  /// The whole reveal.
  static const Duration duration = Duration(milliseconds: 1600);

  /// A calmer fade for reduce-motion: no scale, no blur, no travel.
  static const Duration reducedDuration = Duration(milliseconds: 240);

  /// Progress at which the tab bar starts to materialize.
  static const double chromeAt = 0.74;

  /// Where the logo sits, as an alignment — also the centre of the window.
  static const Alignment logoAnchor = Alignment(0, -0.2);

  /// How soft the edge of the window is, as a fraction of its radius.
  static const double irisFeather = 0.45;

  static double _span(double t, double from, double to, [Curve? curve]) {
    final value = ((t - from) / (to - from)).clamp(0.0, 1.0);
    return curve == null ? value : curve.transform(value);
  }

  /// 1 → 3.6, accelerating: it gathers, then lets go.
  static double logoScale(double t) =>
      1 + 2.6 * _span(t, 0.0, 0.66, Curves.easeInCubic);

  /// Gaussian sigma of the logo's blur, 0 → 24.
  static double logoBlur(double t) =>
      24 * _span(t, 0.05, 0.66, Curves.easeInOut);

  /// Fully there until the pop begins, gone by the time it has grown.
  static double logoOpacity(double t) =>
      1 - _span(t, 0.28, 0.68, Curves.easeIn);

  /// The wordmark and the spinner let go before the logo does.
  static double detailOpacity(double t) => 1 - _span(t, 0.0, 0.28);

  /// The window's radius as a fraction of the screen's longer side, 0 → 1.3.
  static double irisRadius(double t) =>
      1.3 * _span(t, 0.16, 0.94, Curves.easeInOutCubic);

  /// What is left of the cover once the window has passed: a last veil that
  /// dissolves, so no hard edge is ever left behind.
  static double veilOpacity(double t) => 1 - _span(t, 0.7, 1.0);

  /// Whether the glass bar should be on its way in.
  static bool chromeVisible(double t) => t >= chromeAt;

  /// Reduce-motion: a plain cross-fade of the whole cover.
  static double reducedOpacity(double t) => 1 - Curves.easeOut.transform(t);
}

/// The splash's cover: the brand backdrop with the logo on it, which the
/// [progress] animation turns into a window onto the app beneath.
///
/// Sits on top of the already-built home shell. At `progress == 0` it is
/// exactly the static splash; at `1` it is nothing.
class SplashCover extends StatelessWidget {
  const SplashCover({
    super.key,
    required this.progress,
    this.reduceMotion = false,
  });

  final Animation<double> progress;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final t = progress.value;
        if (t >= 1) {
          return const SizedBox.shrink();
        }

        // The cover blocks touches until the window is wide open.
        return IgnorePointer(
          ignoring: t > 0.55,
          child: reduceMotion ? _reduced(context, t) : _pop(context, t),
        );
      },
    );
  }

  Widget _reduced(BuildContext context, double t) {
    return Opacity(
      opacity: SplashTimeline.reducedOpacity(t),
      child: _Scene(
        logoScale: 1,
        logoBlur: 0,
        logoOpacity: 1,
        detailOpacity: 1 - t,
      ),
    );
  }

  Widget _pop(BuildContext context, double t) {
    final scene = _Scene(
      logoScale: SplashTimeline.logoScale(t),
      logoBlur: SplashTimeline.logoBlur(t),
      logoOpacity: SplashTimeline.logoOpacity(t),
      detailOpacity: SplashTimeline.detailOpacity(t),
    );

    final iris = SplashTimeline.irisRadius(t);
    final veil = SplashTimeline.veilOpacity(t);
    if (iris <= 0) {
      return scene;
    }

    final tokens = context.tokens;
    return Opacity(
      opacity: veil,
      child: ShaderMask(
        // dstOut: wherever the shader is opaque the cover is cut away, so the
        // app shows through the growing, feathered circle.
        blendMode: BlendMode.dstOut,
        shaderCallback: (bounds) {
          final centre = SplashTimeline.logoAnchor.alongSize(bounds.size);
          final radius = iris * bounds.size.longestSide;
          final solid = 1 - SplashTimeline.irisFeather;
          return RadialGradient(
            center: Alignment(
              centre.dx / bounds.width * 2 - 1,
              centre.dy / bounds.height * 2 - 1,
            ),
            radius: math.max(radius / bounds.shortestSide, 0.0001),
            colors: [
              tokens.ground,
              tokens.ground,
              tokens.ground.withValues(alpha: 0),
            ],
            stops: [0, solid, 1],
          ).createShader(bounds);
        },
        child: scene,
      ),
    );
  }
}

/// The static composition: backdrop, logo, wordmark, spinner.
class _Scene extends StatelessWidget {
  const _Scene({
    required this.logoScale,
    required this.logoBlur,
    required this.logoOpacity,
    required this.detailOpacity,
  });

  final double logoScale;
  final double logoBlur;
  final double logoOpacity;
  final double detailOpacity;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    Widget logo = Container(
      width: 116,
      height: 116,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(116 / 3),
        color: tokens.brand.withValues(alpha: 0.11),
        border: Border.all(
          color: tokens.glassEdge.withValues(alpha: tokens.isDark ? 0.18 : 0.7),
        ),
        boxShadow: AppShadows.glow(tokens.brand, alpha: 0.22),
      ),
      child: const FajrMark(size: 76),
    );

    if (logoBlur > 0.05) {
      logo = ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: logoBlur,
          sigmaY: logoBlur,
          tileMode: TileMode.decal,
        ),
        child: logo,
      );
    }
    logo = Opacity(
      opacity: logoOpacity.clamp(0.0, 1.0),
      child: Transform.scale(scale: logoScale, child: logo),
    );

    return MeshBackground(
      animated: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(alignment: SplashTimeline.logoAnchor, child: logo),
          Align(
            alignment: const Alignment(0, 0.24),
            child: Opacity(
              opacity: detailOpacity.clamp(0.0, 1.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'فجر المسلم',
                        style: TextStyle(
                          fontFamily: AppTextStyles.displayFamily,
                          fontSize: 58,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: tokens.ink,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'FAJR AL-MUSLIM',
                        style: TextStyle(
                          fontFamily: AppTextStyles.bodyFamily,
                          fontSize: 13,
                          letterSpacing: 7,
                          fontWeight: FontWeight.w600,
                          color: tokens.goldInk,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl + AppSpacing.lg),
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      valueColor: AlwaysStoppedAnimation<Color>(tokens.brand),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
