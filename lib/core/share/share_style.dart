import 'dart:convert';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'share_background.dart';
import 'share_palette.dart';
import 'share_photos.dart';

/// How a card's content sits on its background.
enum ShareLayout {
  /// Header at the top, the text in the middle, the mark at the foot.
  centred('C'),

  /// The photograph stays clear above; the text sits in the lower half.
  bottom('B'),

  /// A rounded frosted card on the picture. Best for busy photographs.
  framed('F'),

  /// Just the text and a small mark.
  minimal('M');

  const ShareLayout(this.code);

  final String code;

  String get labelKey => 'share_layout_$name';
}

/// The shapes a card can be exported in.
enum ShareRatio {
  /// 1080x1920: stories and status.
  story(1080, 1920, '9:16', safeTop: 168, safeBottom: 176),

  /// 1080x1350: feed posts.
  post(1080, 1350, '4:5'),

  /// 1080x1080.
  square(1080, 1080, '1:1'),

  /// 1920x1080: video and television.
  wide(1920, 1080, '16:9');

  const ShareRatio(
    this.width,
    this.height,
    this.label, {
    this.safeTop = 0,
    this.safeBottom = 0,
  });

  final int width;
  final int height;
  final String label;

  /// Strips the story apps cover with their own interface.
  final int safeTop;
  final int safeBottom;

  Size get size => Size(width.toDouble(), height.toDouble());
  double get aspect => width / height;
  bool get isWide => width > height;

  /// The three shapes a still image can take.
  static const List<ShareRatio> stills = [story, post, square];
}

/// The type faces a card can be set in.
enum ShareFont {
  amiri('AmiriQuran'),
  scheherazade('ScheherazadeNew'),
  readex('ReadexPro'),
  ruqaa('ArefRuqaa');

  const ShareFont(this.family);

  final String family;

  String get labelKey => 'share_font_$name';
}

/// A thing that can be shared as a picture. Each remembers its own last
/// choices, because a verse card and a timetable are not styled alike.
enum ShareSurface {
  ayah,
  azkar,
  imsakiyaMonth,
  imsakiyaDays,
  imsakiyaToday,
  video;

  String get prefsKey => 'share_style_v1_$name';

  /// What a first-time user sees.
  ShareStyle get defaults => switch (this) {
    ShareSurface.ayah => const ShareStyle(
      background: ShareBackground.photo('P01'),
      ratio: ShareRatio.post,
    ),
    ShareSurface.azkar => const ShareStyle(
      background: ShareBackground.photo('P02'),
      ratio: ShareRatio.story,
      font: ShareFont.scheherazade,
    ),
    ShareSurface.imsakiyaMonth => const ShareStyle(
      background: ShareBackground.simple('S01'),
      ratio: ShareRatio.story,
      extras: {'table': 'paper'},
    ),
    ShareSurface.imsakiyaDays => const ShareStyle(
      background: ShareBackground.photo('P20'),
      ratio: ShareRatio.story,
      extras: {'table': 'glass'},
    ),
    ShareSurface.imsakiyaToday => const ShareStyle(
      background: ShareBackground.photo('P13'),
      ratio: ShareRatio.square,
    ),
    ShareSurface.video => const ShareStyle(
      background: ShareBackground.photo('P20'),
      ratio: ShareRatio.story,
    ),
  };
}

/// Everything the user can change about how a card looks. Immutable; stored
/// per [ShareSurface] as JSON.
@immutable
class ShareStyle {
  const ShareStyle({
    this.background = const ShareBackground.photo('P01'),
    this.layout = ShareLayout.centred,
    this.ratio = ShareRatio.post,
    this.font = ShareFont.amiri,
    this.fontSize,
    this.scrim = 1,
    this.ink,
    this.blur = 0,
    this.photoX = 0,
    this.photoY = 0,
    this.photoZoom = 1,
    this.showTranslation = false,
    this.showSource = true,
    this.showOrnament = true,
    this.showMark = true,
    this.showCount = true,
    this.westernDigits = false,
    this.extras = const {},
  });

  final ShareBackground background;
  final ShareLayout layout;
  final ShareRatio ratio;
  final ShareFont font;

  /// Type size in canvas pixels, or null to size it from the text.
  final double? fontSize;

  /// 1 is what the photograph's measured legibility needs; 0 is none at all.
  final double scrim;

  /// Null follows the background.
  final ShareInk? ink;

  /// Gaussian blur on a photograph, in canvas pixels.
  final double blur;

  /// Where the photograph is held, -1 … 1 on each axis, and how far in.
  final double photoX;
  final double photoY;
  final double photoZoom;

  final bool showTranslation;
  final bool showSource;
  final bool showOrnament;
  final bool showMark;

  /// The ×N badge on a dhikr said more than once.
  final bool showCount;

  /// 12:30 instead of ١٢:٣٠ in timetables and the video timer.
  final bool westernDigits;

  /// Options only one surface has (the imsakiya's table style, …).
  final Map<String, String> extras;

  static const double minFontSize = 28;
  static const double maxFontSize = 120;
  static const double maxScrim = 1.5;
  static const double maxBlur = 12;
  static const double maxZoom = 2.5;

  /// The ink the type is set in: the user's, else the ground's own.
  ShareInk get resolvedInk =>
      ink ?? background.autoInk(bottomAnchored: layout == ShareLayout.bottom);

  ShareInkColors get colours => ShareInkColors.of(resolvedInk);

  /// The legibility stats of the photograph under this layout, if it is one.
  ShareScrim? get photoScrim {
    final photo = background.photo;
    if (photo == null) {
      return null;
    }
    return layout == ShareLayout.bottom ? photo.bottom : photo.centre;
  }

