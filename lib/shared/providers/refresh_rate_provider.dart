import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/display_service.dart';
import '../../core/utils/app_logger.dart';
import 'app_providers.dart';

/// The user's choice between the screen's fastest rate and 60 Hz.
class RefreshRateNotifier extends Notifier<RefreshRateMode> {
  @override
  RefreshRateMode build() {
    try {
      return RefreshRateMode.read(appPreferences);
    } catch (e) {
      AppLogger.debug('Refresh rate fell back to the default: $e');
      return RefreshRateMode.highest;
    }
  }

  Future<void> setMode(RefreshRateMode mode) async {
    state = mode;
    await DisplayService.setRefreshRate(mode);
    try {
      await appPreferences.setString(RefreshRateMode.prefsKey, mode.id);
    } catch (e) {
      AppLogger.warning('Could not persist the refresh rate: $e');
    }
  }
}

final refreshRateProvider =
    NotifierProvider<RefreshRateNotifier, RefreshRateMode>(
      RefreshRateNotifier.new,
    );

/// Empty anywhere but Android.
final displayRefreshRatesProvider = FutureProvider<List<int>>(
  (ref) => DisplayService.refreshRates(),
);
