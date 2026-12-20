import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/providers/app_providers.dart';
import '../../data/dua_catalog_loader.dart';
import '../../data/share_set_store.dart';
import '../../domain/azkar_share_copy.dart';
import '../../domain/azkar_share_set.dart';
import '../../domain/dua_catalog.dart';
import '../../domain/share_selection.dart';

/// The whole dua library, read once from the bundled files.
final duaCatalogProvider = FutureProvider<DuaCatalog>(
  (ref) => DuaCatalogLoader.load(),
);

/// The reader's morning or evening card: the built-in lines until they change
/// something, then their own list.
class PeriodShareNotifier extends Notifier<ShareSelection> {
  PeriodShareNotifier(this.period);

  final AzkarSharePeriod period;

  ShareSelection get defaults => ShareSelection([
    for (final item in AzkarShareSet.period(period).items) item.id,
  ]);

  @override
  ShareSelection build() {
    final saved = ShareSetStore.read(appPreferences, period);
    return saved == null ? defaults : ShareSelection(saved);
  }

  bool get isCustomised => !state.sameAs(defaults);

  /// Takes the new list and saves it — or forgets it again if it has become
  /// the built-in set, so "default" never means "a stale copy of the default".
  Future<void> update(ShareSelection next) async {
    state = next;
    if (next.sameAs(defaults)) {
      await ShareSetStore.clear(appPreferences, period);
    } else {
      await ShareSetStore.write(appPreferences, period, next.ids);
    }
  }

  Future<void> reset() async {
    state = defaults;
    await ShareSetStore.clear(appPreferences, period);
  }
}

final periodShareProvider = NotifierProvider.family<
  PeriodShareNotifier,
  ShareSelection,
  AzkarSharePeriod
>(PeriodShareNotifier.new);
