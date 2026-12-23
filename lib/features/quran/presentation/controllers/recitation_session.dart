import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/app_audio.dart';
import '../../../../core/utils/app_logger.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/tilawa_backend.dart';
import '../../data/services/tilawa_store.dart';
import '../../domain/entities/lag_watch.dart';
import '../../domain/entities/passage_progress.dart';
import '../../domain/entities/recitation_summary.dart';
import '../../domain/entities/tilawa_event.dart';

/// The engine and the model files. A test or a preview puts its own here.
final tilawaBackendProvider = Provider<TilawaBackend>(
  (_) => const DeviceTilawaBackend(),
);

enum RecitationPhase {
  checking,
  needsDownload,
  downloading,
  loading,
  ready,
  listening,
  failed,
}

/// What is being recited, in Hafs numbering.
@immutable
class RecitationPassage {
  const RecitationPassage(this.surah, this.fromAyah, this.toAyah);

  final int surah;
  final int fromAyah;
  final int toAyah;

  bool contains(int surah, int ayah) =>
      surah == this.surah && ayah >= fromAyah && ayah <= toAyah;

  @override
  bool operator ==(Object other) =>
      other is RecitationPassage &&
      other.surah == surah &&
      other.fromAyah == fromAyah &&
      other.toAyah == toAyah;

  @override
  int get hashCode => Object.hash(surah, fromAyah, toAyah);
}

/// The live meter's inputs, kept apart from the session's own notifications so
/// the ten-a-second level events repaint the mic and nothing else.
@immutable
class RecitationLevel {
  const RecitationLevel(this.db, this.lagMs);

  final double db;
  final int? lagMs;
}

/// One recitation: getting the listener ready, listening, and what was heard.
///
/// Everything about a recitation that is not pixels. The Mushaf page and the
/// "which verse is this?" page both draw from it.
class RecitationSession extends ChangeNotifier {
  RecitationSession(
    this._backend, {
    RecitationPassage? passage,
    Duration lagSustain = const Duration(seconds: 6),
  }) : _passage = passage,
       lag = LagWatch(sustain: lagSustain) {
    _reset();
    if (!_backend.isSupported) {
      _phase = RecitationPhase.failed;
      errorKey = 'recite_unavailable';
      return;
    }
    _attach(_backend.createListener());
    unawaited(_prepare());
  }

  final TilawaBackend _backend;
  final LagWatch lag;

  TilawaListener? _engine;
  StreamSubscription<TilawaEvent>? _events;
  StreamSubscription<TilawaDownloadProgress>? _download;
  bool _disposed = false;

  RecitationPhase _phase = RecitationPhase.checking;
  RecitationPhase get phase => _phase;
  bool get isListening => _phase == RecitationPhase.listening;

  double loadFraction = 0;
  double downloadFraction = 0;
  String? errorKey;

  /// The engine's own words for what went wrong, so a failure on a phone can
  /// be reported precisely.
  String? errorDetail;

  final ValueNotifier<RecitationLevel> level = ValueNotifier(
    const RecitationLevel(-90, null),
  );

  TilawaTier? _tier;
  bool _lagHintDismissed = false;

  /// The full model has been behind the reciter for a while, and a lighter one
  /// would keep up. A suggestion: the switch is never made for them.
  bool get suggestsLite =>
      lag.raised && !_lagHintDismissed && _tier != TilawaTier.lite;

  RecitationPassage? _passage;

  /// Null is free recitation: the session then names the verses it hears.
  RecitationPassage? get passage => _passage;

  PassageProgress? _progress;
  PassageProgress? get progress => _progress;

  /// Free recitation: the verses heard, newest last.
  final List<(int, int)> trail = [];

  /// Words the reciter asked to be shown. They are uncovered, not credited.
  final Set<int> peeked = {};

  List<TilawaMistake>? mistakes;
  RecitationSummary? summary;

