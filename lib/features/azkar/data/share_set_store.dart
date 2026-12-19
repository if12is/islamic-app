import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/app_logger.dart';
import '../domain/azkar_share_copy.dart';

/// The reader's own morning and evening card, as the ids they picked.
///
/// Only ids are stored (never text), so a corrected wording in a later release
/// reaches a saved card too, and an id that no longer exists simply drops out.
/// No entry means "the built-in set" — a reader who never edits nothing is
/// stored, and "reset to default" is a delete rather than a copy of the default
/// that would go stale. The `azkar_` prefix puts it in the backup file.
class ShareSetStore {
  ShareSetStore._();

  static String keyFor(AzkarSharePeriod period) =>
      'azkar_share_set_${period.name}';

  /// The saved ids, or null when the reader has not customised this card.
  static List<String>? read(SharedPreferences prefs, AzkarSharePeriod period) {
    final raw = prefs.getString(keyFor(period));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return null;
      }
      return [
        for (final id in decoded)
          if (id is String && id.isNotEmpty) id,
      ];
    } catch (error) {
      AppLogger.warning('Saved share set unreadable: $error');
      return null;
    }
  }

  static Future<void> write(
    SharedPreferences prefs,
    AzkarSharePeriod period,
    List<String> ids,
  ) => prefs.setString(keyFor(period), jsonEncode(ids));

  /// Back to the built-in set.
  static Future<void> clear(SharedPreferences prefs, AzkarSharePeriod period) =>
      prefs.remove(keyFor(period));
}
