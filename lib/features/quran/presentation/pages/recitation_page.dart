import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/app_audio.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../data/services/audio_download_service.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/tilawa_backend.dart';
import '../../data/services/tilawa_store.dart';
import '../../domain/entities/lag_watch.dart';
import '../../domain/entities/passage_progress.dart';
import '../../domain/entities/recitation_summary.dart';
import '../../domain/entities/tilawa_event.dart';
import '../widgets/tilawa_cards.dart';
import '../widgets/tilawa_identify_view.dart';
import '../widgets/tilawa_mic_button.dart';
import '../widgets/tilawa_passage_view.dart';
import '../widgets/tilawa_summary_card.dart';
import 'surah_reader_page.dart';

enum _Phase {
  checking,
  needsDownload,
  downloading,
  loading,
  ready,
  listening,
  failed,
}

/// Recite out loud and watch the Mushaf follow you, word by word.
///
/// Listening is done by [TilawaEngine]: entirely on the phone, no audio leaves
/// it. Two ways in:
///
///  * a known passage — the words are hidden (Tarteel-style, switchable) and
///    each one appears as it is recited; slips (a wrong, missed or extra word,
///    a skipped verse) are marked live;
///  * free recitation (the search field's door) — recite anything and the page
///    names the verse you are at.
class RecitationPage extends ConsumerStatefulWidget {
  const RecitationPage({
    super.key,
    required this.surahNumber,
    required this.fromAyah,
    required this.toAyah,
    this.backend,
    this.lagSustain = const Duration(seconds: 6),
  }) : startInIdentifyMode = false;

  /// Open straight into "which verse is this?", with no passage in mind.
  const RecitationPage.identify({
    super.key,
    this.backend,
    this.lagSustain = const Duration(seconds: 6),
  }) : surahNumber = 1,
       fromAyah = 1,
       toAyah = 1,
       startInIdentifyMode = true;

  final int surahNumber;
  final int fromAyah;
  final int toAyah;
  final bool startInIdentifyMode;

  /// A stand-in for the device's engine and model store. Only tests and design
  /// previews pass it.
  final TilawaBackend? backend;

  /// How long the engine must stay behind before the Lite hint appears. Only
  /// tests shorten it.
  final Duration lagSustain;

  @override
  ConsumerState<RecitationPage> createState() => _RecitationPageState();
}

/// The live meter's inputs, kept apart from the page state so the ten-a-second
/// level events repaint the mic and the status card only.
class _Live {
  const _Live(this.db, this.lagMs);

  final double db;
  final int? lagMs;
}

class _RecitationPageState extends ConsumerState<RecitationPage> {
  late final TilawaBackend _backend =
      widget.backend ?? const DeviceTilawaBackend();
  TilawaListener? _engine;
  StreamSubscription<TilawaEvent>? _sub;

  _Phase _phase = _Phase.checking;
  double _loadFraction = 0;
  double _downloadFraction = 0;
  StreamSubscription<TilawaDownloadProgress>? _download;
  String? _errorKey;

  /// The engine's own words for what went wrong, shown small under the
  /// message so a failure on a phone can be reported precisely.
  String? _errorDetail;

  final ValueNotifier<_Live> _live = ValueNotifier(const _Live(-90, null));

  /// The model the listener is running on, once loaded.
  TilawaTier? _tier;
  late final LagWatch _lag = LagWatch(sustain: widget.lagSustain);
  bool _lagHintDismissed = false;

  bool _identify = false;
  late PassageProgress _progress;

  /// Tarteel-style: words stay hidden until they are recited.
  bool _concealed = true;
  bool _firstLetterHint = false;

  /// Free recitation: the verses heard, newest last.
  final List<(int, int)> _trail = [];
  List<TilawaMistake>? _finalMistakes;
  RecitationSummary? _summary;

  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _verseKeys = {};
  int _scrolledToAyah = -1;

  @override
  void initState() {
    super.initState();
    _identify = widget.startInIdentifyMode;
    _progress = _buildProgress();
    if (!_backend.isSupported) {
      _phase = _Phase.failed;
      _errorKey = 'recite_unavailable';
      return;
    }
    _attach(_backend.createListener());
    unawaited(_prepare());
  }

  void _attach(TilawaListener listener) {
    _engine = listener;
    _sub = listener.events.listen(_onEvent);
  }

  /// Load the listener if everything is already on the phone; otherwise ask
  /// before downloading it.
  Future<void> _prepare() async {
    final tier = await _backend.installedTier();
    if (!mounted) {
      return;
    }
    if (tier != null) {
      setState(() {
        _phase = _Phase.loading;
        _tier = tier;
      });
      await _engine?.load(tier);
    } else {
      setState(() => _phase = _Phase.needsDownload);
    }
  }

