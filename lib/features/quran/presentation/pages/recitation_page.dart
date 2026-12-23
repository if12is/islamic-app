import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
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
import '../../domain/entities/passage_progress.dart';
import '../controllers/recitation_session.dart';
import '../widgets/tilawa_cards.dart';
import '../widgets/tilawa_identify_view.dart';
import '../widgets/tilawa_mic_button.dart';
import '../widgets/tilawa_passage_view.dart';
import '../widgets/tilawa_summary_card.dart';
import 'surah_reader_page.dart';

/// Recite out loud and watch the Mushaf follow you, word by word.
///
/// Listening is done by `TilawaEngine`: entirely on the phone, no audio leaves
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

class _RecitationPageState extends ConsumerState<RecitationPage> {
  late final RecitationSession _session = RecitationSession(
    widget.backend ?? ref.read(tilawaBackendProvider),
    passage: widget.startInIdentifyMode ? null : _passage,
    lagSustain: widget.lagSustain,
  )..addListener(_onSession);

  RecitationPassage get _passage =>
      RecitationPassage(widget.surahNumber, widget.fromAyah, widget.toAyah);

  bool get _identify => _session.passage == null;
  PassageProgress get _progress => _session.progress!;

  /// Tarteel-style: words stay hidden until they are recited.
  bool _concealed = true;
  bool _firstLetterHint = false;

  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _verseKeys = {};
  int _scrolledToAyah = -1;

  void _onSession() {
    if (!mounted) {
      return;
    }
    setState(() {});
    if (!_identify) {
      _followReciter();
    }
  }

  @override
  void dispose() {
    _session.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Keep the verse the reciter is at on screen.
  void _followReciter() {
    final furthest = _progress.furthestHeard;
    if (furthest < 0 || !_session.isListening) {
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

  Future<void> _toggle() async {
    if (_session.phase == RecitationPhase.ready) {
      _scrolledToAyah = -1;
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
    }
    await _session.toggle();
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
    final listening = _session.isListening;
    final active = _session.phase == RecitationPhase.ready || listening;

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.tr('recite_title'),
        style: AppTextStyles.display(context, fontSize: 18),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          active
              ? ValueListenableBuilder<RecitationLevel>(
                valueListenable: _session.level,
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
          if (_session.hasEngine)
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: IgnorePointer(child: _session.engineView),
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
                            (value) =>
                                _session.setPassage(value ? null : _passage),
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
    final phase = _session.phase;
    String size(TilawaTier tier) =>
        AudioDownloadService.formatBytes(_session.bytesFor(tier));

    Widget gap(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TilawaEntrance(child: child),
    );

    return [
      if (phase == RecitationPhase.needsDownload ||
          phase == RecitationPhase.downloading)
        gap(
          TilawaDownloadCard(
            downloading: phase == RecitationPhase.downloading,
            fraction: _session.downloadFraction,
            fullSize: size(TilawaTier.full),
            liteSize: size(TilawaTier.lite),
            onFull: () => _session.startDownload(TilawaTier.full),
            onLite: () => _session.startDownload(TilawaTier.lite),
            onCancel: _session.cancelDownload,
          ),
        ),
      if (phase == RecitationPhase.loading)
        gap(TilawaLoadingCard(fraction: _session.loadFraction)),
      if (_session.errorKey != null)
        gap(
          TilawaErrorCard(
            messageKey: _session.errorKey!,
            detail: _session.errorDetail,
            onRetry:
                phase == RecitationPhase.failed && _session.hasEngine
                    ? _session.retryLoad
                    : null,
          ),
        ),
      if (phase == RecitationPhase.ready || listening) ...[
        if (_identify) ...[
          if (listening) gap(_statusCard(listening, showProgress: false)),
          if (_session.suggestsLite) gap(_liteHint()),
          TilawaIdentifyView(
            trail: _session.trail,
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
          if (listening || _progress.heardCount > 0 || _session.summary != null)
            gap(_statusCard(listening)),
          if (_session.suggestsLite) gap(_liteHint()),
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!listening &&
                    _session.summary == null &&
                    _progress.heardCount == 0)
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
          if (_session.summary != null && !listening)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: TilawaEntrance(
                child: TilawaSummaryCard(
                  summary: _session.summary!,
                  mistakes: _session.mistakes ?? const [],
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

  Widget _liteHint() => TilawaLiteHint(
    onSwitch: () => unawaited(_session.switchToLite()),
    onDismiss: () => _session.dismissLiteHint(),
  );

  Widget _statusCard(bool listening, {bool showProgress = true}) {
    return ValueListenableBuilder<RecitationLevel>(
      valueListenable: _session.level,
      builder:
          (context, live, _) => TilawaStatusCard(
            listening: listening,
            reached: _session.progress?.heardCount ?? 0,
            total: _session.progress?.length ?? 0,
            lagMs: listening && _session.lag.hasReading ? live.lagMs : null,
            lagHigh: _session.lag.over,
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