  /// Opacity of the scrim over a photograph, the manifest's own number scaled
  /// by [scrim]; 0 on anything that is not a photograph.
  double get scrimAlpha {
    final stats = photoScrim;
    if (stats == null) {
      return 0;
    }
    return (stats.alphaFor(resolvedInk) * scrim).clamp(0.0, 0.88);
  }

  String extra(String key, String fallback) => extras[key] ?? fallback;

  ShareStyle copyWith({
    ShareBackground? background,
    ShareLayout? layout,
    ShareRatio? ratio,
    ShareFont? font,
    double? fontSize,
    bool autoFontSize = false,
    double? scrim,
    ShareInk? ink,
    bool autoInk = false,
    double? blur,
    double? photoX,
    double? photoY,
    double? photoZoom,
    bool? showTranslation,
    bool? showSource,
    bool? showOrnament,
    bool? showMark,
    bool? showCount,
    bool? westernDigits,
    Map<String, String>? extras,
  }) {
    return ShareStyle(
      background: background ?? this.background,
      layout: layout ?? this.layout,
      ratio: ratio ?? this.ratio,
      font: font ?? this.font,
      fontSize: autoFontSize ? null : (fontSize ?? this.fontSize),
      scrim: scrim ?? this.scrim,
      ink: autoInk ? null : (ink ?? this.ink),
      blur: blur ?? this.blur,
      photoX: photoX ?? this.photoX,
      photoY: photoY ?? this.photoY,
      photoZoom: photoZoom ?? this.photoZoom,
      showTranslation: showTranslation ?? this.showTranslation,
      showSource: showSource ?? this.showSource,
      showOrnament: showOrnament ?? this.showOrnament,
      showMark: showMark ?? this.showMark,
      showCount: showCount ?? this.showCount,
      westernDigits: westernDigits ?? this.westernDigits,
      extras: extras ?? this.extras,
    );
  }

  /// A new background re-centres the picture; the rest is kept.
  ShareStyle withBackground(ShareBackground next) =>
      copyWith(background: next, photoX: 0, photoY: 0, photoZoom: 1);

  ShareStyle withExtra(String key, String value) =>
      copyWith(extras: {...extras, key: value});

  Map<String, Object?> toJson() => {
    'bg': background.encode(),
    'layout': layout.name,
    'ratio': ratio.name,
    'font': font.name,
    if (fontSize != null) 'size': fontSize,
    'scrim': scrim,
    if (ink != null) 'ink': ink!.name,
    'blur': blur,
    'px': photoX,
    'py': photoY,
    'zoom': photoZoom,
    'tr': showTranslation,
    'src': showSource,
    'orn': showOrnament,
    'mark': showMark,
    'count': showCount,
    'west': westernDigits,
    if (extras.isNotEmpty) 'extras': extras,
  };

  /// Back from [toJson]. Anything missing, unknown or out of range falls back
  /// to [base], so a stored value from an older or newer build never throws.
  static ShareStyle fromJson(Map<String, Object?> json, {ShareStyle? base}) {
    final d = base ?? const ShareStyle();
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) {
      for (final value in values) {
        if (value.name == name) {
          return value;
        }
      }
      return fallback;
    }

    double num_(Object? v, double fallback, double min, double max) =>
        v is num ? v.toDouble().clamp(min, max) : fallback;
    bool bool_(Object? v, bool fallback) => v is bool ? v : fallback;

    final extrasRaw = json['extras'];
    return ShareStyle(
      background: ShareBackground.decode(json['bg'] as String?) ?? d.background,
      layout: pick(ShareLayout.values, json['layout'], d.layout),
      ratio: pick(ShareRatio.values, json['ratio'], d.ratio),
      font: pick(ShareFont.values, json['font'], d.font),
      fontSize:
          json['size'] is num
              ? (json['size'] as num).toDouble().clamp(minFontSize, maxFontSize)
              : null,
      scrim: num_(json['scrim'], d.scrim, 0, maxScrim),
      ink:
          json['ink'] == null
              ? null
              : pick<ShareInk>(ShareInk.values, json['ink'], ShareInk.light),
      blur: num_(json['blur'], d.blur, 0, maxBlur),
      photoX: num_(json['px'], d.photoX, -1, 1),
      photoY: num_(json['py'], d.photoY, -1, 1),
      photoZoom: num_(json['zoom'], d.photoZoom, 1, maxZoom),
      showTranslation: bool_(json['tr'], d.showTranslation),
      showSource: bool_(json['src'], d.showSource),
      showOrnament: bool_(json['orn'], d.showOrnament),
      showMark: bool_(json['mark'], d.showMark),
      showCount: bool_(json['count'], d.showCount),
      westernDigits: bool_(json['west'], d.westernDigits),
      extras:
          extrasRaw is Map
              ? {
                for (final e in extrasRaw.entries)
                  if (e.key is String && e.value is String)
                    e.key as String: e.value as String,
              }
              : d.extras,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShareStyle && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Reads and writes the last [ShareStyle] of each surface.
class ShareStyleStore {
  ShareStyleStore._();

  /// Whether this surface has ever been saved.
  static bool hasSaved(SharedPreferences prefs, ShareSurface surface) =>
      prefs.containsKey(surface.prefsKey);

  static ShareStyle read(SharedPreferences prefs, ShareSurface surface) {
    final raw = prefs.getString(surface.prefsKey);
    if (raw == null) {
      return surface.defaults;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ShareStyle.fromJson(decoded, base: surface.defaults);
      }
    } catch (_) {
      // A corrupt value is the same as none.
    }
    return surface.defaults;
  }

  static Future<bool> write(
    SharedPreferences prefs,
    ShareSurface surface,
    ShareStyle style,
  ) => prefs.setString(surface.prefsKey, jsonEncode(style.toJson()));
}
