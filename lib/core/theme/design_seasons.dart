import 'package:flutter/material.dart';

/// One season's colours for one brightness.
///
/// Everything the season repaints: the ground and surfaces (so a season is an
/// atmosphere, not a tint), the ink, the gold accent and the wash behind the
/// page. The brand green is never in here — it is the identity and stays put.
/// Contrast is asserted for every palette × mode in `test/seasonal_*_test.dart`.
@immutable
class SeasonalModePalette {
  const SeasonalModePalette({
    required this.ground,
    required this.groundAlt,
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.line,
    required this.brandSoft,
    required this.gold,
    required this.goldBright,
    required this.goldInk,
    required this.onGold,
    required this.accent2,
    required this.accent3,
    required this.accent4,
    required this.meshTop,
    required this.meshBottom,
    required this.bannerA,
    required this.bannerB,
  });

  final Color ground;
  final Color groundAlt;
  final Color surface;
  final Color surfaceRaised;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color line;
  final Color brandSoft;

  /// Fills and strokes.
  final Color gold;
  final Color goldBright;

  /// Gold that is written with: 4.5:1 or better on every surface.
  final Color goldInk;

  /// Text on a [gold] fill (white on the dark light-mode gold, dark ink on the
  /// bright dark-mode gold).
  final Color onGold;

  /// The second hue of the occasion: indigo, nur-blue, teal, sky, olive.
  final Color accent2;

  /// Third and fourth decoration hues (coral/lilac for Fitr, terracotta for
  /// Adha); the same as [accent2] where a season has only one.
  final Color accent3;
  final Color accent4;

  final Color meshTop;
  final Color meshBottom;

  /// Two stops of the banner's own sky, shown until the photograph is ready.
  final Color bannerA;
  final Color bannerB;

  /// The two stops of a hero card: gold fill under the season's text colour.
  List<Color> get heroGradient =>
      onGold.computeLuminance() > 0.5
          ? [gold, goldInk]
          : [goldBright, gold];
}

/// A season's whole palette, light and dark.
@immutable
class SeasonalPalette {
  const SeasonalPalette({
    required this.tag,
    required this.ornament,
    required this.light,
    required this.dark,
  });

  /// The season's colour in pickers and chips.
  final Color tag;

  /// The colour of drawn decoration (lantern glow, stars, bunting wire).
  final Color ornament;

  final SeasonalModePalette light;
  final SeasonalModePalette dark;

  SeasonalModePalette of({required bool dark}) => dark ? this.dark : light;

  // ---------------------------------------------------------------------------
  // The five seasons. Hex values are the approved proposal's, measured there
  // for contrast (see PROPOSAL.md §3.3).
  // ---------------------------------------------------------------------------

  static const SeasonalPalette ramadan = SeasonalPalette(
    tag: Color(0xFFC98A18),
    ornament: Color(0xFFF2B33D),
    light: SeasonalModePalette(
      ground: Color(0xFFF6EEDC),
      groundAlt: Color(0xFFEFE3C7),
      surface: Color(0xFFFFFAEE),
      surfaceRaised: Color(0xFFFFFFFF),
      ink: Color(0xFF17203A),
      inkMuted: Color(0xFF3F4A66),
      inkFaint: Color(0xFF5B6580),
      line: Color(0xFFE3D3AE),
      brandSoft: Color(0xFFD9E7DE),
      gold: Color(0xFFA56507),
      goldBright: Color(0xFFF2B33D),
      goldInk: Color(0xFF8A5700),
      onGold: Color(0xFFFFFFFF),
      accent2: Color(0xFF25396B),
      accent3: Color(0xFF25396B),
      accent4: Color(0xFF25396B),
      meshTop: Color(0x2B25396B),
      meshBottom: Color(0x33F2B33D),
      bannerA: Color(0xFF0E1A3A),
      bannerB: Color(0xFF243E78),
    ),
    dark: SeasonalModePalette(
      ground: Color(0xFF0A1128),
      groundAlt: Color(0xFF0E1833),
      surface: Color(0xFF131E3E),
      surfaceRaised: Color(0xFF1A2850),
      ink: Color(0xFFF3EAD3),
      inkMuted: Color(0xFFBCC5DB),
      inkFaint: Color(0xFF8E9AB8),
      line: Color(0xFF26335A),
      brandSoft: Color(0xFF123A3A),
      gold: Color(0xFFF0B548),
      goldBright: Color(0xFFFFCB63),
      goldInk: Color(0xFFF0B548),
      onGold: Color(0xFF14203F),
      accent2: Color(0xFF7C97E0),
      accent3: Color(0xFF7C97E0),
      accent4: Color(0xFF7C97E0),
      meshTop: Color(0x4C3C5ABE),
      meshBottom: Color(0x24F0B548),
      bannerA: Color(0xFF08102A),
      bannerB: Color(0xFF1E3670),
    ),
  );

