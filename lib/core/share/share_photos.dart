import 'package:flutter/widgets.dart';

import 'share_photo_catalogue.dart';

/// Which of the two inks a card is set in.
///
/// [light] is cream type for dark grounds; [dark] is deep-green type for pale
/// ones. The colours themselves live in `share_palette.dart`.
enum ShareInk { light, dark }

/// Minimum scrim that keeps an ink readable over one region of a photograph,
/// measured on a 48x48 downscale: [light] is the black scrim that keeps light
/// type at 4.5:1 against the region's 90th-percentile luminance, [dark] the
/// white veil that keeps dark type at 4.5:1 against its 10th. [ink] is the
/// cheaper of the two.
@immutable
class ShareScrim {
  const ShareScrim({
    required this.light,
    required this.dark,
    required this.ink,
  });

  final double light;
  final double dark;
  final ShareInk ink;

  /// Opacity of the scrim that goes under [forInk] type.
  double alphaFor(ShareInk forInk) => forInk == ShareInk.light ? light : dark;
}

/// How the library is grouped in the picker.
enum SharePhotoGroup {
  dawn,
  day,
  dusk,
  sea,
  desert,
  nature,
  night,
  arch,
  ramadan,
  texture;

  String get labelKey => 'share_photo_group_$name';
}

/// One bundled background photograph.
@immutable
class SharePhoto {
  const SharePhoto({
    required this.code,
    required this.slug,
    required this.group,
    required this.ar,
    required this.en,
    required this.subject,
    required this.author,
    required this.licence,
    required this.source,
    required this.average,
    required this.centre,
    required this.bottom,
  });

  /// `P01` … `P28`. Stable: a saved choice is stored by it.
  final String code;
  final String slug;
  final SharePhotoGroup group;
  final String ar;
  final String en;

  /// What is in the picture, in English (credits and accessibility).
  final String subject;
  final String author;
  final String licence;
  final String source;

  /// Average colour, `#rrggbb`, for the placeholder under a thumbnail.
  final String average;

  /// Legibility stats for the centred, framed and minimal layouts.
  final ShareScrim centre;

  /// Legibility stats for the bottom-anchored layout.
  final ShareScrim bottom;

  String get file => '${code}_$slug';
  String get asset => 'assets/images/share/$file.webp';

  ImageProvider get image => AssetImage(asset);

  Color get averageColour =>
      Color(0xFF000000 | int.parse(average.substring(1), radix: 16));

  String name(bool arabic) => arabic ? ar : en;
}

/// Lookup over [kSharePhotos].
class SharePhotos {
  SharePhotos._();

  static List<SharePhoto> get all => kSharePhotos;

  static SharePhoto? byCode(String? code) {
    for (final photo in kSharePhotos) {
      if (photo.code == code) {
        return photo;
      }
    }
    return null;
  }

  static SharePhoto get first => kSharePhotos.first;
}
