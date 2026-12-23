import 'package:shared_preferences/shared_preferences.dart';

/// The hadiths the reader kept, newest first.
class HadithFavouritesStore {
  HadithFavouritesStore._();

  /// Carried by `BackupService`.
  static const String key = 'hadith_favourites';

  static List<int> read(SharedPreferences prefs) => [
    for (final value in prefs.getStringList(key) ?? const <String>[])
      if (int.tryParse(value) case final id?) id,
  ];

  static Future<List<int>> toggle(SharedPreferences prefs, int id) async {
    final ids = read(prefs);
    ids.contains(id) ? ids.remove(id) : ids.insert(0, id);
    await prefs.setStringList(key, [for (final i in ids) '$i']);
    return ids;
  }
}
