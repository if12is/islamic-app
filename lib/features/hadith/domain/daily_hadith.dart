import '../../../core/services/seasonal_theme.dart';

/// Which hadith is today's.
///
/// Decided by the date alone, so it is the same all day and on every phone, and
/// a pool is walked to its end before any hadith comes round again.
///
/// In Ramadan, its last ten nights and the first nine days of Dhul-Hijjah the
/// hadith comes from that season's pool, indexed by the Hijri day (the Hijri
/// day, and so the hadith, turns at maghrib); on an ordinary Friday from the
/// Jumuah pool; otherwise from the general one.
class DailyHadith {
  DailyHadith._();

  static const String general = 'general';
  static const String ramadan = 'ramadan';
  static const String lastTen = 'last_ten';
  static const String dhulHijjah = 'dhul_hijjah';
  static const String friday = 'friday';

  static final DateTime _epoch = DateTime.utc(2024);

  /// The id for [date], or null when there is nothing to choose from.
  static int? pick({
    required Map<String, List<int>> pools,
    required DateTime date,
    SeasonalEvent season = SeasonalEvent.none,
    int? hijriDay,
    int? hijriYear,
  }) {
    final day =
        DateTime.utc(date.year, date.month, date.day).difference(_epoch).inDays;

    var name = general;
    var turn = day;
    var round = -1;
    if (hijriDay != null && hijriYear != null) {
      final (seasonal, first) = switch (season) {
        SeasonalEvent.ramadan => (ramadan, 1),
        SeasonalEvent.lastTenNights => (lastTen, 21),
        SeasonalEvent.dhulHijjah => (dhulHijjah, 1),
        _ => (general, 0),
      };
      if (seasonal != general && (pools[seasonal]?.isNotEmpty ?? false)) {
        name = seasonal;
        turn = hijriDay - first;
        round = hijriYear;
      }
    }
    if (name == general &&
        date.weekday == DateTime.friday &&
        (pools[friday]?.isNotEmpty ?? false)) {
      name = friday;
      turn = day ~/ 7;
    }

    final pool = pools[name];
    if (pool == null || pool.isEmpty) {
      return null;
    }
    final cycle = round >= 0 ? round : turn ~/ pool.length;
    return order(pool, cycle)[turn % pool.length];
  }

  /// The pool in the order of one [cycle]. The arithmetic stays below 2^53, so
  /// the web build picks the same hadith as a phone.
  static List<int> order(List<int> pool, int cycle) {
    int key(int id) => ((id * 1103 + cycle * 7919) * (id + 12345)) % 1000003;
    return [...pool]..sort((a, b) {
      final byKey = key(a).compareTo(key(b));
      return byKey != 0 ? byKey : a.compareTo(b);
    });
  }
}
