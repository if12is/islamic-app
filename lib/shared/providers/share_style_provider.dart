import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/share/share_style.dart';
import '../../core/utils/app_logger.dart';
import 'app_providers.dart';

/// The user's last [ShareStyle] for one [ShareSurface], persisted under
/// `share_style_v1_<surface>`.
class ShareStyleNotifier extends Notifier<ShareStyle> {
  ShareStyleNotifier(this.surface);

  final ShareSurface surface;

  /// False until the user has changed something on this surface, so a page
  /// can offer a smarter first default (evening azkar differ from morning).
  bool hasSaved = false;

  @override
  ShareStyle build() {
    try {
      hasSaved = ShareStyleStore.hasSaved(appPreferences, surface);
      return ShareStyleStore.read(appPreferences, surface);
    } catch (e) {
      // Preferences are not open yet (a widget test, an early read).
      AppLogger.debug('Share style fell back to defaults: $e');
      return surface.defaults;
    }
  }

  Future<void> set(ShareStyle next) async {
    if (next == state) {
      return;
    }
    state = next;
    hasSaved = true;
    try {
      await ShareStyleStore.write(appPreferences, surface, next);
    } catch (e) {
      AppLogger.warning(
        'Could not persist the ${surface.name} share style: $e',
      );
    }
  }
}

final shareStyleProvider =
    NotifierProvider.family<ShareStyleNotifier, ShareStyle, ShareSurface>(
      ShareStyleNotifier.new,
    );