  static const SeasonalPalette lastTen = SeasonalPalette(
    tag: Color(0xFF4F6FBF),
    ornament: Color(0xFFFFD27A),
    light: SeasonalModePalette(
      ground: Color(0xFFF1EEF5),
      groundAlt: Color(0xFFE7E2EF),
      surface: Color(0xFFFBF9FE),
      surfaceRaised: Color(0xFFFFFFFF),
      ink: Color(0xFF141A33),
      inkMuted: Color(0xFF444B6B),
      inkFaint: Color(0xFF585F7F),
      line: Color(0xFFD9D2E6),
      brandSoft: Color(0xFFDAE6E0),
      gold: Color(0xFF9C6A0E),
      goldBright: Color(0xFFFFD166),
      goldInk: Color(0xFF7A5200),
      onGold: Color(0xFFFFFFFF),
      accent2: Color(0xFF4F6FBF),
      accent3: Color(0xFF4F6FBF),
      accent4: Color(0xFF4F6FBF),
      meshTop: Color(0x2E4F6FBF),
      meshBottom: Color(0x2EFFD166),
      bannerA: Color(0xFF040818),
      bannerB: Color(0xFF16275A),
    ),
    dark: SeasonalModePalette(
      ground: Color(0xFF060919),
      groundAlt: Color(0xFF0A1030),
      surface: Color(0xFF0F1740),
      surfaceRaised: Color(0xFF162152),
      ink: Color(0xFFF4EEDD),
      inkMuted: Color(0xFFB9C2E0),
      inkFaint: Color(0xFF8C97C0),
      line: Color(0xFF212C63),
      brandSoft: Color(0xFF10303A),
      gold: Color(0xFFFFD27A),
      goldBright: Color(0xFFFFE29E),
      goldInk: Color(0xFFFFD27A),
      onGold: Color(0xFF0B1230),
      accent2: Color(0xFF9DB8FF),
      accent3: Color(0xFF9DB8FF),
      accent4: Color(0xFF9DB8FF),
      meshTop: Color(0x4C5A78E6),
      meshBottom: Color(0x1FFFD27A),
      bannerA: Color(0xFF02040F),
      bannerB: Color(0xFF0F1B45),
    ),
  );

  static const SeasonalPalette eidFitr = SeasonalPalette(
    tag: Color(0xFF0E9E86),
    ornament: Color(0xFF2DD4BF),
    light: SeasonalModePalette(
      ground: Color(0xFFF1F8F4),
      groundAlt: Color(0xFFE3F0E8),
      surface: Color(0xFFFDFFFD),
      surfaceRaised: Color(0xFFFFFFFF),
      ink: Color(0xFF0F2A26),
      inkMuted: Color(0xFF38534E),
      inkFaint: Color(0xFF55706A),
      line: Color(0xFFCFE3DA),
      brandSoft: Color(0xFFD2EADF),
      gold: Color(0xFF9C690D),
      goldBright: Color(0xFFF0B429),
      goldInk: Color(0xFF7F5400),
      onGold: Color(0xFFFFFFFF),
      accent2: Color(0xFF0E9E86),
      accent3: Color(0xFFE2675A),
      accent4: Color(0xFF8A7BD6),
      meshTop: Color(0x330E9E86),
      meshBottom: Color(0x33F0B429),
      bannerA: Color(0xFF06453D),
      bannerB: Color(0xFF12917A),
    ),
    dark: SeasonalModePalette(
      ground: Color(0xFF071F1B),
      groundAlt: Color(0xFF0A2A25),
      surface: Color(0xFF0E2C27),
      surfaceRaised: Color(0xFF143A33),
      ink: Color(0xFFEAF7F1),
      inkMuted: Color(0xFFB2CFC5),
      inkFaint: Color(0xFF7FA699),
      line: Color(0xFF1B4640),
      brandSoft: Color(0xFF14403A),
      gold: Color(0xFFF3C25A),
      goldBright: Color(0xFFFFD36E),
      goldInk: Color(0xFFF3C25A),
      onGold: Color(0xFF06231F),
      accent2: Color(0xFF2DD4BF),
      accent3: Color(0xFFFF8F7A),
      accent4: Color(0xFFB6A6F2),
      meshTop: Color(0x382DD4BF),
      meshBottom: Color(0x24F3C25A),
      bannerA: Color(0xFF04302B),
      bannerB: Color(0xFF0C6A59),
    ),
  );