  /// Fetch every file the listener needs, once.
  void _startDownload(TilawaTier tier) {
    setState(() {
      _phase = _Phase.downloading;
      _downloadFraction = 0;
      _errorKey = null;
    });
    unawaited(_download?.cancel());
    _download = _backend.download(tier).listen((progress) {
      if (!mounted) {
        return;
      }
      switch (progress.state) {
        case TilawaDownloadState.downloading:
          setState(() => _downloadFraction = progress.ratio);
        case TilawaDownloadState.installed:
          unawaited(_prepare());
        case TilawaDownloadState.failed:
          setState(() {
            _phase = _Phase.needsDownload;
            _errorKey = 'recite_download_failed';
          });
        case TilawaDownloadState.cancelled:
          setState(() => _phase = _Phase.needsDownload);
      }
    });
  }

  @override
  void dispose() {
    if (_phase == _Phase.downloading) {
      _backend.cancelDownload();
    }
    unawaited(_download?.cancel());
    unawaited(_sub?.cancel());
    unawaited(_engine?.dispose());
    _live.dispose();
    _scroll.dispose();
    super.dispose();
  }

  PassageProgress _buildProgress() => PassageProgress(
    surah: widget.surahNumber,
    words: {
      for (var ayah = widget.fromAyah; ayah <= widget.toAyah; ayah++)
        ayah: PassageProgress.splitWords(
          QuranLocalService.verse(widget.surahNumber, ayah).text,
        ),
    },
  );

  void _onEvent(TilawaEvent event) {
    if (!mounted) {
      return;
    }
    switch (event) {
      case TilawaLevel():
        final raised = _lag.update(event.lagMs, DateTime.now());
        _live.value = _Live(event.db, _lag.smoothedMs);
        if (raised) {
          setState(() {});
        }
        return;
      case TilawaProgress():
        setState(() => _loadFraction = event.fraction);
      case TilawaReady():
        setState(() => _phase = _Phase.ready);
      case TilawaListening():
        setState(() => _phase = _Phase.listening);
      case TilawaPosition():
        if (_identify) {
          final at = event.observed;
          if (at != null &&
              (_trail.isEmpty || _trail.last != (at.surah, at.ayah))) {
            setState(() => _trail.add((at.surah, at.ayah)));
          }
        } else if (_progress.apply(event)) {
          setState(() {});
          _followReciter();
        }
      case TilawaChecker():
        if (!_identify && _progress.apply(event)) {
          setState(() {});
        }
      case TilawaDone():
        setState(() {
          _phase = _Phase.ready;
          _finalMistakes = event.mistakes;
          if (!_identify) {
            _progress.finish();
            _summary = RecitationSummary.of(
              _progress,
              mistakes: event.mistakes,
            );
          }
        });
      case TilawaFailure():
        setState(() => _fail(event));
      case TilawaBooted():
        break;
    }
  }

