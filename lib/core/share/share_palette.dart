import 'package:flutter/widgets.dart';

import 'share_photos.dart';

// Every colour a shared picture is made of.
//
// These are export colours, fixed to the file rather than to the app theme: a
// card someone shares should look the same whatever theme they had open when
// they made it, and should not restyle itself the next time the palette is
// tuned. They are the values of the approved design (see
// docs/SHARE_CARDS.md), which is why this is the one file under lib/core that
// may declare colour literals (test/design_system_test.dart allows it).

/// The two inks type is set in, and what goes with each.
@immutable
class ShareInkColors {
  const ShareInkColors({
    required this.text,
    required this.muted,
    required this.accent,
    required this.line,
    required this.chip,
    required this.glass,
    required this.edge,
    required this.veil,
  });

  /// The type itself.
  final Color text;

  /// Secondary type: source line, translation, counts.
  final Color muted;

  /// Gold on dark grounds, brown on pale ones: ornaments and the chip border.
  final Color accent;

  /// Hairlines and dividers.
  final Color line;

  /// Fill behind the header chip.
  final Color chip;

  /// The frosted panel of the framed layout.
  final Color glass;
  final Color edge;

  /// Colour of the scrim laid over a photograph under this ink: black under
  /// light type, a warm white veil under dark type.
  final Color veil;

  static const ShareInkColors light = ShareInkColors(
    text: Color(0xFFFFFCF4),
    muted: Color(0xCCFFFCF4),
    accent: Color(0xFFEBCB86),
    line: Color(0x61FFFCF4),
    chip: Color(0x33000000),
    glass: Color(0x7508100C),
    edge: Color(0x38FFFFFF),
    veil: Color(0xFF000000),
  );

  static const ShareInkColors dark = ShareInkColors(
    text: Color(0xFF16241D),
    muted: Color(0xBD16241D),
    accent: Color(0xFF80530F),
    line: Color(0x4D16241D),
    chip: Color(0x57FFFFFF),
    glass: Color(0xC7FFFBF2),
    edge: Color(0xB3FFFFFF),
    veil: Color(0xFFFFFAF0),
  );

  static ShareInkColors of(ShareInk ink) =>
      ink == ShareInk.light ? light : dark;

  /// The paper table of the imsakiya keeps this ink whatever the ground.
  static const Color paperText = Color(0xFF2B2112);
  static const Color paperMuted = Color(0xFF6C5B3F);
  static const Color paperAccent = Color(0xFF80530F);
  static const Color paperLine = Color(0x4780530F);
  static const Color paperFill = Color(0xF0FFFCF4);
  static const Color paperEdge = Color(0x6680530F);
  static const Color paperHead = Color(0xFF80530F);
  static const Color paperHeadText = Color(0xFFFFF8E8);
}

/// One flat or softly graded ground.
@immutable
class ShareSimple {
  const ShareSimple({
    required this.id,
    required this.key,
    required this.ar,
    required this.en,
    required this.top,
    required this.bottom,
    required this.ink,
  });

  /// `S01` … `S10`.
  final String id;
  final String key;
  final String ar;
  final String en;
  final Color top;
  final Color bottom;
  final ShareInk ink;

  LinearGradient get gradient => LinearGradient(
    begin: const Alignment(-0.26, -1),
    end: const Alignment(0.26, 1),
    colors: [top, bottom],
  );

  /// Mid colour, for a swatch.
  Color get swatch => Color.lerp(top, bottom, 0.5)!;

  String name(bool arabic) => arabic ? ar : en;
}

