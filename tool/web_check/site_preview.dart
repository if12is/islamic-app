// The harness behind the website's screenshots (NOT shipped, not in lib/).
//
// It is the real app plus three things a headless browser cannot give it:
//   * data   - a believable person's day (prayers logged, a wird, a streak,
//              a memorisation list, bookmarks), written through the app's own
//              stores before the first frame;
//   * fakes  - the surah that is "playing", today's verse, the nearby mosques,
//              the Haramain imams of the week and the on-device recitation
//              engine, all of which need a network or a microphone;
//   * routes - `?p=<page>` pushes that page a moment after launch, so a shot
//              does not depend on tapping through the app.
//
// Build + serve is done by tool/web_check/site_shots.cjs; by hand:
//
//   flutter build web --release --no-tree-shake-icons --no-web-resources-cdn \
//     --no-wasm-dry-run -t tool/web_check/site_preview.dart --output build/web_site
//
// Query parameters
//   p=         reader | recitation | recitation_done | identify | hifz | qibla |
//              hijri | monthly | mosques | prayer_settings | travel | settings |
//              notifications | zakat | haramain | broadcasts | player | quiz | gallery
//   audio=1    a surah is playing (mini-player visible)
//   s=18&v=1   reader: surah and verse
//   rt=        reader page colour (auto|light|sepia|dark|green|mushafGreen|mushafBlue)
//   ts=        reader surah-title style (auto|arch|plaque|khatam|bar|plain)
//   stop=N     recitation: hold after N words
//   delay=ms   how long after launch the page is pushed (default 2500)
//   tj=1       reader: tajweed colours on
//   swipe=0    reader: swipe-to-next-surah off
//   freeze=1   with sim=1: stay on the first verse instead of moving on
//   bm=S:V     reader: bookmark that verse
//   sim=1      reader: a recitation "plays" from verse 9, moving on every
//              1.5 s, so the cost of following a voice can be measured
//   season=    ramadan | lastten | fitr | dhul | adha | none  (pins that theme)
//   h=M-D      today's Hijri month-day (this Hijri year): resolves the real
//              seasons for that day, e.g. h=9-12, h=9-23, h=10-1, h=12-9
//   ht=HH:MM   the time of day for h= (default 12:00; 20:00 is after maghrib)
//   mode=      auto | pinned | off   (seasonal mode; default auto)
//   dark=1     dark theme (default light)   lang=en  English interface
//   intro=1    let the seasonal opening film play (off in shots)
//   chips=1    switch on every optional seasonal card
//   p=seasonal the Seasonal look settings page; p=prayertab the prayer tab
//   loc=       guess (no fix: the "we could not find you" banner) |
//              wait (first run, the fix never arrives); default is a person
//              in Damanhour with a saved place
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/services/app_audio.dart';
import 'package:islamic_app/core/services/app_services.dart';
import 'package:islamic_app/core/services/azkar_data_service.dart';
import 'package:islamic_app/core/services/hijri_service.dart';
import 'package:islamic_app/core/services/seasonal_settings.dart';
import 'package:islamic_app/features/settings/presentation/pages/seasonal_settings_page.dart';
import 'package:islamic_app/features/azkar/data/azkar_progress_store.dart';
import 'package:islamic_app/features/settings/presentation/pages/design_gallery_page.dart';
import 'package:islamic_app/core/services/notification_router.dart';
import 'package:islamic_app/features/home/data/custom_wird_store.dart';
import 'package:islamic_app/features/home/domain/custom_wird.dart';
import 'package:islamic_app/features/home/presentation/providers/ayah_provider.dart';
import 'package:islamic_app/features/haramain/data/haramain_schedule_repository.dart';
import 'package:islamic_app/features/haramain/domain/haramain_week.dart';
import 'package:islamic_app/features/haramain/presentation/pages/haramain_imams_page.dart';
import 'package:islamic_app/features/haramain/presentation/providers/haramain_provider.dart';
import 'package:islamic_app/features/broadcasts/data/broadcast_catalogue.dart';
import 'package:islamic_app/features/broadcasts/domain/broadcast.dart';
import 'package:islamic_app/features/broadcasts/presentation/pages/broadcasts_page.dart';
import 'package:islamic_app/features/prayer_times/data/prayer_log_store.dart';
import 'package:islamic_app/features/prayer_times/data/services/mosque_finder.dart';
import 'package:islamic_app/features/prayer_times/domain/nearby_mosque.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/hijri_calendar_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/monthly_timetable_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/nearby_mosques_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/prayer_settings_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/qibla_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/travel_mode_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/providers/nearby_mosques_provider.dart';
import 'package:islamic_app/features/quran/data/bookmark_store.dart';
import 'package:islamic_app/features/quran/data/hifz_store.dart';
import 'package:islamic_app/features/quran/data/reader_tour_store.dart';
import 'package:islamic_app/features/quran/data/reading_progress_store.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_backend.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_store.dart';
import 'package:islamic_app/features/quran/domain/entities/hifz_item.dart';
import 'package:islamic_app/features/quran/domain/entities/khatmah_plan.dart';
import 'package:islamic_app/features/quran/domain/entities/passage_progress.dart';
import 'package:islamic_app/features/quran/domain/entities/tilawa_event.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_quiz_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/now_playing_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/recitation_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/surah_audio_provider.dart';
import 'package:islamic_app/features/settings/presentation/pages/notification_center_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/settings_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/zakat_page.dart';
import 'package:islamic_app/main.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:just_audio/just_audio.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

