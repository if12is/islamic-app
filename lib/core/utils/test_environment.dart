import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Whether the code is running under `flutter test`.
///
/// Perpetual decoration (the drifting backdrop) must hold still there: a
/// widget test calling `pumpAndSettle` waits for the last scheduled frame, and
/// an animation that schedules the next one forever would turn every such test
/// into a 10-minute timeout. Production never reads this as a feature flag; it
/// only lets the *ambient* animations stand down.
bool get isRunningFlutterTest {
  if (kIsWeb) {
    return false;
  }
  try {
    return Platform.environment['FLUTTER_TEST'] == 'true';
  } catch (_) {
    return false;
  }
}