  static const SeasonalPalette dhulHijjah = SeasonalPalette(
    tag: Color(0xFF4E7CA6),
    ornament: Color(0xFFE8B64C),
    light: SeasonalModePalette(
      ground: Color(0xFFF8F3E8),
      groundAlt: Color(0xFFF0E8D4),
      surface: Color(0xFFFFFDF7),
      surfaceRaised: Color(0xFFFFFFFF),
      ink: Color(0xFF231F14),
      inkMuted: Color(0xFF51493A),
      inkFaint: Color(0xFF6A614E),
      line: Color(0xFFE3D8BD),
      brandSoft: Color(0xFFDBE7DD),
      gold: Color(0xFF9A6B16),
      goldBright: Color(0xFFE8B64C),
      goldInk: Color(0xFF84590F),
      onGold: Color(0xFFFFFFFF),
      accent2: Color(0xFF4E7CA6),
      accent3: Color(0xFF4E7CA6),
      accent4: Color(0xFF4E7CA6),
      meshTop: Color(0x294E7CA6),
      meshBottom: Color(0x38E8B64C),
      bannerA: Color(0xFF1F3558),
      bannerB: Color(0xFFE8B565),
    ),
    dark: SeasonalModePalette(
      ground: Color(0xFF13100A),
      groundAlt: Color(0xFF1A150D),
      surface: Color(0xFF1E1910),
      surfaceRaised: Color(0xFF292217),
      ink: Color(0xFFF3EAD7),
      inkMuted: Color(0xFFCBBFA6),
      inkFaint: Color(0xFF9B8F76),
      line: Color(0xFF352D1E),
      brandSoft: Color(0xFF16352B),
      gold: Color(0xFFE6B45A),
      goldBright: Color(0xFFF5CB78),
      goldInk: Color(0xFFE6B45A),
      onGold: Color(0xFF1B150A),
      accent2: Color(0xFF8DB4DA),
      accent3: Color(0xFF8DB4DA),
      accent4: Color(0xFF8DB4DA),
      meshTop: Color(0x298DB4DA),
      meshBottom: Color(0x29E6B45A),
      bannerA: Color(0xFF101C33),
      bannerB: Color(0xFFB5733F),
    ),
  );

  static const SeasonalPalette eidAdha = SeasonalPalette(
    tag: Color(0xFFC0643A),
    ornament: Color(0xFFE3A857),
    light: SeasonalModePalette(
      ground: Color(0xFFF7EEDD),
      groundAlt: Color(0xFFEEDFC3),
      surface: Color(0xFFFFFAF0),
      surfaceRaised: Color(0xFFFFFFFF),
      ink: Color(0xFF2A1D10),
      inkMuted: Color(0xFF5A4630),
      inkFaint: Color(0xFF735E46),
      line: Color(0xFFE3CFA8),
      brandSoft: Color(0xFFDCE8DC),
      gold: Color(0xFF9E5A18),
      goldBright: Color(0xFFE3A857),
      goldInk: Color(0xFF7C4408),
      onGold: Color(0xFFFFFFFF),
      accent2: Color(0xFF6B7A33),
      accent3: Color(0xFFC0643A),
      accent4: Color(0xFF6B7A33),
      meshTop: Color(0x29C0643A),
      meshBottom: Color(0x266B7A33),
      bannerA: Color(0xFF2A1B33),
      bannerB: Color(0xFFD48A4A),
    ),
    dark: SeasonalModePalette(
      ground: Color(0xFF17100A),
      groundAlt: Color(0xFF1E150D),
      surface: Color(0xFF221810),
      surfaceRaised: Color(0xFF2E2116),
      ink: Color(0xFFF5E9D2),
      inkMuted: Color(0xFFD1BFA0),
      inkFaint: Color(0xFFA08E72),
      line: Color(0xFF3A2B1C),
      brandSoft: Color(0xFF16352B),
      gold: Color(0xFFEAB066),
      goldBright: Color(0xFFF5C98A),
      goldInk: Color(0xFFEAB066),
      onGold: Color(0xFF1E1208),
      accent2: Color(0xFFA5B35A),
      accent3: Color(0xFFE08A5E),
      accent4: Color(0xFFA5B35A),
      meshTop: Color(0x33E08A5E),
      meshBottom: Color(0x1FA5B35A),
      bannerA: Color(0xFF170E1F),
      bannerB: Color(0xFF9C5A30),
    ),
  );
}
