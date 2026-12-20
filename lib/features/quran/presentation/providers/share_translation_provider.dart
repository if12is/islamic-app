import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/quran_english_translation.dart';

/// English (Saheeh International) for one surah, keyed by Hafs verse number,
/// for the optional translation line on a shared verse card. Empty when it
/// cannot be fetched and has never been cached; the card then simply has no
/// translation line.
final shareTranslationProvider = FutureProvider.family<Map<int, String>, int>(
  (ref, surahNumber) => QuranEnglishTranslation().forSurah(surahNumber),
);
