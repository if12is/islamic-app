// UNCOMMITTED design harness for the hifz / recitation pages.
//
//   flutter build web --release --no-tree-shake-icons --no-web-resources-cdn \
//     -t tool/web_check/preview_hifz.dart --output build/web_hifz
//
// Query: ?scene=check|skip|wrong|identify|download|downloading|loading|error|
//        hifz|empty|review|quiz  &speed=1  &stop=N (hold after N words)
//        &lag=1 (engine lag ramps up)  &lite=1
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_app/core/services/app_services.dart';
import 'package:islamic_app/core/services/notification_router.dart';
import 'package:islamic_app/features/quran/data/hifz_store.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_backend.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_store.dart';
import 'package:islamic_app/features/quran/domain/entities/hifz_item.dart';
import 'package:islamic_app/features/quran/domain/entities/passage_progress.dart';
import 'package:islamic_app/features/quran/domain/entities/tilawa_event.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_quiz_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_review_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/recitation_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/hifz_provider.dart';
import 'package:islamic_app/main.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

final Map<String, String> _q = Uri.base.queryParameters;
String get _scene => _q['scene'] ?? 'check';
double get _speed => double.tryParse(_q['speed'] ?? '') ?? 1;
int? get _stopAt => int.tryParse(_q['stop'] ?? '');

class _MemoryStore extends HifzStore {
  final Map<String, HifzItem> _items = {
    for (final i in [
      HifzItem.fresh(surahNumber: 114, fromAyah: 1, toAyah: 6),
      HifzItem.fresh(surahNumber: 112, fromAyah: 1, toAyah: 4),
      HifzItem.fresh(surahNumber: 78, fromAyah: 1, toAyah: 5).copyWith(
        box: 3,
        reviews: 4,
        dueDate: DateTime.now().add(const Duration(days: 6)),
      ),
      HifzItem.fresh(surahNumber: 1, fromAyah: 1, toAyah: 7).copyWith(
        box: 5,
        reviews: 9,
        dueDate: DateTime.now().add(const Duration(days: 20)),
      ),
    ])
      i.key: i,
  };

  @override
  Future<List<HifzItem>> all() async =>
      _scene == 'empty' ? [] : _items.values.toList();

  @override
  Future<void> save(HifzItem item) async => _items[item.key] = item;

  @override
  Future<void> remove(String key) async => _items.remove(key);

