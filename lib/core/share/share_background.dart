import 'package:flutter/foundation.dart';

import 'share_palette.dart';
import 'share_photos.dart';

/// The geometric motifs a pattern background can repeat.
enum SharePattern {
  khatim('G01', 132),
  arches('G02', 120),
  rosette('G03', 96),
  lattice('G04', 110),
  stars('G05', 420),

  /// The imsakiya's old look: a pointed arch with lanterns. Only offered on
  /// the imsakiya, which is the one surface tall enough to hold it.
  classic('G06', 0);

  const SharePattern(this.code, this.tile);

  final String code;

  /// Edge of the repeating tile, in canvas pixels.
  final int tile;

  String get labelKey => 'share_pattern_$name';

  /// Patterns that tile; [classic] is one drawing for the whole card.
  bool get repeats => this != classic;
}

enum ShareBackgroundKind { photo, simple, pattern }

/// What is behind a card: a photograph, a plain colour, or a pattern.
///
/// A value, stored as a short string (`photo:P01`, `simple:S06`,
/// `pattern:khatim:emerald`) so a choice survives updates and backups.
@immutable
class ShareBackground {
  const ShareBackground.photo(String code)
    : kind = ShareBackgroundKind.photo,
      id = code,
      pattern = null,
      colorway = null;

  const ShareBackground.simple(String simpleId)
    : kind = ShareBackgroundKind.simple,
      id = simpleId,
      pattern = null,
      colorway = null;

  const ShareBackground.pattern(
    SharePattern this.pattern,
    ShareColorway this.colorway,
  ) : kind = ShareBackgroundKind.pattern,
      id = '';

  final ShareBackgroundKind kind;

  /// Photo code (`P01`) or simple id (`S06`); empty for a pattern.
  final String id;
  final SharePattern? pattern;
  final ShareColorway? colorway;

  bool get isPhoto => kind == ShareBackgroundKind.photo;

  /// The photograph, or null when this is not one (or the code is unknown).
  SharePhoto? get photo => isPhoto ? SharePhotos.byCode(id) : null;

  ShareSimple? get simple {
    if (kind != ShareBackgroundKind.simple) {
      return null;
    }
    for (final entry in kShareSimples) {
      if (entry.id == id) {
        return entry;
      }
    }
    return null;
  }

  String encode() => switch (kind) {
    ShareBackgroundKind.photo => 'photo:$id',
    ShareBackgroundKind.simple => 'simple:$id',
    ShareBackgroundKind.pattern => 'pattern:${pattern!.name}:${colorway!.name}',
  };

  /// Back from [encode]; null for anything this build does not know.
  static ShareBackground? decode(String? value) {
    if (value == null) {
      return null;
    }
    final parts = value.split(':');
    switch (parts.first) {
      case 'photo':
        if (parts.length == 2 && SharePhotos.byCode(parts[1]) != null) {
          return ShareBackground.photo(parts[1]);
        }
      case 'simple':
        if (parts.length == 2 && kShareSimples.any((s) => s.id == parts[1])) {
          return ShareBackground.simple(parts[1]);
        }
      case 'pattern':
        if (parts.length == 3) {
          final pattern = SharePattern.values.where((p) => p.name == parts[1]);
          final colorway = ShareColorway.values.where(
            (c) => c.name == parts[2],
          );
          if (pattern.isNotEmpty && colorway.isNotEmpty) {
            return ShareBackground.pattern(pattern.first, colorway.first);
          }
        }
    }
    return null;
  }

  /// The ink this ground wants when the user has not chosen one.
  ///
  /// [bottomAnchored] reads the photograph's lower region, where the bottom
  /// layout puts its type, instead of its middle.
  ShareInk autoInk({bool bottomAnchored = false}) {
    switch (kind) {
      case ShareBackgroundKind.photo:
        final p = photo;
        if (p == null) {
          return ShareInk.light;
        }
        return (bottomAnchored ? p.bottom : p.centre).ink;
      case ShareBackgroundKind.simple:
        return simple?.ink ?? ShareInk.dark;
      case ShareBackgroundKind.pattern:
        if (pattern == SharePattern.classic) {
          return ShareInk.dark;
        }
        return ShareColorwayStyle.of(colorway!).ink;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ShareBackground &&
      other.kind == kind &&
      other.id == id &&
      other.pattern == pattern &&
      other.colorway == colorway;

  @override
  int get hashCode => Object.hash(kind, id, pattern, colorway);

  @override
  String toString() => 'ShareBackground(${encode()})';
}