final Map<String, String> _q = Uri.base.queryParameters;
bool get _audio => _q['audio'] == '1' || _q['p'] == 'player';
int get _surah => int.tryParse(_q['s'] ?? '') ?? 18;

// ---------------------------------------------------------------- fakes

/// "Al-Fatiha, Maher Al-Muaiqly, playing" for the player page and the capsule,
/// "Al-Kahf" for everything else.
class _FakeSurah extends SurahAudioController {
  @override
  SurahPlaybackState build() => SurahPlaybackState(
    surahNumber: _q['p'] == 'player' ? 1 : _surah,
    reciterId: 'ar.mahermuaiqly',
    playing: true,
  );
}

/// A recitation that advances by itself, with no audio: the reader sees the
/// same state changes a real one would cause (the verse highlight and the
/// scroll that follows it).
class _FakeVerseAudio extends QuranAudioController {
  Timer? _timer;

  @override
  QuranAudioState build() {
    ref.onDispose(() => _timer?.cancel());
    final keys = [
      for (final verse in QuranLocalService.versesOfSurah(_surah)) verse.key,
    ];
    var index = 8;
    _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (_q['freeze'] == '1') return;
      index = (index + 1) % keys.length;
      state = state.copyWith(currentIndex: index);
    });
    return QuranAudioState(queue: keys, currentIndex: index, playing: true);
  }
}

