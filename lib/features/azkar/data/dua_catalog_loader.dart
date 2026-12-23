import 'package:flutter/services.dart';

import '../../../core/utils/app_logger.dart';
import '../../quran/data/services/quran_local_service.dart';
import '../domain/azkar_share_copy.dart';
import '../domain/azkar_share_set.dart';
import '../domain/dua_catalog.dart';
import 'azkar_sources_loader.dart';

/// Reads the two bundled files and the bundled Mushaf into a [DuaCatalog].
///
/// Nothing here touches the network: the library works offline like the rest
/// of the app. Quran text is asked of [QuranLocalService] — the library file
/// stores only surah:ayah ranges.
class DuaCatalogLoader {
  DuaCatalogLoader._();

  static const String duasAsset = 'assets/data/duas.json';
  static const String azkarAsset = 'assets/data/azkar.json';

  static Future<DuaCatalog> load({AssetBundle? bundle}) async {
    final source = bundle ?? rootBundle;
    final duas = await source.loadString(duasAsset);
    final azkar = await source.loadString(azkarAsset);
    final sources = await AzkarSourcesLoader.load(bundle: bundle);
    final catalog = DuaCatalog.build(
      duasJson: duas,
      azkarJson: azkar,
      verseText: QuranLocalService.verseText,
      surahNameAr: (surah) => QuranLocalService.surahInfo(surah).nameAr,
      sourceLine: (chapter, item, text, count) {
        final found = sources.of(chapter, item, text, count);
        // A card states a source flatly, so only the plain, short ones.
        if (found == null || found.wordingOnly) {
          return null;
        }
        final line = found.line(arabic: true);
        return line.length > 80 || line.contains('\n') ? null : line;
      },
      builtIn: [
        for (final period in AzkarSharePeriod.values)
          ...AzkarShareSet.period(period).items,
      ],
    );
    AppLogger.info('Dua library: ${catalog.entries.length} entries');
    return catalog;
  }
}