/// The ten simple colourways: five pale, five deep.
const List<ShareSimple> kShareSimples = [
  ShareSimple(
    id: 'S01',
    key: 'ivory',
    ar: 'عاج',
    en: 'Ivory',
    top: Color(0xFFFCF8EE),
    bottom: Color(0xFFF1E8D3),
    ink: ShareInk.dark,
  ),
  ShareSimple(
    id: 'S02',
    key: 'sand',
    ar: 'رمل',
    en: 'Sand',
    top: Color(0xFFF0E2C8),
    bottom: Color(0xFFDEC9A0),
    ink: ShareInk.dark,
  ),
  ShareSimple(
    id: 'S03',
    key: 'mist',
    ar: 'ضباب',
    en: 'Mist',
    top: Color(0xFFEEF2EE),
    bottom: Color(0xFFD6E0DA),
    ink: ShareInk.dark,
  ),
  ShareSimple(
    id: 'S04',
    key: 'blush',
    ar: 'وردة',
    en: 'Blush',
    top: Color(0xFFFAEBE4),
    bottom: Color(0xFFEDD1C8),
    ink: ShareInk.dark,
  ),
  ShareSimple(
    id: 'S05',
    key: 'sky',
    ar: 'سماء',
    en: 'Sky',
    top: Color(0xFFE6F0F7),
    bottom: Color(0xFFC8DCEB),
    ink: ShareInk.dark,
  ),
  ShareSimple(
    id: 'S06',
    key: 'emerald',
    ar: 'زمرد',
    en: 'Emerald',
    top: Color(0xFF0F6B4F),
    bottom: Color(0xFF0A4A37),
    ink: ShareInk.light,
  ),
  ShareSimple(
    id: 'S07',
    key: 'night',
    ar: 'ليل',
    en: 'Night ink',
    top: Color(0xFF1D2B47),
    bottom: Color(0xFF0B1220),
    ink: ShareInk.light,
  ),
  ShareSimple(
    id: 'S08',
    key: 'charcoal',
    ar: 'فحم',
    en: 'Charcoal',
    top: Color(0xFF27312C),
    bottom: Color(0xFF131816),
    ink: ShareInk.light,
  ),
  ShareSimple(
    id: 'S09',
    key: 'amber',
    ar: 'عنبر',
    en: 'Amber brown',
    top: Color(0xFF4F3621),
    bottom: Color(0xFF2A1C10),
    ink: ShareInk.light,
  ),
  ShareSimple(
    id: 'S10',
    key: 'teal',
    ar: 'فيروز',
    en: 'Deep teal',
    top: Color(0xFF12636D),
    bottom: Color(0xFF0A3A40),
    ink: ShareInk.light,
  ),
];

/// The ground a geometric pattern is drawn over.
enum ShareColorway {
  emerald,
  night,
  ivory,
  sage;

  String get labelKey => 'share_colorway_$name';
}

@immutable
class ShareColorwayStyle {
  const ShareColorwayStyle({
    required this.top,
    required this.bottom,
    required this.stroke,
    required this.opacity,
    required this.ink,
  });

  final Color top;
  final Color bottom;

  /// Colour of the pattern lines.
  final Color stroke;
  final double opacity;
  final ShareInk ink;

  LinearGradient get gradient => LinearGradient(
    begin: const Alignment(-0.26, -1),
    end: const Alignment(0.26, 1),
    colors: [top, bottom],
  );

  static ShareColorwayStyle of(ShareColorway colorway) => switch (colorway) {
    ShareColorway.emerald => const ShareColorwayStyle(
      top: Color(0xFF0E6249),
      bottom: Color(0xFF093F30),
      stroke: Color(0xFFEBCB86),
      opacity: 0.2,
      ink: ShareInk.light,
    ),
    ShareColorway.night => const ShareColorwayStyle(
      top: Color(0xFF18263F),
      bottom: Color(0xFF0A101C),
      stroke: Color(0xFFA9BEE0),
      opacity: 0.17,
      ink: ShareInk.light,
    ),
    ShareColorway.ivory => const ShareColorwayStyle(
      top: Color(0xFFFBF6EA),
      bottom: Color(0xFFF0E6D0),
      stroke: Color(0xFF80530F),
      opacity: 0.2,
      ink: ShareInk.dark,
    ),
    ShareColorway.sage => const ShareColorwayStyle(
      top: Color(0xFFE5ECE3),
      bottom: Color(0xFFCFDCD1),
      stroke: Color(0xFF0F6B4F),
      opacity: 0.2,
      ink: ShareInk.dark,
    ),
  };
}

/// Colours of the imsakiya "classic" arch-and-lanterns ground.
class ShareClassicColors {
  ShareClassicColors._();

  static const Color paper = Color(0xFFFBF5E9);
  static const Color gold = Color(0xFFB8860B);
  static const Color goldSoft = Color(0xFFE8C77E);
}