  /// Keep this in the tree while the session lives: the engine runs in it.
  Widget get engineView => _engine?.view ?? const SizedBox.shrink();
  bool get hasEngine => _engine != null;

  /// Whether trying again could work: not where the phone cannot listen at all.
  bool get canRetry => _phase == RecitationPhase.failed && _backend.isSupported;

  int bytesFor(TilawaTier tier) => _backend.totalBytesFor(tier);

  void _changed() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _attach(TilawaListener listener) {
    _engine = listener;
    _events = listener.events.listen(_onEvent);
  }

  /// Let go of the listener: its page leaves the tree with it.
  void _detach() {
    unawaited(_events?.cancel());
    unawaited(_engine?.dispose());
    _events = null;
    _engine = null;
  }

  /// Load the listener if everything is already on the phone; otherwise ask
  /// before downloading it.
  Future<void> _prepare() async {
    final tier = await _backend.installedTier();
    if (_disposed) {
      return;
    }
    if (tier == null) {
      _phase = RecitationPhase.needsDownload;
      _changed();
      return;
    }
    _phase = RecitationPhase.loading;
    _tier = tier;
    _changed();
    await _engine?.load(tier);
  }

  /// Recite something else. Ignored while listening.
  void setPassage(RecitationPassage? passage) {
    if (isListening || passage == _passage) {
      return;
    }
    _passage = passage;
    _reset();
    _changed();
  }

  /// Fetch every file the listener needs, once.
  void startDownload(TilawaTier tier) {
    _phase = RecitationPhase.downloading;
    downloadFraction = 0;
    errorKey = null;
    _changed();
    unawaited(_download?.cancel());
    _download = _backend.download(tier).listen((progress) {
      if (_disposed) {
        return;
      }
      switch (progress.state) {
        case TilawaDownloadState.downloading:
          downloadFraction = progress.ratio;
        case TilawaDownloadState.installed:
          unawaited(_prepare());
        case TilawaDownloadState.failed:
          _phase = RecitationPhase.needsDownload;
          errorKey = 'recite_download_failed';
        case TilawaDownloadState.cancelled:
          _phase = RecitationPhase.needsDownload;
      }
      _changed();
    });
  }

  void cancelDownload() => _backend.cancelDownload();

  void _onEvent(TilawaEvent event) {
    if (_disposed) {
      return;
    }
    final progress = _progress;
    switch (event) {
      case TilawaLevel():
        final raised = lag.update(event.lagMs, DateTime.now());
        level.value = RecitationLevel(event.db, lag.smoothedMs);
        if (!raised) {
          return;
        }
      case TilawaProgress():
        loadFraction = event.fraction;
      case TilawaReady():
        _phase = RecitationPhase.ready;
      case TilawaListening():
        _phase = RecitationPhase.listening;
      case TilawaPosition():
        if (progress == null) {
          final at = event.observed;
          if (at == null ||
              (trail.isNotEmpty && trail.last == (at.surah, at.ayah))) {
            return;
          }
          trail.add((at.surah, at.ayah));
        } else if (!progress.apply(event)) {
          return;
        }
      case TilawaChecker():
        if (progress == null || !progress.apply(event)) {
          return;
        }
      case TilawaDone():
        _phase = RecitationPhase.ready;
        mistakes = event.mistakes;
        if (progress != null) {
          progress.finish();
          summary = RecitationSummary.of(progress, mistakes: event.mistakes);
        }
      case TilawaFailure():
        _fail(event);
      case TilawaBooted():
        return;
    }
    _changed();
  }

  void _fail(TilawaFailure failure) {
    errorDetail = '${failure.stage} · ${failure.name}: ${failure.message}';
    final denied =
        failure.name == 'MicrophoneError' &&
        failure.message.toLowerCase().contains('denied');
    final gone = failure.name == TilawaFailure.pageGone;
    errorKey =
        gone
            ? 'recite_page_gone'
            : failure.stage != 'load' && denied
            ? 'recite_no_permission'
            : 'recite_failed';
    if (gone) {
      _detach();
    }
    // A failed load leaves nothing to listen with; anything else can be
    // retried straight away.
    _phase =
        failure.stage == 'load'
            ? RecitationPhase.failed
            : RecitationPhase.ready;
  }

