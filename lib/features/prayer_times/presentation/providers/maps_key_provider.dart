import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/app_logger.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../domain/mosque_map.dart';

/// The Google Maps key the person pasted into the app, when the build carries
/// none of its own. Empty string = none. Stored on the device only.
class MapsKeyNotifier extends Notifier<String> {
  static const String prefsKey = 'maps_embed_key';

  @override
  String build() {
    var stored = '';
    try {
      stored = appPreferences.getString(prefsKey) ?? '';
    } catch (e) {
      AppLogger.debug('Maps key not readable yet: $e');
    }
    MosqueMap.useSavedKey(stored);
    return stored;
  }

  Future<void> save(String value) async {
    final clean = value.trim();
    MosqueMap.useSavedKey(clean);
    state = clean;
    try {
      if (clean.isEmpty) {
        await appPreferences.remove(prefsKey);
      } else {
        await appPreferences.setString(prefsKey, clean);
      }
    } catch (e) {
      AppLogger.warning('Could not persist the maps key: $e');
    }
  }
}

final mapsKeyProvider = NotifierProvider<MapsKeyNotifier, String>(
  MapsKeyNotifier.new,
);
