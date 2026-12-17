import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/distribution.dart';
import '../utils/app_logger.dart';
import 'update_service.dart';

/// What a manual check in Settings found.
enum PlayUpdateOutcome {
  /// Play showed its own update screen.
  started,

  /// Play says this is the newest version.
  upToDate,

  /// Play could not be asked: not installed from Play, offline, or an old
  /// Play Store. The caller opens the store listing instead.
  unavailable,
}

/// Updates for the Google Play build, through Play's own in-app update API.
///
/// Play policy allows an app it distributes to update only through Play, so
/// this replaces the GitHub download entirely in that build. Play also keeps
/// apps up to date on its own; this only makes a new version arrive sooner.
class PlayUpdateService {
  PlayUpdateService._();

  static bool get isSupported =>
      AppDistribution.isPlayStore &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  /// Startup path, at most once per [UpdateService] interval.
  ///
  /// A version already downloaded in the background is installed now, which
  /// restarts the app — at launch, before anything is on screen to lose.
  /// Otherwise a new version starts downloading in the background after
  /// Play's own small consent prompt, and is installed at the next launch.
  static Future<void> checkIfDue(SharedPreferences prefs) async {
    if (!isSupported) return;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.installStatus == InstallStatus.downloaded) {
        await InAppUpdate.completeFlexibleUpdate();
        return;
      }
      if (!UpdateService.isDue(prefs)) return;
      await UpdateService.markChecked(prefs);
      if (info.updateAvailability == UpdateAvailability.updateAvailable &&
          info.flexibleUpdateAllowed) {
        await InAppUpdate.startFlexibleUpdate();
      }
    } catch (e) {
      // Sideloaded copies of the Play build land here: Play does not own
      // them, so it has nothing to say. Not an error worth showing.
      AppLogger.warning('Play update check skipped: $e');
    }
  }

  /// Settings path: the reader asked, so show Play's full update screen.
  static Future<PlayUpdateOutcome> checkNow() async {
    if (!isSupported) return PlayUpdateOutcome.unavailable;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.installStatus == InstallStatus.downloaded) {
        await InAppUpdate.completeFlexibleUpdate();
        return PlayUpdateOutcome.started;
      }
      final available =
          info.updateAvailability == UpdateAvailability.updateAvailable ||
          info.updateAvailability ==
              UpdateAvailability.developerTriggeredUpdateInProgress;
      if (!available) return PlayUpdateOutcome.upToDate;
      if (info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
        return PlayUpdateOutcome.started;
      }
      if (info.flexibleUpdateAllowed) {
        await InAppUpdate.startFlexibleUpdate();
        return PlayUpdateOutcome.started;
      }
      return PlayUpdateOutcome.unavailable;
    } catch (e) {
      AppLogger.warning('Play update check failed: $e');
      return PlayUpdateOutcome.unavailable;
    }
  }
}
