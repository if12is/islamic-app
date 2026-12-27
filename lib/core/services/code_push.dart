import 'package:flutter/foundation.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

import '../constants/distribution.dart';
import '../utils/app_logger.dart';

/// Which code push patch is running (Shorebird, the Play edition only).
///
/// Shorebird itself downloads and applies patches; the app only reads the
/// number. A build made with plain Flutter has no updater and reads none.
class CodePush {
  CodePush._();

  static Future<int?>? _patch;

  static Future<int?> currentPatch() => _patch ??= _read();

  static Future<int?> _read() async {
    if (!AppDistribution.isPlayStore ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final updater = ShorebirdUpdater();
      if (!updater.isAvailable) return null;
      final patch = await updater.readCurrentPatch().timeout(
        const Duration(seconds: 3),
      );
      return patch?.number;
    } catch (e) {
      AppLogger.warning('Patch number unreadable: $e');
      return null;
    }
  }
}
