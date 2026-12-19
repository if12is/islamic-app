import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../utils/app_logger.dart';

/// Turning an on-screen card into a PNG, and handing the PNG on.
///
/// Every sharing surface used to carry its own copy of this; one place means
/// one place to get the pixel ratio, the failure handling and the file names
/// right.
class ShareCapture {
  ShareCapture._();

  /// The picture inside the [RepaintBoundary] that [boundaryKey] marks, at the
  /// size it was laid out (the card is laid out at export size and only
  /// *painted* smaller, so a ratio of 1 is the full-size file).
  static Future<Uint8List?> png(
    GlobalKey boundaryKey, {
    double pixelRatio = 1,
  }) async {
    try {
      final boundary =
          boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        return null;
      }
      // Let a pending change reach the screen first. (In a debug build a
      // boundary that is already painted needs no wait, which also lets a
      // widget test capture without pumping a frame it cannot wait for.)
      if (!kDebugMode || boundary.debugNeedsPaint) {
        await WidgetsBinding.instance.endOfFrame;
      }
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = data?.buffer.asUint8List();
      return bytes == null || bytes.isEmpty ? null : bytes;
    } catch (error, stack) {
      AppLogger.error('Could not draw the share card', error, stack);
      return null;
    }
  }

  /// Open the system share sheet with [bytes] as an image. False on failure.
  static Future<bool> shareImage(Uint8List bytes, String fileName) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png', name: fileName)],
          fileNameOverrides: [fileName],
        ),
      );
      return true;
    } catch (error, stack) {
      AppLogger.error('Could not share the card', error, stack);
      return false;
    }
  }

  /// Several images in one share sheet (the three ten-day slides).
  static Future<bool> shareImages(Map<String, Uint8List> files) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            for (final entry in files.entries)
              XFile.fromData(
                entry.value,
                mimeType: 'image/png',
                name: entry.key,
              ),
          ],
          fileNameOverrides: files.keys.toList(),
        ),
      );
      return true;
    } catch (error, stack) {
      AppLogger.error('Could not share the cards', error, stack);
      return false;
    }
  }

  /// Save into the downloads folder (or the documents one), under [folder].
  /// Returns the written path, or null if it could not be saved.
  static Future<String?> save(
    Uint8List bytes,
    String fileName, {
    String folder = 'cards',
  }) async {
    try {
      final base = await _saveDirectory();
      final directory = Directory('${base.path}/$folder');
      await directory.create(recursive: true);
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      AppLogger.info('Saved share card to ${file.path}');
      return file.path;
    } catch (error, stack) {
      AppLogger.error('Could not save the card', error, stack);
      return null;
    }
  }

  static Future<Directory> _saveDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) {
        return downloads;
      }
    } catch (error) {
      AppLogger.warning('Downloads folder is not available: $error');
    }
    return getApplicationDocumentsDirectory();
  }

  /// Decode the photograph before a capture, so the first frame has it.
  static Future<void> precachePhoto(
    BuildContext context,
    ImageProvider image,
  ) async {
    try {
      await precacheImage(image, context);
    } catch (error) {
      AppLogger.warning('Could not warm a share photograph: $error');
    }
  }
}