class _FakeMosques extends NearbyMosquesController {
  @override
  NearbyMosquesState build() {
    NearbyMosque m(
      int i,
      String ar,
      String en,
      double d,
      double b, {
      bool musalla = false,
      String street = '',
    }) => NearbyMosque(
      osmType: 'node',
      osmId: i,
      latitude: 30.04,
      longitude: 31.23,
      distanceMetres: d,
      bearing: b,
      nameAr: ar,
      nameEn: en,
      street: street,
      isMusalla: musalla,
    );
    return NearbyMosquesState(
      radiusMetres: 2000,
      result: MosqueSearchResult(
        mosques: [
          m(
            1,
            'مسجد الرحمن',
            'Al-Rahman Mosque',
            140,
            20,
            street: 'شارع النصر',
          ),
          m(2, 'مسجد التوحيد', 'Al-Tawhid Mosque', 380, 110),
          m(3, 'جامع السلام الكبير', 'Great Salam Mosque', 620, 200),
          m(4, 'مصلى المول', 'Mall prayer room', 910, 280, musalla: true),
          m(
            5,
            'مسجد الفتح',
            'Al-Fath Mosque',
            1450,
            330,
            street: 'شارع الجمهورية',
          ),
          m(6, 'مسجد النور', 'Al-Nour Mosque', 1890, 60),
        ],
        latitude: 30.04,
        longitude: 31.23,
        radiusMetres: 2000,
        fetchedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> load({bool refresh = false}) async {}

  @override
  Future<void> setRadius(int metres) async {
    state = state.copyWith(radiusMetres: metres);
  }
}

class _FakeHaramain extends HaramainScheduleRepository {
  ImamEntry _e(String name) => ImamEntry(rawName: name, displayName: name);

  late final HaramainWeek _week = HaramainWeek(
    startHijri: '19 جمادى الأولى',
    endHijri: '25 جمادى الأولى',
    hijriYear: 1448,
    endsOn: DateTime.utc(2026, 12, 5),
    fetchedAt: DateTime.now(),
    sourceUrl: 'https://example.invalid',
    haram: {
      HaramainPrayer.fajr: _e('ياسر الدوسري'),
      HaramainPrayer.dhuhr: _e('ماهر المعيقلي'),
      HaramainPrayer.asr: _e('بندر بليلة'),
      HaramainPrayer.maghrib: _e('عبدالله الجهني'),
      HaramainPrayer.isha: _e('عبدالرحمن السديس'),
    },
    nabawi: {
      HaramainPrayer.fajr: _e('صلاح البدير'),
      HaramainPrayer.dhuhr: _e('عبدالمحسن القاسم'),
      HaramainPrayer.asr: _e('أحمد بن علي الحذيفي'),
      HaramainPrayer.maghrib: _e('علي بن عبدالرحمن الحذيفي'),
      HaramainPrayer.isha: _e('عبدالباري الثبيتي'),
    },
  );

  @override
  Future<HaramainWeek?> loadCached() async => _week;

  @override
  Future<HaramainRefreshResult> refresh({bool force = false}) async =>
      HaramainRefreshResult(week: _week);
}

/// The recitation engine, scripted: it "hears" the passage word by word.
class _FakeListener implements TilawaListener {
  final StreamController<TilawaEvent> _c = StreamController.broadcast();
  Timer? _timer;
  Timer? _levels;
  var _tick = 0;

  @override
  Stream<TilawaEvent> get events => _c.stream;

  @override
  Widget get view => const SizedBox.shrink();

  @override
  Future<void> load(TilawaTier tier) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _c.add(const TilawaReady('full'));
  }

  @override
  Future<bool> start({int? surah, int? fromAyah, int? toAyah}) async {
    _c.add(const TilawaListening());
    _levels = Timer.periodic(const Duration(milliseconds: 100), (t) {
      _tick++;
      final db =
          -34 +
          18 * (0.5 + 0.5 * math.sin(_tick / 3)) +
          6 * math.sin(_tick * 1.7);
      _c.add(TilawaLevel(db, 600 + (_tick % 5) * 40));
    });
    if (surah != null) {
      _runPassage(surah, fromAyah!, toAyah!);
    } else {
      _runIdentify();
    }
    return true;
  }

  /// Free recitation: the engine recognises Al-Ikhlas verse by verse.
  void _runIdentify() {
    const trail = [(112, 1), (112, 2), (112, 3)];
    var i = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 1400), (t) {
      if (i >= trail.length || i >= (int.tryParse(_q['stop'] ?? '') ?? 99)) {
        t.cancel();
        return;
      }
      final (s, a) = trail[i++];
      _c.add(
        TilawaPosition(
          state: TrackState.locked,
          expected: null,
          observed: WordPosition(s, a, 1),
          spanStart: WordPosition(s, a, 1),
          spanEnd: WordPosition(s, a, 1),
          confidence: 1,
        ),
      );
    });
  }

  void _runPassage(int surah, int from, int to) {
    final words = <WordPosition>[];
    for (var a = from; a <= to; a++) {
      final n =
          PassageProgress.splitWords(
            QuranLocalService.verse(surah, a).text,
          ).length;
      for (var w = 1; w <= n; w++) {
        words.add(WordPosition(surah, a, w));
      }
    }
    final stopAt = int.tryParse(_q['stop'] ?? '');
    var i = 0;
    final start = words.first;
    _timer = Timer.periodic(const Duration(milliseconds: 160), (t) {
      final limit = stopAt ?? words.length;
      if (i >= words.length || i >= limit) {
        t.cancel();
        if (stopAt == null) {
          Future<void>.delayed(const Duration(milliseconds: 900), () {
            if (!_c.isClosed) {
              _stop();
            }
          });
        }
        return;
      }
      final w = words[i++];
      _c.add(
        TilawaPosition(
          state: TrackState.locked,
          expected: w,
          observed: w,
          spanStart: start,
          spanEnd: w,
          confidence: 1,
        ),
      );
    });
  }

