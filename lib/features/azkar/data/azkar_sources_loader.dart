import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/utils/app_logger.dart';
import '../domain/azkar_source.dart';

/// Reads the bundled sources file. Any failure means "no sources", never an
/// error: the azkar page works without them.
class AzkarSourcesLoader {
  AzkarSourcesLoader._();

  static const String asset = 'assets/data/azkar_sources.json';

  static Future<AzkarSources> load({AssetBundle? bundle}) async {
    try {
      // Not loadString: it hands large files to an isolate, which widget
      // tests cannot wait for.
      final data = await (bundle ?? rootBundle).load(asset);
      return AzkarSources.parse(
        utf8.decode(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
      );
    } catch (error) {
      AppLogger.info('Azkar sources not loaded: $error');
      return AzkarSources.empty;
    }
  }
}
