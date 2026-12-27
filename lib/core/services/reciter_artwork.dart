import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/quran/data/services/verse_reciters.dart';
import '../theme/design_tokens.dart';
import '../utils/app_logger.dart';
import '../widgets/fajr_mark.dart';

/// The now-playing artwork of a reciter: their photograph with the app's mark
/// as a badge, for the notification, the lock screen and the system media
/// controls.
///
/// Composed on the device, once per reciter, from the bundled photograph (see
/// `assets/images/reciters/CREDITS.md`) and the drawn brand mark. Anything
/// that goes wrong answers null, and the caller keeps the plain cover.
class ReciterArtwork {
  ReciterArtwork._();

  /// Side of both the bundled photograph and the composed artwork.
  static const int side = 512;

  /// Part of the cached file's name: raise it when the drawing or a
  /// photograph changes, or devices keep showing the old file.
  static const int version = 1;

  /// How long a recitation waits for artwork that is not cached yet. Past
  /// this it starts with the cover, and composing finishes for the next time.
  static const Duration patience = Duration(milliseconds: 250);

  /// The badge sits low on the right: wholly inside the circle some players cut
  /// the artwork to, and wholly below the wide band (the middle half) Android
  /// 13 and later show behind the controls, where it would be sliced in two.
  /// That player already carries the app's icon.
  static const Offset badgeCentre = Offset(365, 432);
  static const double badgeRadius = 46;

  /// The one place a recitation is matched to a photograph, by stable ids
  /// only — never by name.
  ///
  /// Keys are a per-ayah voice id from [VerseReciters] (the older `ar.*` ids
  /// resolve to these), `mp3quran:<reciter number>` for every whole-surah
  /// recording of one man, whatever its style or riwayah, or the id of a
  /// recordings-shelf collection that is one man's.
  static const Map<String, String> photoByVoice = {
    'sudais': 'sudais',
    'mp3quran:54': 'sudais',
    'shuraim': 'shuraim',
    'mp3quran:31': 'shuraim',
    'abdulbasit': 'abdulbasit',
    'abdulbasit-mujawwad': 'abdulbasit',
    'warsh-abdulbasit': 'abdulbasit',
    'mp3quran:51': 'abdulbasit',
    'archive:way2sona_20160404': 'abdulbasit',
    'archive:Islamic_Tape-623_uP_bY_mUSLEm': 'abdulbasit',
    'banna': 'banna',
    'mp3quran:121': 'banna',
    'husary': 'husary',
    'husary-mujawwad': 'husary',
    'husary-muallim': 'husary',
    'mp3quran:118': 'husary',
    'minshawi': 'minshawi',
    'minshawi-mujawwad': 'minshawi',
    'menshawi-teacher': 'minshawi',
    'mp3quran:112': 'minshawi',
    'archive:20230814_20230814_1538': 'minshawi',
    'mustafaismail': 'mustafa_ismail',
    'mp3quran:125': 'mustafa_ismail',
    'archive:Tasjilat-Mojawada_Kharijia_Mustapha_Ismail_uP_bY_mUSLEm':
        'mustafa_ismail',
    'neana': 'neana',
    'mp3quran:9': 'neana',
    'qatami': 'qatami',
    'mp3quran:86': 'qatami',
    'mp3quran:241': 'refaat',
    'archive:Mohammed_Refat_uP_bY_mUSLEm': 'refaat',
  };

  /// The photograph for [voiceId], or null when there is none.
  static String? photoFor(String voiceId) {
    final exact = photoByVoice[VerseReciters.legacyIds[voiceId] ?? voiceId];
    if (exact != null) {
      return exact;
    }
    // `mp3quran:<reciter>:<moshaf>`: one man, however many recordings.
    final parts = voiceId.split(':');
    if (parts.length == 3 && parts.first == 'mp3quran') {
      return photoByVoice['mp3quran:${parts[1]}'];
    }
    return null;
  }

  static String assetFor(String photo) => 'assets/images/reciters/$photo.webp';

  static String fileNameFor(String photo) =>
      'reciter_art_v${version}_$photo.png';

  static final Map<String, Future<Uri?>> _inFlight = {};

  /// The composed file for [voiceId], or null to use the cover: no photograph,
  /// not composed within [patience], or a failure.
  static Future<Uri?> uriFor(String voiceId) async {
    final photo = photoFor(voiceId);
    if (kIsWeb || photo == null) {
      return null;
    }
    var work = _inFlight[photo];
    if (work == null) {
      work = _cached(photo);
      _inFlight[photo] = work;
      // A block body: returning the removed future would make this wait on
      // itself.
      work.whenComplete(() {
        _inFlight.remove(photo);
      });
    }
    return work.timeout(patience, onTimeout: () => null);
  }

  static Future<Uri?> _cached(String photo) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${fileNameFor(photo)}');
      if (!await file.exists()) {
        final data = await rootBundle.load(assetFor(photo));
        final png = await compose(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        // Written aside and renamed, so an app killed half way never leaves a
        // broken picture to be served from then on.
        final part = File('${file.path}.part');
        await part.writeAsBytes(png, flush: true);
        await part.rename(file.path);
      }
      return Uri.file(file.path);
    } catch (e) {
      AppLogger.warning('Reciter artwork for $photo failed: $e');
      return null;
    }
  }

  /// [photoBytes] with the badge drawn over it, as a PNG of [side] square.
  static Future<Uint8List> compose(Uint8List photoBytes) async {
    final codec = await ui.instantiateImageCodec(
      photoBytes,
      targetWidth: side,
      targetHeight: side,
    );
    final photo = (await codec.getNextFrame()).image;
    codec.dispose();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(photo, Offset.zero, Paint());
    _paintBadge(canvas);

    final picture = recorder.endRecording();
    final image = await picture.toImage(side, side);
    picture.dispose();
    photo.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  }

  /// The app's mark, in the colours of the night theme on deep green, ringed
  /// in gold so it stands off a light or a dark photograph alike.
  static void _paintBadge(Canvas canvas) {
    final deep = AppTokens.light.onGold;
    final gold = AppTokens.dark.gold;

    canvas.drawCircle(
      badgeCentre,
      badgeRadius + 3,
      Paint()..color = deep.withValues(alpha: 0.55),
    );
    canvas.drawCircle(badgeCentre, badgeRadius, Paint()..color = deep);
    canvas.drawCircle(
      badgeCentre,
      badgeRadius - 3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = gold,
    );

    // The drawing spans x 12–108 and y 32–92 of its square.
    const markCentre = Offset(FajrMarkGeometry.units / 2, 62);
    const markWidth = 96.0;
    final scale = badgeRadius * 1.4 / markWidth;
    canvas.save();
    canvas.translate(badgeCentre.dx, badgeCentre.dy);
    canvas.scale(scale);
    canvas.translate(-markCentre.dx, -markCentre.dy);
    canvas.drawCircle(
      FajrMarkGeometry.sunCentre,
      FajrMarkGeometry.sunRadius,
      Paint()..color = gold,
    );
    canvas.drawPath(
      Path()..addPolygon(FajrMarkGeometry.bookPoints, true),
      Paint()..color = Colors.white,
    );
    canvas.restore();
  }
}