  void _reset() {
    final passage = _passage;
    _progress =
        passage == null
            ? null
            : PassageProgress(
              surah: passage.surah,
              words: {
                for (
                  var ayah = passage.fromAyah;
                  ayah <= passage.toAyah;
                  ayah++
                )
                  ayah: PassageProgress.splitWords(
                    QuranLocalService.verseText(passage.surah, ayah),
                  ),
              },
            );
    trail.clear();
    peeked.clear();
    mistakes = null;
    summary = null;
    errorKey = null;
    errorDetail = null;
    lag.reset();
    _lagHintDismissed = false;
  }

  /// Back to a clean page, ready to be recited again.
  void clear() {
    if (isListening) {
      return;
    }
    _reset();
    _changed();
  }

  Future<void> retryLoad() async {
    _phase = RecitationPhase.checking;
    errorKey = null;
    loadFraction = 0;
    // A page that failed to load may never load; a new one starts clean.
    _detach();
    _attach(_backend.createListener());
    _changed();
    await _prepare();
  }

  Future<void> toggle() => isListening ? stop() : start();

  Future<void> stop() async => _engine?.stop();

  Future<void> start() async {
    final engine = _engine;
    if (engine == null || _phase != RecitationPhase.ready) {
      return;
    }
    _reset();
    _changed();
    // Whatever the app is playing stops first. A recitation playing out of the
    // speaker is heard by the microphone (and mistaken for the reciter), and
    // two things competing for the audio session at the same moment is where
    // some phones stutter.
    await _pausePlayback();
    final passage = _passage;
    final granted = await engine.start(
      surah: passage?.surah,
      fromAyah: passage?.fromAyah,
      toAyah: passage?.toAyah,
    );
    if (!granted) {
      errorKey = 'recite_no_permission';
      _changed();
    }
  }

  static Future<void> _pausePlayback() async {
    try {
      if (AppAudio.isCreated && AppAudio.player.playing) {
        await AppAudio.player.pause();
      }
    } catch (e) {
      AppLogger.warning('Could not pause playback before listening: $e');
    }
  }

  /// Uncover the next word the reciter is stuck on.
  void peekNext() {
    final progress = _progress;
    if (progress == null) {
      return;
    }
    for (var i = progress.furthestHeard + 1; i < progress.length; i++) {
      if (progress.statusAt(i) == WordStatus.pending && peeked.add(i)) {
        _changed();
        return;
      }
    }
  }

  void dismissLiteHint() {
    _lagHintDismissed = true;
    _changed();
  }

  /// The reciter chose the lighter model after the lag hint. Never automatic.
  Future<void> switchToLite() async {
    await _backend.preferTier(TilawaTier.lite);
    if (isListening) {
      await stop();
    }
    final installed = await _backend.isInstalled(TilawaTier.lite);
    if (_disposed) {
      return;
    }
    if (!installed) {
      startDownload(TilawaTier.lite);
      return;
    }
    // A fresh listener: simplest way to be sure the heavy model is gone.
    await _events?.cancel();
    await _engine?.dispose();
    if (_disposed) {
      return;
    }
    _phase = RecitationPhase.loading;
    loadFraction = 0;
    _tier = TilawaTier.lite;
    lag.reset();
    _lagHintDismissed = false;
    _attach(_backend.createListener());
    _changed();
    await _engine!.load(TilawaTier.lite);
  }

  @override
  void dispose() {
    if (_phase == RecitationPhase.downloading) {
      _backend.cancelDownload();
    }
    _disposed = true;
    unawaited(_download?.cancel());
    unawaited(_events?.cancel());
    unawaited(_engine?.dispose());
    level.dispose();
    super.dispose();
  }
}