  /// Keep the verse the reciter is at on screen.
  void _followReciter() {
    final furthest = _progress.furthestHeard;
    if (furthest < 0 || _phase != _Phase.listening) {
      return;
    }
    final ayah = _progress.keyAt(furthest).ayah;
    if (ayah == _scrolledToAyah) {
      return;
    }
    _scrolledToAyah = ayah;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _verseKeys[ayah]?.currentContext;
      if (!mounted || target == null) {
        return;
      }
      // Only follow when the verse is heading off the lower part of the
      // screen (or already above the header): a page that jumps for no reason
      // is worse than one that stays put.
      final box = target.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        final top = box.localToGlobal(Offset.zero).dy;
        final bottom = top + box.size.height;
        final screen = MediaQuery.sizeOf(context).height;
        if (top > 150 && bottom < screen * 0.62) {
          return;
        }
      }
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.22,
          duration:
              MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.slow,
          curve: AppMotion.enter,
        ),
      );
    });
  }

  void _fail(TilawaFailure failure) {
    _errorDetail = '${failure.stage} · ${failure.name}: ${failure.message}';
    final denied =
        failure.name == 'MicrophoneError' &&
        failure.message.toLowerCase().contains('denied');
    _errorKey = switch (failure.stage) {
      'load' => 'recite_failed',
      _ => denied ? 'recite_no_permission' : 'recite_failed',
    };
    // A failed load leaves nothing to listen with; anything else can be
    // retried straight away.
    _phase = failure.stage == 'load' ? _Phase.failed : _Phase.ready;
  }

  void _reset() {
    _progress = _buildProgress();
    _trail.clear();
    _finalMistakes = null;
    _summary = null;
    _errorKey = null;
    _errorDetail = null;
    _scrolledToAyah = -1;
    _lag.reset();
    _lagHintDismissed = false;
  }

  Future<void> _retryLoad() async {
    setState(() {
      _phase = _Phase.checking;
      _errorKey = null;
      _loadFraction = 0;
    });
    await _prepare();
  }

  Future<void> _toggle() async {
    final engine = _engine;
    if (engine == null) {
      return;
    }
    if (_phase == _Phase.listening) {
      await engine.stop();
      return;
    }
    if (_phase != _Phase.ready) {
      return;
    }
    setState(_reset);
    // Whatever the app is playing stops first. A recitation playing out of the
    // speaker is heard by the microphone (and mistaken for the reciter), and
    // two things competing for the audio session at the same moment is where
    // some phones stutter.
    await _pausePlayback();
    if (_scroll.hasClients) {
      unawaited(
        _scroll.animateTo(
          0,
          duration:
              MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.slow,
          curve: AppMotion.enter,
        ),
      );
    }
    final granted = await engine.start(
      surah: _identify ? null : widget.surahNumber,
      fromAyah: widget.fromAyah,
      toAyah: widget.toAyah,
    );
    if (!granted && mounted) {
      setState(() => _errorKey = 'recite_no_permission');
    }
  }

  Future<void> _pausePlayback() async {
    try {
      if (AppAudio.isCreated && AppAudio.player.playing) {
        await AppAudio.player.pause();
      }
    } catch (e) {
      AppLogger.warning('Could not pause playback before listening: $e');
    }
  }

  /// The reciter chose the lighter model after the lag hint. Never automatic.
  Future<void> _switchToLite() async {
    await _backend.preferTier(TilawaTier.lite);
    if (_phase == _Phase.listening) {
      await _engine?.stop();
    }
    final installed = await _backend.isInstalled(TilawaTier.lite);
    if (!mounted) {
      return;
    }
    if (!installed) {
      _startDownload(TilawaTier.lite);
      return;
    }
    // A fresh listener: simplest way to be sure the heavy model is gone.
    await _sub?.cancel();
    await _engine?.dispose();
    if (!mounted) {
      return;
    }
    setState(() {
      _phase = _Phase.loading;
      _loadFraction = 0;
      _tier = TilawaTier.lite;
      _lag.reset();
      _lagHintDismissed = false;
    });
    final listener = _backend.createListener();
    _attach(listener);
    await listener.load(TilawaTier.lite);
  }

  void _openReader(int surah, int ayah) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => SurahReaderPage(surahNumber: surah, initialVerse: ayah),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surah = QuranLocalService.surahInfo(widget.surahNumber);
    final listening = _phase == _Phase.listening;
    final active = _phase == _Phase.ready || listening;

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.tr('recite_title'),
        style: AppTextStyles.display(context, fontSize: 18),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          active
              ? ValueListenableBuilder<_Live>(
                valueListenable: _live,
                builder:
                    (context, live, _) => TilawaMicButton(
                      listening: listening,
                      levelDb: live.db,
                      label:
                          listening
                              ? context.tr('recite_stop')
                              : context.tr('recite_start'),
                      onPressed: _toggle,
                    ),
              )
              : null,
      body: Stack(
        children: [
          // The engine's WebView has to be alive to listen; it draws nothing.
          if (_engine != null)
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: IgnorePointer(child: _engine!.view),
            ),
          Builder(
            builder: (context) {
              final padding = AppScaffold.scrollPaddingOf(
                context,
              ).copyWith(bottom: 250);
              return ListView(
                controller: _scroll,
                padding: padding,
                children: [
                  if (!widget.startInIdentifyMode) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            '${context.tr('surah_word')} ${surah.nameAr}',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.display(context, fontSize: 20),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.tokens.gold.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 3,
                            ),
                            child: Text(
                              localizeDigits(
                                context,
                                '${widget.fromAyah} – ${widget.toAyah}',
                              ),
                              style: AppTextStyles.display(
                                context,
                                fontSize: 13.5,
                                color: context.tokens.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    '${context.tr('recite_experimental')}\n'
                    '${context.tr('recite_privacy')}',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption(context, fontSize: 12),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (!widget.startInIdentifyMode)
                    Center(
                      child: PillSelector<bool>(
                        compact: true,
                        scrollable: false,
                        value: _identify,
                        onChanged:
                            (value) => setState(() {
                              if (_phase == _Phase.listening) {
                                return;
                              }
                              _identify = value;
                              _reset();
                            }),
                        options: [
                          PillOption(
                            value: false,
                            label: context.tr('recite_mode_check'),
                          ),
                          PillOption(
                            value: true,
                            label: context.tr('recite_mode_identify'),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  ..._body(context, listening),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, bool listening) {
    String size(TilawaTier tier) =>
        AudioDownloadService.formatBytes(_backend.totalBytesFor(tier));

    Widget gap(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TilawaEntrance(child: child),
    );

    return [
      if (_phase == _Phase.needsDownload || _phase == _Phase.downloading)
        gap(
          TilawaDownloadCard(
            downloading: _phase == _Phase.downloading,
            fraction: _downloadFraction,
            fullSize: size(TilawaTier.full),
            liteSize: size(TilawaTier.lite),
            onFull: () => _startDownload(TilawaTier.full),
            onLite: () => _startDownload(TilawaTier.lite),
            onCancel: _backend.cancelDownload,
          ),
        ),
      if (_phase == _Phase.loading)
        gap(TilawaLoadingCard(fraction: _loadFraction)),
      if (_errorKey != null)
        gap(
          TilawaErrorCard(
            messageKey: _errorKey!,
            detail: _errorDetail,
            onRetry:
                _phase == _Phase.failed && _engine != null ? _retryLoad : null,
          ),
        ),
      if (_phase == _Phase.ready || listening) ...[
        if (_identify) ...[
          if (listening) gap(_statusCard(listening, showProgress: false)),
          if (_showLiteHint) gap(_liteHint()),
          TilawaIdentifyView(
            trail: _trail,
            listening: listening,
            onOpen: _openReader,
          ),
        ] else ...[
          gap(
            AppSettingsSection(
              children: [
                AppListTile(
                  dense: true,
                  icon: Icons.visibility_off_rounded,
                  title: context.tr('recite_x_hidden_title'),
                  subtitle: context.tr('recite_x_hidden_sub'),
                  onTap: () => setState(() => _concealed = !_concealed),
                  trailing: AppSwitch(
                    value: _concealed,
                    semanticLabel: context.tr('recite_x_hidden_title'),
                    onChanged: (v) => setState(() => _concealed = v),
                  ),
                ),
                if (_concealed)
                  AppListTile(
                    dense: true,
                    icon: Icons.spellcheck_rounded,
                    title: context.tr('recite_x_letter_hint'),
                    onTap:
                        () => setState(
                          () => _firstLetterHint = !_firstLetterHint,
                        ),
                    trailing: AppSwitch(
                      value: _firstLetterHint,
                      semanticLabel: context.tr('recite_x_letter_hint'),
                      onChanged: (v) => setState(() => _firstLetterHint = v),
                    ),
                  ),
              ],
            ),
          ),
          if (listening || _progress.heardCount > 0 || _summary != null)
            gap(_statusCard(listening)),
          if (_showLiteHint) gap(_liteHint()),
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!listening && _summary == null && _progress.heardCount == 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      context.tr('recite_x_start_hint'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 12.5,
                        color: context.tokens.inkMuted,
                      ),
                    ),
                  ),
                TilawaPassageView(
                  progress: _progress,
                  concealed: _concealed,
                  hint: _firstLetterHint,
                  verseKeys: _verseKeys,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _legend(context),
          if (_summary != null && !listening)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: TilawaEntrance(
                child: TilawaSummaryCard(
                  summary: _summary!,
                  mistakes: _finalMistakes ?? const [],
                  concealed: _concealed,
                  onAgain: _toggle,
                  onToggleText: () => setState(() => _concealed = !_concealed),
                ),
              ),
            ),
        ],
      ],
    ];
  }

  bool get _showLiteHint =>
      _lag.raised && !_lagHintDismissed && _tier != TilawaTier.lite;

  Widget _liteHint() => TilawaLiteHint(
    onSwitch: () => unawaited(_switchToLite()),
    onDismiss: () => setState(() => _lagHintDismissed = true),
  );

  Widget _statusCard(bool listening, {bool showProgress = true}) {
    return ValueListenableBuilder<_Live>(
      valueListenable: _live,
      builder:
          (context, live, _) => TilawaStatusCard(
            listening: listening,
            reached: _progress.heardCount,
            total: _progress.length,
            lagMs: listening && _lag.hasReading ? live.lagMs : null,
            lagHigh: _lag.over,
            showProgress: showProgress && !_identify,
          ),
    );
  }

  Widget _legend(BuildContext context) {
    final tokens = context.tokens;
    Widget item(Color color, String labelKey, {bool dashed = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 10,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: color.withValues(alpha: dashed ? 0.95 : 0.6),
              width: dashed ? 1.4 : 0.8,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          context.tr(labelKey),
          style: AppTextStyles.caption(context, fontSize: 12),
        ),
      ],
    );

    return Wrap(
      spacing: 16,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        item(tokens.brand, 'recite_legend_ok'),
        item(tokens.gold, 'recite_legend_unverified', dashed: true),
        item(tokens.danger, 'recite_legend_wrong'),
      ],
    );
  }
}