  @override
  Future<bool> contains(String key) async => _items.containsKey(key);
}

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
    if (_scene == 'loading') {
      var f = 0.0;
      Timer.periodic(const Duration(milliseconds: 200), (t) {
        f = (f + 0.02).clamp(0, 0.7);
        _c.add(TilawaProgress(stage: 'model', fraction: f, fromCache: true));
      });
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (_scene == 'error') {
      _c.add(
        const TilawaFailure(
          stage: 'load',
          name: 'TilawaLoadError',
          message: 'Failed to fetch model (HTTP 404) at /v1/models/full.onnx',
        ),
      );
      return;
    }
    _c.add(const TilawaReady('full'));
  }

  @override
  Future<bool> start({int? surah, int? fromAyah, int? toAyah}) async {
    _c.add(const TilawaListening());
    _levels = Timer.periodic(const Duration(milliseconds: 100), (t) {
      _tick++;
      final db =
          -34 + 18 * (0.5 + 0.5 * _sin(_tick / 3)) + 6 * _sin(_tick * 1.7);
      final lag = _q['lag'] == '1' ? 800 + _tick * 90 : 600 + (_tick % 5) * 40;
      _c.add(TilawaLevel(db, lag.clamp(0, 6000)));
    });
    if (surah == null) {
      _runIdentify();
    } else {
      _runPassage(surah, fromAyah!, toAyah!);
    }
    return true;
  }

  double _sin(num x) =>
      (x % 6.2831853).toDouble() < 3.14159
          ? 0.9 * ((x % 3.14159) / 3.14159 * 2 - 1).abs()
          : -0.9 * ((x % 3.14159) / 3.14159 * 2 - 1).abs();

  void _runIdentify() {
    final trail = [(112, 1), (112, 2), (112, 3), (114, 1)];
    var i = 0;
    _timer = Timer.periodic(Duration(milliseconds: (2200 / _speed).round()), (
      t,
    ) {
      if (i >= trail.length) {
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
    var i = 0;
    var skipped = false;
    var start = words.first;
    _timer = Timer.periodic(Duration(milliseconds: (650 / _speed).round()), (
      t,
    ) {
      final limit = _stopAt ?? words.length;
      if (i >= words.length || i >= limit) {
        if (_stopAt == null) {
          t.cancel();
          Future<void>.delayed(const Duration(milliseconds: 1200), () {
            if (!_c.isClosed) {
              _stop();
            }
          });
        }
        return;
      }
      var w = words[i];
      if ((_scene == 'skip' || _scene == 'unheard') &&
          w.ayah == 3 &&
          !skipped) {
        skipped = true;
        // jump past ayah 3 entirely
        while (i < words.length && words[i].ayah == 3) {
          i++;
        }
        if (i >= words.length) return;
        w = words[i];
        if (_scene == 'unheard') {
          start = w;
        }
        if (_scene == 'skip')
          _c.add(
            const TilawaChecker(
              id: 'o1',
              state: CheckerState.suspected,
              kind: MistakeKind.omittedWord,
              location: WordPosition(114, 3, 1),
              confidence: 0.8,
            ),
          );
        if (_scene == 'skip')
          Future<void>.delayed(const Duration(milliseconds: 1300), () {
            if (!_c.isClosed) {
              _c.add(
                const TilawaChecker(
                  id: 'o1',
                  state: CheckerState.confirmed,
                  kind: MistakeKind.omittedWord,
                  location: WordPosition(114, 3, 1),
                  confidence: 0.9,
                ),
              );
            }
          });
      }
      if (_scene == 'wrong' && w.ayah == 4 && w.word == 1) {
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (!_c.isClosed) {
            _c.add(
              const TilawaChecker(
                id: 'w1',
                state: CheckerState.confirmed,
                kind: MistakeKind.wrongWord,
                location: WordPosition(114, 4, 1),
                confidence: 0.9,
              ),
            );
          }
        });
      }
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
      i++;
    });
  }

  void _stop() {
    _timer?.cancel();
    _levels?.cancel();
    final mistakes = <TilawaMistake>[
      if (_scene == 'skip')
        const TilawaMistake(MistakeKind.omittedWord, WordPosition(114, 3, 1)),
      if (_scene == 'wrong')
        const TilawaMistake(MistakeKind.wrongWord, WordPosition(114, 4, 1)),
    ];
    _c.add(TilawaDone(mistakes));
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
  Future<TilawaTier?> installedTier() async {
    if (_scene == 'download' || _scene == 'downloading') {
      return null;
    }
    return _q['lite'] == '1' ? TilawaTier.lite : TilawaTier.full;
  }

  @override
  Future<bool> isInstalled(TilawaTier tier) async => true;

  @override
  Future<void> preferTier(TilawaTier tier) async {}

  @override
  Stream<TilawaDownloadProgress> download(TilawaTier tier) async* {
    for (var i = 0; i <= 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      yield TilawaDownloadProgress(
        state: TilawaDownloadState.downloading,
        received: i * 680000,
        total: 68000000,
      );
    }
  }

  @override
  void cancelDownload() {}

  @override
  int totalBytesFor(TilawaTier tier) =>
      tier == TilawaTier.full ? 101000000 : 58000000;

  @override
  TilawaListener createListener() => _FakeListener();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  await AppServices.initialize();
  await initializeThemeProvider();
  runApp(
    ProviderScope(
      overrides: [hifzStoreProvider.overrideWithValue(_MemoryStore())],
      child: const IslamicApp(),
    ),
  );
  Timer(const Duration(seconds: 7), () {
    final nav = appNavigatorKey.currentState;
    if (nav == null) {
      return;
    }
    Widget page;
    switch (_scene) {
      case 'hifz':
      case 'empty':
        page = const HifzPage();
      case 'review':
        page = HifzReviewPage(
          items: [
            HifzItem.fresh(surahNumber: 114, fromAyah: 1, toAyah: 6),
            HifzItem.fresh(surahNumber: 112, fromAyah: 1, toAyah: 4),
          ],
        );
      case 'quiz':
        page = const HifzQuizPage();
      case 'identify':
        page = RecitationPage.identify(backend: _FakeBackend());
      default:
        page = RecitationPage(
          surahNumber: 114,
          fromAyah: 1,
          toAyah: 6,
          backend: _FakeBackend(),
        );
    }
    nav.push(MaterialPageRoute<void>(builder: (_) => page));
  });
}
