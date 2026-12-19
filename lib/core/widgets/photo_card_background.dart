import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import 'app_glass_scope.dart';

/// The handful of photographs the large dashboard cards sit on.
///
/// Every file lives in `assets/images/cards/` (about 60-90 KB each, WebP) and is
/// credited in `CREDITS.md` next to them and under Settings -> Photo credits.
/// A card names the *subject* it needs, never a path, so a photo can be swapped
/// without touching a screen.
enum CardPhoto {
  /// An illuminated opening of the Quran: the last-read card.
  quran('quran', Alignment.center, 1, false),

  /// First light: the morning azkar.
  morning('morning', Alignment.center, 1.12),

  /// A mosque against a dusk sky: the evening azkar, and the Haramain week.
  dusk('dusk', Alignment.center, 0.85),

  /// The holy cities: the Haramain imams' week.
  haramain('haramain', Alignment.center, 0.9),

  /// Light through a dome: the verse of the day.
  ayah('ayah', Alignment.center, 1.1),

  /// A lantern in the dark: Ramadan.
  ramadan('ramadan', Alignment.center, 0.85, false),

  /// A sky full of stars: the last ten nights.
  night('night', Alignment.center, 0.85),

  /// A bright festive sky: Eid al-Fitr.
  eid('eid', Alignment.center),

  /// Dunes at sunset: Eid al-Adha and the days of Hajj.
  dunes('dunes', Alignment.center, 1.12);

  const CardPhoto(
    this.file,
    this.focus, [
    this.scrim = 1,
    this.mirrorInRtl = true,
  ]);

  final String file;

  /// Whether the picture is mirrored in right-to-left layouts. Every file is
  /// composed with its quiet part on the left, where the text of a left-to-right
  /// card sits; mirroring keeps that true for Arabic. Not for a picture that
  /// shows writing (the manuscript, the lantern stall) or is symmetrical.
  final bool mirrorInRtl;

  /// How much scrim this picture needs relative to the baseline: the dark and
  /// busy pictures can do with less, the bright skies need all of it.
  final double scrim;

  /// The part of the picture that must survive the crop.
  final Alignment focus;

  String get asset => 'assets/images/cards/$file.webp';
}

/// A large card's photographic background: the picture, a scrim that keeps the
/// text on it readable in light and in dark, and the card's own content on top.
///
/// The card keeps its own shape - this fills whatever the [child] sizes, clips
/// to [borderRadius] and paints nothing outside it. The picture is decoded at
/// the card's pixel width (never at the 900 px of the file), fades in over the
/// [fallback] gradient, and a missing or corrupt file simply leaves that
/// gradient showing: a card never loses its text because its photo did.
///
/// Text on it is light: use [PhotoCardBackground.ink] and
/// [PhotoCardBackground.inkMuted] rather than the theme's ink, which is dark in
/// the light theme and would vanish.
class PhotoCardBackground extends StatelessWidget {
  const PhotoCardBackground({
    super.key,
    required this.photo,
    required this.child,
    this.borderRadius = AppRadii.lgAll,
    this.fallback,
    this.scrimStrength,
    this.withScrim = true,
  });

  final CardPhoto photo;
  final Widget child;
  final BorderRadius borderRadius;

  /// What shows until the picture is ready, or if it cannot be. Defaults to the
  /// card's deep green.
  final List<Color>? fallback;

  /// Overrides the photo's own scrim strength (0.8 - 1.2). Never go below what
  /// `test/photo_card_test.dart` measures as keeping text at 4.5:1.
  final double? scrimStrength;

  /// False when the caller lays its own tint and scrim over the picture (the
  /// seasonal banners do, in the season's colours).
  final bool withScrim;

  /// Text on a photo. Always light: the scrim is always deep.
  static const Color ink = Colors.white;

  /// Secondary text on a photo.
  static Color get inkMuted => Colors.white.withValues(alpha: 0.88);

  /// The accent that works on a dark photo (gold *text* is `goldInk` on paper,
  /// but on a photo it is the bright gold).
  static Color accent(AppTokens tokens) => tokens.goldBright;

  // The scrim, as numbers, so a test can lay it over every photograph and
  // measure the text contrast it actually leaves. Horizontal: alpha at the
  // start edge, at 55% and at the end edge. Vertical: nothing down to 35%,
  // then easing to `_footAlpha` at the foot.
  static const List<double> _sideAlpha = [0.80, 0.66, 0.42];
  static const List<double> _sideStops = [0, 0.55, 1];
  static const double _footFrom = 0.35;
  static const double _footAlpha = 0.38;

