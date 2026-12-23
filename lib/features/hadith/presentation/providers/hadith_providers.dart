import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../shared/providers/app_providers.dart';
import '../../data/hadith_asset_repository.dart';
import '../../data/hadith_favourites_store.dart';
import '../../domain/daily_hadith.dart';
import '../../domain/hadith.dart';
import '../../domain/hadith_repository.dart';

final hadithRepositoryProvider = Provider<HadithRepository>(
  (ref) => HadithAssetRepository(),
);

final hadithIndexProvider = FutureProvider<HadithIndex>((ref) async {
  final result = await ref.watch(hadithRepositoryProvider).index();
  return result.fold((failure) => throw failure, (index) => index);
}, retry: (_, _) => null);

final hadithProvider = FutureProvider.family<Hadith, int>((ref, id) async {
  final result = await ref.watch(hadithRepositoryProvider).hadith(id);
  return result.fold((failure) => throw failure, (hadith) => hadith);
}, retry: (_, _) => null);

/// Today's hadith; null when the pools are empty.
final hadithOfDayProvider = FutureProvider<Hadith?>((ref) async {
  final date = ref.watch(seasonalMomentProvider);
  final calendar = ref.watch(seasonalCalendarProvider);
  final index = await ref.watch(hadithIndexProvider.future);
  final id = DailyHadith.pick(
    pools: index.dailyPools,
    date: date,
    season: calendar.event,
    hijriDay: calendar.phase.hijriDay,
    hijriYear: calendar.phase.hijriYear,
  );
  return id == null ? null : ref.watch(hadithProvider(id).future);
}, retry: (_, _) => null);

class HadithFavouritesNotifier extends Notifier<List<int>> {
  @override
  List<int> build() {
    SharedPreferences.getInstance().then((prefs) {
      if (ref.mounted) {
        state = HadithFavouritesStore.read(prefs);
      }
    });
    return const [];
  }

  Future<void> toggle(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = await HadithFavouritesStore.toggle(prefs, id);
    if (ref.mounted) {
      state = ids;
    }
  }
}

final hadithFavouritesProvider =
    NotifierProvider<HadithFavouritesNotifier, List<int>>(
      HadithFavouritesNotifier.new,
    );