  void _stop() {
    _timer?.cancel();
    _levels?.cancel();
    _c.add(const TilawaDone([]));
  }

  @override
  Future<void> stop() async => _stop();

  @override
  Future<void> dispose() async {
    _timer?.cancel();
    _levels?.cancel();
    await _c.close();
  }
}

class _FakeBackend implements TilawaBackend {
  @override
  bool get isSupported => true;

  @override
  Future<TilawaTier?> installedTier() async => TilawaTier.full;

  @override
  Future<bool> isInstalled(TilawaTier tier) async => true;

  @override
  Future<void> preferTier(TilawaTier tier) async {}

  @override
  Stream<TilawaDownloadProgress> download(TilawaTier tier) async* {}

  @override
  void cancelDownload() {}

  @override
  int totalBytesFor(TilawaTier tier) =>
      tier == TilawaTier.full ? 101000000 : 58000000;

  @override
  TilawaListener createListener() => _FakeListener();
}

// ----------------------------------------------------------------- data

/// A silent WAV of [seconds], so the real player has a duration to show.
Uint8List _silence(int seconds) {
  const rate = 8000;
  final n = rate * seconds;
  final b = ByteData(44 + n);
  void tag(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  b.setUint32(4, 36 + n, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, rate, Endian.little);
  b.setUint32(28, rate, Endian.little);
  b.setUint16(32, 1, Endian.little);
  b.setUint16(34, 8, Endian.little);
  tag(36, 'data');
  b.setUint32(40, n, Endian.little);
  for (var i = 0; i < n; i++) {
    b.setUint8(44 + i, 128);
  }
  return b.buffer.asUint8List();
}

Future<void> _seed() async {
  final prefs = appPreferences;
  final now = DateTime.now();

  // A place on file, as on any phone that has been opened before. Without one
  // the dashboard waits for a fix (and a headless browser never gives one).
  if (_q['loc'] != 'wait') {
    await prefs.setDouble(AppConstants.userLatitudeKey, 31.0345728);
    await prefs.setDouble(AppConstants.userLongitudeKey, 30.4676864);
  }

  // The seasonal look, the theme and the language, from the query.
  await prefs.setString(
    AppConstants.themeModeKey,
    _q['dark'] == '1' ? 'ThemeMode.dark' : 'ThemeMode.light',
  );
  await prefs.setString(AppConstants.localeKey, _q['lang'] == 'en' ? 'en' : 'ar');
  final pinnedSeason = const {
    'ramadan': 'ramadan',
    'lastten': 'lastTenNights',
    'fitr': 'eidFitr',
    'dhul': 'dhulHijjah',
    'adha': 'eidAdha',
  }[_q['season']];
  final seasonMode = _q['mode'] ?? (pinnedSeason != null ? 'pinned' : 'auto');
  await prefs.setString(SeasonalSettingsStore.modeKey, seasonMode);
  if (pinnedSeason != null) {
    await prefs.setString(SeasonalSettingsStore.pinnedKey, pinnedSeason);
  }
  await prefs.setBool(SeasonalSettingsStore.neverAskKey, true);
  // The opening film is covered by its own check; shots skip it unless intro=1.
  await prefs.setBool('seasonal_intro_enabled', _q['intro'] == '1');
  for (final chip in SeasonalChip.values) {
    await prefs.setBool(chip.prefKey, _q['chips'] == '1');
  }

  // The reader: page colour and title shape come from the query.
  final settings = <String, Object?>{
    'theme': _q['rt'] ?? 'auto',
    'titleStyle': _q['ts'] ?? 'auto',
    'reciterChosen': true,
    'reciterCode': 'ar.mahermuaiqly',
    'viewMode': _q['view'] ?? 'continuous',
    'showTajweed': _q['tj'] == '1',
    'swipeToNextSurah': _q['swipe'] != '0',
  };
  await prefs.setString(AppConstants.readerSettingsKey, jsonEncode(settings));
  await prefs.setBool(ReaderTourStore.dismissedKey, true);
  // "Last read": Al-Kahf, verse 45 (the home dashboard's continue card).
  await prefs.setInt('last_read_surah_id', 18);
  await prefs.setInt('last_read_verse_num', 45);

  // Thirty days of prayers: mostly on time, a few in the mosque, a few missed.
  const pattern = [
    PrayerRecord.mosque,
    PrayerRecord.congregation,
    PrayerRecord.alone,
    PrayerRecord.mosque,
    PrayerRecord.alone,
  ];
  for (var back = 1; back <= 30; back++) {
    final day = DateTime(now.year, now.month, now.day - back);
    for (var p = 0; p < 5; p++) {
      if ((back * 7 + p * 3) % 11 == 0) {
        continue;
      }
      await PrayerLogStore.set(
        prefs,
        day,
        PrayerLogStore.prayerIds[p],
        pattern[(back + p) % 5],
      );
    }
  }
  await PrayerLogStore.set(prefs, now, 'fajr', PrayerRecord.mosque);
  await PrayerLogStore.set(prefs, now, 'dhuhr', PrayerRecord.congregation);
  await PrayerLogStore.set(prefs, now, 'asr', PrayerRecord.alone);

  // A wird of the reader's own, half done.
  final items = [
    const CustomWirdItem(
      id: 'w1',
      kind: WirdKind.surah,
      title: 'سورة الملك',
      target: 1,
      reference: '67',
    ),
    const CustomWirdItem(
      id: 'w2',
      kind: WirdKind.tasbih,
      title: 'سبحان الله وبحمده',
      target: 100,
    ),
    const CustomWirdItem(
      id: 'w3',
      kind: WirdKind.surah,
      title: 'سورة السجدة',
      target: 1,
      reference: '32',
    ),
    const CustomWirdItem(
      id: 'w4',
      kind: WirdKind.juz,
      title: 'الجزء ٢٩',
      target: 1,
      reference: '29',
    ),
  ];
  await CustomWirdStore.writeItems(prefs, items);
  await CustomWirdStore.writeProgress(prefs, {'w1': 1, 'w2': 64});

  // Reading: a fortnight's streak, a 90-day khatmah two weeks in and a little
  // ahead of its plan, five of today's seven pages done.
  final reading = ReadingProgressStore();
  var page = 1;
  for (var back = 13; back >= 0; back--) {
    final pages = back == 0 ? 5 : 8;
    for (var k = 0; k < pages; k++) {
      await reading.recordPage(
        page++,
        when: DateTime(now.year, now.month, now.day - back, 6 + k),
      );
    }
  }
  await reading.addMinutes(32);
  final plan = KhatmahPlan(
    startDate: DateTime(now.year, now.month, now.day - 13),
    days: 90,
  );
  await prefs.setString(AppConstants.khatmahPlanKey, plan.encode());

  // Morning adhkar: most of the chapter said.
  try {
    final data = await AzkarDataService().loadAzkarData();
    for (final c in (data['categories'] as List? ?? [])) {
      if (c['id']?.toString() != 'morning') {
        continue;
      }
      final counts = <int, int>{};
      final list = (c['azkar'] as List? ?? []);
      for (var i = 0; i < list.length; i++) {
        if (i < list.length - 9) {
          counts[(list[i]['id'] as num).toInt()] =
              (list[i]['count'] as num?)?.toInt() ?? 1;
        }
      }
      await AzkarProgressStore.saveCounts(prefs, 'morning', counts);
    }
  } catch (e) {
    debugPrint('azkar seed failed: $e');
  }

  // The radio list is fetched in the real app; here it is "already cached".
  const stations = [
    'إذاعة القرآن الكريم من السعودية',
    'إذاعة مشاري العفاسي',
    'إذاعة ماهر المعيقلي',
    'إذاعة محمود خليل الحصري',
    'إذاعة محمد صديق المنشاوي',
    'إذاعة عبد الباسط عبد الصمد',
    'إذاعة عبد الرحمن السديس',
    'إذاعة تلاوات خاشعة',
    'إذاعة القرآن الكريم من المغرب',
    'إذاعة القرآن الكريم من الكويت',
    'إذاعة القرآن الكريم من الإمارات',
  ];
  final fetched = [
    for (var i = 0; i < stations.length; i++)
      Broadcast(
        id: 'radio:${100 + i}',
        name: stations[i],
        url: 'https://example.invalid/radio/$i',
        kind: BroadcastKind.radio,
      ),
  ]..sort((a, b) => a.name.compareTo(b.name));
  await prefs.setString(
    BroadcastCatalogue.cacheKey,
    jsonEncode([
      for (final b in BroadcastCatalogue.merge(
        BroadcastCatalogue.pinned,
        fetched,
      ))
        b.toJson(),
    ]),
  );
  await prefs.setInt(
    BroadcastCatalogue.cachedAtKey,
    now.millisecondsSinceEpoch,
  );

  // Bookmarks, so the pages that list them are not empty.
  final bookmarks = BookmarkStore();
  await bookmarks.save(
    QuranBookmark(
      surahNumber: 18,
      verseNumber: 10,
      surahName: 'الكهف',
      createdAt: now,
      tag: BookmarkTag.memorize,
      note: 'دعاء الفتية، أحفظه هذا الأسبوع بإذن الله',
      preview:
          'إِذْ أَوَى الْفِتْيَةُ إِلَى الْكَهْفِ فَقَالُوا رَبَّنَا آتِنَا مِن لَّدُنكَ رَحْمَةً',
    ),
  );

  // bm=S:V adds a bookmark on that verse, so the reader's saved-verse tint
  // can be looked at next to the playing and the selected ones.
  final bm = (_q['bm'] ?? '').split(':');
  if (bm.length == 2) {
    await bookmarks.save(
      QuranBookmark(
        surahNumber: int.parse(bm[0]),
        verseNumber: int.parse(bm[1]),
        surahName: 'البقرة',
        createdAt: now,
        tag: BookmarkTag.memorize,
        preview: '',
      ),
    );
  }

  // The memorisation desk: two due, two settled.
  final hifz = HifzStore();
  await hifz.save(HifzItem.fresh(surahNumber: 114, fromAyah: 1, toAyah: 6));
  await hifz.save(HifzItem.fresh(surahNumber: 112, fromAyah: 1, toAyah: 4));
  await hifz.save(
    HifzItem.fresh(
      surahNumber: 78,
      fromAyah: 1,
      toAyah: 5,
    ).copyWith(box: 3, reviews: 4, dueDate: now.add(const Duration(days: 6))),
  );
  await hifz.save(
    HifzItem.fresh(
      surahNumber: 1,
      fromAyah: 1,
      toAyah: 7,
    ).copyWith(box: 5, reviews: 9, dueDate: now.add(const Duration(days: 20))),
  );
}

/// `h=9-12&ht=20:00`: that Hijri day of this Hijri year, at that time.
DateTime Function() get _fakeNow {
  final parts = (_q['h'] ?? '9-1').split('-');
  final month = int.parse(parts[0]);
  final day = int.parse(parts[1]);
  final hijriYear = HijriService.fromGregorian(DateTime.now()).hYear;
  final date = HijriService.toGregorian(hijriYear, month, day);
  final clock = (_q['ht'] ?? '12:00').split(':');
  final moment = DateTime(
    date.year,
    date.month,
    date.day,
    int.parse(clock[0]),
    int.parse(clock[1]),
  );
  return () => moment;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  await AppServices.initialize();
  await initializeThemeProvider();
  try {
    await _seed();
  } catch (e) {
    debugPrint('seed failed: $e');
  }
  if (_audio) {
    AppAudio.claim(AudioOwner.surah);
    if (_q['p'] == 'player') {
      try {
        await AppAudio.player.setAudioSource(
          AudioSource.uri(
            Uri.dataFromBytes(_silence(38), mimeType: 'audio/wav'),
          ),
        );
        await AppAudio.player.seek(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('player source failed: $e');
      }
    }
  }
  runApp(
    ProviderScope(
      overrides: [
        if (_audio) surahAudioProvider.overrideWith(_FakeSurah.new),
        if (_q['sim'] == '1')
          quranAudioProvider.overrideWith(_FakeVerseAudio.new),
        if (_q['h'] != null) seasonalNowProvider.overrideWithValue(_fakeNow),
        if (_q['loc'] == 'guess')
          currentLocationCoordinatesProvider.overrideWith(
            (ref) async => const UserCoordinates(
              latitude: 31.0345728,
              longitude: 30.4676864,
              source: LocationSource.fallback,
              issue: LocationIssue.servicesOff,
            ),
          ),
        if (_q['loc'] == 'wait')
          currentLocationCoordinatesProvider.overrideWith(
            (ref) => Completer<UserCoordinates>().future,
          ),
        nearbyMosquesProvider.overrideWith(_FakeMosques.new),
        haramainRepositoryProvider.overrideWithValue(_FakeHaramain()),
        dailyAyahProvider.overrideWith((ref) async {
          ref.watch(dailyAyahIndexProvider);
          return {
            'number': 3,
            'text':
                'هُوَ الَّذِي يُصَوِّرُكُمْ فِي الْأَرْحَامِ كَيْفَ يَشَاءُ ۚ لَا إِلَٰهَ إِلَّا هُوَ الْعَزِيزُ الْحَكِيمُ',
            'numberInSurah': 6,
            'surah': {
              'name': 'سُورَةُ آلِ عِمْرَانَ',
              'englishName': 'Ali Imran',
            },
          };
        }),
      ],
      child: const IslamicApp(),
    ),
  );

  final page = _q['p'];
  if (page == null || page == 'home') {
    return;
  }
  final delay = int.tryParse(_q['delay'] ?? '') ?? 2500;
  Timer(Duration(milliseconds: delay), () {
    final nav = appNavigatorKey.currentState;
    final ctx = appNavigatorKey.currentContext;
    if (nav == null || ctx == null) {
      return;
    }
    Widget? widget;
    switch (page) {
      case 'reader':
        widget = SurahReaderPage(
          surahNumber: _surah,
          initialVerse: int.tryParse(_q['v'] ?? ''),
        );
      case 'recitation':
        widget = RecitationPage(
          surahNumber: 114,
          fromAyah: 1,
          toAyah: 6,
          backend: _FakeBackend(),
        );
      case 'recitation_done':
        widget = RecitationPage(
          surahNumber: 112,
          fromAyah: 1,
          toAyah: 4,
          backend: _FakeBackend(),
        );
      case 'identify':
        widget = RecitationPage.identify(backend: _FakeBackend());
      case 'hifz':
        widget = const HifzPage();
      case 'quiz':
        widget = const HifzQuizPage();
      case 'qibla':
        widget = QiblaPage(
          headingStream: Stream<double>.periodic(
            const Duration(milliseconds: 50),
            (_) => double.tryParse(_q['h'] ?? '') ?? 112.0,
          ),
        );
      case 'hijri':
        widget = const HijriCalendarPage();
      case 'monthly':
        MonthlyTimetablePage.open(ctx);
      case 'mosques':
        NearbyMosquesPage.open(ctx);
      case 'prayer_settings':
        widget = const PrayerSettingsPage();
      case 'travel':
        TravelModePage.open(ctx);
      case 'settings':
        widget = const SettingsPage();
      case 'notifications':
        widget = const NotificationCenterPage();
      case 'zakat':
        widget = const ZakatPage();
      case 'haramain':
        HaramainImamsPage.open(ctx);
      case 'broadcasts':
        BroadcastsPage.open(ctx);
      case 'player':
        NowPlayingPage.open(ctx);
      case 'gallery':
        widget = const DesignGalleryPage();
      case 'seasonal':
        widget = const SeasonalSettingsPage();
      case 'prayertab':
        ProviderScope.containerOf(ctx)
            .read(mainTabIndexProvider.notifier)
            .setIndex(4);
    }
    if (widget != null) {
      final w = widget;
      nav.push(MaterialPageRoute<void>(builder: (_) => w));
    }
  });
}