  /// The combined scrim opacity at a point of the card: [fromStart] and
  /// [fromTop] are 0..1 across and down, measured from the reading-start edge.
  static double scrimAlphaAt(
    double fromStart,
    double fromTop, {
    required bool dark,
    double strength = 1,
  }) {
    final k = strength.clamp(0.8, 1.2);
    double a(double v) => (v * k + (dark ? 0.03 : 0)).clamp(0.0, 0.94);
    var side = _sideAlpha.last;
    for (var i = 0; i < _sideStops.length - 1; i++) {
      if (fromStart <= _sideStops[i + 1]) {
        final t =
            (fromStart - _sideStops[i]) / (_sideStops[i + 1] - _sideStops[i]);
        side = _sideAlpha[i] + (_sideAlpha[i + 1] - _sideAlpha[i]) * t;
        break;
      }
    }
    final t = ((fromTop - _footFrom) / (1 - _footFrom)).clamp(0.0, 1.0);
    final sideA = a(side);
    final footA = a(_footAlpha) * t;
    return 1 - (1 - sideA) * (1 - footA);
  }

  /// Warms the cache for the cards about to be shown. Cheap: one decode each,
  /// at the width the card will ask for.
  static Future<void> precache(
    BuildContext context,
    Iterable<CardPhoto> photos, {
    double width = 390,
  }) {
    final cacheWidth = _cacheWidth(context, width);
    return Future.wait([
      for (final photo in photos)
        precacheImage(
          ResizeImage(AssetImage(photo.asset), width: cacheWidth),
          context,
        ).catchError((Object _) {}),
    ]);
  }

  static int _cacheWidth(BuildContext context, double logicalWidth) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    // Never decode more than the file holds.
    return (logicalWidth * ratio).round().clamp(240, 960);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final dark = tokens.isDark;
    final solid = AppGlass.of(context).isSolid;
    final deep = tokens.onGold;
    final base = fallback ?? [tokens.brandDeep, deep];

    // Strong where the text is (the start edge and the foot of the card), easing
    // off toward the far corner so the photograph still shows. The floor of
    // every stop is what guarantees white text stays above 4.5:1 on the
    // lightest picture in the set; dark mode lays a little more over it (the page is dark, the card may be).
    final k = (scrimStrength ?? photo.scrim).clamp(0.8, 1.2);
    double a(double v) => (v * k + (dark ? 0.03 : 0)).clamp(0.0, 0.94);

    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: base,
                ),
              ),
            ),
          ),
          if (!solid)
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, box) {
                  final width =
                      box.maxWidth.isFinite
                          ? box.maxWidth
                          : MediaQuery.sizeOf(context).width;
                  final rtl = Directionality.of(context) == TextDirection.rtl;
                  final mirror = rtl && photo.mirrorInRtl;
                  final image = Image.asset(
                    photo.asset,
                    fit: BoxFit.cover,
                    alignment: photo.focus,
                    cacheWidth: _cacheWidth(context, width),
                    filterQuality: FilterQuality.medium,
                    // Decorative: the card's text says what it is.
                    excludeFromSemantics: true,
                    isAntiAlias: true,
                    gaplessPlayback: true,
                    frameBuilder: (context, child, frame, sync) {
                      if (sync) {
                        return child;
                      }
                      return AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: AppMotion.base,
                        curve: Curves.easeOut,
                        child: child,
                      );
                    },
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  );
                  return mirror
                      ? Transform.flip(flipX: true, child: image)
                      : image;
                },
              ),
            ),
          if (withScrim)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [
                      for (final v in _sideAlpha) deep.withValues(alpha: a(v)),
                    ],
                    stops: _sideStops,
                  ),
                ),
              ),
            ),
          if (withScrim)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      deep.withValues(alpha: 0),
                      deep.withValues(alpha: a(_footAlpha)),
                    ],
                    stops: const [_footFrom, 1],
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// A one-line helper for the cards: the soft shadow that lifts light text off a
/// busy photograph without a visible halo.
List<Shadow> photoTextShadow(AppTokens tokens) => [
  Shadow(
    color: tokens.onGold.withValues(alpha: 0.55),
    blurRadius: 8,
    offset: const Offset(0, 1),
  ),
];
