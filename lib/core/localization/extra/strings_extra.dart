/// Every extra dictionary in one list, so `AppLocalizations` can merge them
/// once. The existing files need no edit when a page adds keys; only add a
/// row here if you create a seventh category.
library;

import 'strings_azkar.dart';
import 'strings_hadith.dart';
import 'strings_hifz.dart';
import 'strings_home.dart';
import 'strings_misc.dart';
import 'strings_prayer.dart';
import 'strings_quran.dart';
import 'strings_seasons.dart';
import 'strings_share.dart';

/// `(label, english, arabic)` per extra file. The label names the file in
/// assertion messages.
const List<(String, Map<String, String>, Map<String, String>)> kExtraStrings = [
  ('strings_home', kEnHome, kArHome),
  ('strings_prayer', kEnPrayer, kArPrayer),
  ('strings_quran', kEnQuran, kArQuran),
  ('strings_hifz', kEnHifz, kArHifz),
  ('strings_azkar', kEnAzkar, kArAzkar),
  ('strings_misc', kEnMisc, kArMisc),
  ('strings_seasons', kEnSeasons, kArSeasons),
  ('strings_share', kEnShare, kArShare),
  ('strings_hadith', kEnHadith, kArHadith),
];
