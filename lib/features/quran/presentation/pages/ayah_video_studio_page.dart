import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    as lg
    show GlassSurfaceStyle, InheritedGlassSurfaceStyle;
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../../core/share/share_background_sheet.dart';
import '../../../../core/share/share_capture.dart';
import '../../../../core/share/share_options_sheet.dart';
import '../../../../core/share/share_shell.dart';
import '../../../../core/share/share_style.dart';
import '../../../../shared/providers/share_style_provider.dart';
import '../../data/services/ayah_video_exporter.dart';
import '../../data/services/mushaf_reader.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/video_export_result.dart';
import '../../domain/entities/riwaya.dart';
import '../../domain/ayah_video_spec.dart';
import '../providers/reader_settings_provider.dart';
import '../../data/services/verse_reciters.dart';
import '../widgets/ayah_video_frame.dart';
import '../widgets/quran_section.dart';
import '../widgets/recitation_picker_sheet.dart';

/// Compose a passage into a video or a card, then share it.
///
/// Everything is one composition seen at two sizes: the preview is the export
/// frame scaled down, so nothing can look right here and wrong in the file.
class AyahVideoStudioPage extends ConsumerStatefulWidget {
  const AyahVideoStudioPage({
    super.key,
    required this.surahNumber,
    required this.fromVerse,
    this.toVerse,
  });

  final int surahNumber;
  final int fromVerse;
  final int? toVerse;

  static Future<void> open(
    BuildContext context, {
    required int surahNumber,
    required int fromVerse,
    int? toVerse,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => AyahVideoStudioPage(
              surahNumber: surahNumber,
              fromVerse: fromVerse,
              toVerse: toVerse,
            ),
      ),
    );
  }

  @override
  ConsumerState<AyahVideoStudioPage> createState() =>
      _AyahVideoStudioPageState();
}

class _AyahVideoStudioPageState extends ConsumerState<AyahVideoStudioPage> {
  late AyahVideoSpec _spec;
  final ScreenshotController _shot = ScreenshotController();

  /// Cycles the lit verse in the preview so the effect is visible standing
  /// still. It paces itself, unlike the export, which follows the recitation.
  Timer? _previewTimer;
  int _previewIndex = 0;
  bool _previewRunning = false;

  VideoExportProgress? _progress;
  bool _busy = false;

  @override
  void initState() {
    super.initState();

    final verseCount =
        QuranLocalService.surahInfo(widget.surahNumber).versesCount;
    final from = widget.fromVerse.clamp(1, verseCount);
    final to = (widget.toVerse ?? widget.fromVerse + 2).clamp(from, verseCount);

    final settings = ref.read(readerSettingsProvider);
    final notifier = ref.read(shareStyleProvider(ShareSurface.video).notifier);
    var style = ref.read(shareStyleProvider(ShareSurface.video));
    if (!notifier.hasSaved) {
      // First time: set the type in the face the reader is set to.
      style = style.copyWith(
        font: switch (settings.font) {
          ReaderFont.amiriQuran => ShareFont.amiri,
          ReaderFont.scheherazade => ShareFont.scheherazade,
          ReaderFont.cairo => ShareFont.readex,
        },
      );
    }
    final voice = _defaultVoiceFor(settings);
    _spec = AyahVideoSpec(
      surahNumber: widget.surahNumber,
      fromVerse: from,
      // Never open on a passage the studio would immediately refuse.
      toVerse: to.clamp(from, from + AyahVideoSpec.maxVerses - 1),
      // A per-ayah recording of the reading in force, or none.
      //
      // The export downloads one file per ayah, so a whole-surah recording
      // cut at the marks is no use to it. The old line collapsed anything
      // else to al-Afasy, which for a reader of Qalun — who has no per-ayah
      // corpus at all — meant a Qalun page exported with a Hafs recitation,
      // in the one artefact here that leaves the phone.
      reciterCode: voice,
      reciterName: VerseReciters.find(voice)?.nameAr ?? '',
      style: style,
    );
    _spec = _spec.copyWith(
      fontSize: AyahVideoSpec.suggestedFontSize(
        _verses.map((verse) => verse.text),
        aspect: _spec.aspect,
      ),
    );
    _warm();
  }

  /// Fetch the passage in the chosen reading, then redraw and re-fit the type.
  ///
  /// The size is measured from the text, and the readings do not write the
  /// same number of letters, so it has to be measured again once the right
  /// text is in.
  Future<void> _warm() async {
    await MushafReader.warm(widget.surahNumber);
    if (!mounted) {
      return;
    }
    setState(() {
      _spec = _spec.copyWith(
        fontSize: AyahVideoSpec.suggestedFontSize(
          _verses.map((verse) => verse.text),
          aspect: _spec.aspect,
        ),
      );
    });
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }

  /// The passage in the reading the app is set to.
  ///
  /// A video is the one thing here that leaves the phone. Exporting a Warsh
  /// reader's ayah in Hafs script puts a text they did not choose under their
  /// own name, in something they are about to send to someone else.
  ///
  /// Through [MushafReader.rangeOf] rather than a verse at a time, so a verse
  /// this reading merges is not rendered as two identical frames and one it
  /// splits does not lose half its words.
  List<QuranVerse> get _verses =>
      MushafReader.rangeOf(_spec.surahNumber, _spec.fromVerse, _spec.toVerse);

  /// The voice to open on: the saved one when it fits this reading, else the
  /// first that does, else none at all.
  static String _defaultVoiceFor(ReaderSettings settings) {
    final saved = VerseReciters.find(settings.reciterCode);
    if (saved != null && settings.edition.accepts(saved.riwayaId)) {
      return saved.id;
    }
    final voices = VerseReciters.forEdition(settings.edition);
    return voices.isEmpty ? '' : voices.first.id;
  }

  /// Where each rendered verse's recitation lives, keyed as the frames are.
  ///
  /// Two conversions meet here and neither is optional. The verses on screen
  /// are numbered in the reading the app is set to; the recording is numbered
  /// however it happens to be filed, which for two of the three Warsh
  /// per-ayah voices is Hafs. Asking the wrong way round does not fail — it
  /// downloads the neighbouring ayah and lays it under the right words.
  Map<int, String> _audioUrls(List<QuranVerse> verses) {
    final voice = VerseReciters.find(_spec.reciterCode);
    if (voice == null) {
      return const {};
    }
    return {
      for (final verse in verses)
        verse.numberInSurah: voice.urlFor(
          _spec.surahNumber,
          voice.counting == VerseCounting.hafs
              ? verse.hafsVerseNumber
              : verse.numberInSurah,
        ),
    };
  }

  int get _surahVerseCount =>
      QuranLocalService.surahInfo(_spec.surahNumber).versesCount;

  void _update(AyahVideoSpec next) {
    final styleChanged = next.style != _spec.style;
    setState(() {
      _spec = next;
      _previewIndex = 0;
    });
    if (styleChanged) {
      ref.read(shareStyleProvider(ShareSurface.video).notifier).set(next.style);
    }
  }

  void _updateStyle(ShareStyle style) => _update(_spec.copyWith(style: style));

  // ---------------------------------------------------------------- preview

  void _togglePreview() {
    if (_previewRunning) {
      _previewTimer?.cancel();
      setState(() {
        _previewRunning = false;
        _previewIndex = 0;
      });
      return;
    }

    setState(() => _previewRunning = true);
    _previewTimer = Timer.periodic(const Duration(milliseconds: 2600), (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        // Over the frames that will actually be rendered, not over the Hafs
        // range: a reading that merges two of those verses draws one frame
        // fewer, and the preview would sit on a frame that does not exist.
        final frames = _verses.length;
        _previewIndex = frames == 0 ? 0 : (_previewIndex + 1) % frames;
      });
    });
  }

  // ----------------------------------------------------------------- export

  Future<Uint8List> _capture(Widget frame) {
    return _shot.captureFromWidget(
      frame,
      targetSize: Size(
        _spec.aspect.width.toDouble(),
        _spec.aspect.height.toDouble(),
      ),
      pixelRatio: 1,
      delay: const Duration(milliseconds: 120),
    );
  }

  /// A still of the video, or the whole card for the "as image" button.
  Future<Uint8List> _renderFrame(VideoFrameRequest? request) {
    final layered = _spec.kenBurns && request != null;
    return _capture(
      AyahVideoFrame(
        spec: _spec,
        verses: _verses,
        activeVerse: request?.verseNumber,
        playhead:
            request == null
                ? null
                : VideoPlayhead(elapsed: request.elapsed, total: request.total),
        layer: layered ? ShareLayer.content : ShareLayer.all,
      ),
    );
  }

  /// The ground alone, for FFmpeg to push in on.
  Future<Uint8List> _renderBackground() => _capture(
    AyahVideoFrame(
      spec: _spec,
      verses: _verses,
      layer: ShareLayer.background,
    ),
  );

  /// Decode the photograph now, so the first still is not drawn without it.
  Future<void> _warmPhoto() async {
    final photo = _spec.style.background.photo;
    if (photo != null && mounted) {
      await ShareCapture.precachePhoto(context, photo.image);
    }
  }

  Future<void> _exportVideo() async {
    if (_busy) {
      return;
    }
    if (!AyahVideoExporter.isSupported) {
      _toast(context.tr('video_export_unsupported'));
      return;
    }

    setState(() {
      _busy = true;
      _progress = const VideoExportProgress(VideoExportStage.preparing);
    });
    _previewTimer?.cancel();

    final stem = _spec.fileStem(
      _slug(QuranLocalService.surahInfo(_spec.surahNumber).nameEn),
    );

    await _warmPhoto();
    final verses = _verses;
    final result = await AyahVideoExporter.export(
      spec: _spec,
      verseNumbers: [for (final verse in verses) verse.numberInSurah],
      audioUrls: _audioUrls(verses),
      verseTexts: {for (final verse in verses) verse.numberInSurah: verse.text},
      renderFrame: _renderFrame,
      renderBackground: _spec.kenBurns ? _renderBackground : null,
      fileStem: stem,
      onProgress: (progress) {
        if (mounted) {
          setState(() => _progress = progress);
        }
      },
    );

    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _progress = null;
      _previewRunning = false;
    });

    if (!result.ok) {
      _showFailure(result);
      return;
    }

    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(result.filePath!, mimeType: 'video/mp4')]),
      );
    } catch (e, stack) {
      AppLogger.error('Sharing the video failed', e, stack);
      if (mounted) {
        _toast(context.tr('share_failed'));
      }
    }
  }

  Future<void> _exportImage() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await _warmPhoto();
      final bytes = await _renderFrame(null);
      final name =
          '${_spec.fileStem(_slug(QuranLocalService.surahInfo(_spec.surahNumber).nameEn))}.png';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png', name: name)],
          fileNameOverrides: [name],
        ),
      );
    } catch (e, stack) {
      AppLogger.error('Sharing the card failed', e, stack);
      if (mounted) {
        _toast(context.tr('share_failed'));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showFailure(VideoExportResult result) {
    final message = context.tr(result.failureKey ?? 'video_export_failed');
    AppToast.show(
      context,
      message,
      type: AppToastType.error,
      duration: const Duration(seconds: 6),
      actionLabel: result.detail == null ? null : context.tr('details'),
      onAction:
          result.detail == null
              ? null
              : () => _showDetail(message, result.detail!),
    );
  }

  void _showDetail(String title, String detail) {
    AppDialog.show<void>(
      context: context,
      title: title,
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.4,
        ),
        child: SingleChildScrollView(
          child: SelectableText(
            detail,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: context.tokens.inkMuted,
            ),
          ),
        ),
      ),
      actions: [
        AppDialogAction<void>(label: context.tr('close'), isPrimary: true),
      ],
    );
  }

  void _toast(String message) {
    AppToast.show(context, message);
  }

  static String _slug(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9]+"), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  // -------------------------------------------------------------------- ui

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final verses = _verses;
    final active =
        _previewRunning && verses.isNotEmpty
            ? verses[_previewIndex.clamp(0, verses.length - 1)].numberInSurah
            : null;

    return AppScaffold(
      title: 'video_studio',
      showBack: true,
      actions: [
        AppIconButton(
          tooltip: context.tr('video_aspect'),
          onPressed: _busy ? null : _pickAspect,
          icon: _aspectIcon(_spec.aspect),
        ),
      ],
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.page,
                vertical: AppSpacing.sm,
              ),
              child: Center(
                child: _Preview(
                  frame: AyahVideoFrame(
                    spec: _spec,
                    verses: verses,
                    activeVerse: active,
                    // A sample position: the real bar moves with the audio.
                    playhead: VideoPlayhead(
                      total: Duration(seconds: 6 * math.max(1, verses.length)),
                      elapsed: Duration(
                        milliseconds:
                            (6000 * (_previewIndex + 0.4)).round(),
                      ),
                    ),
                  ),
                  aspect: _spec.aspect,
                  style: _spec.style,
                  onStyle: _updateStyle,
                ),
              ),
            ),
          ),
          _previewNote(tokens),
          _controlBar(tokens),
        ],
      ),
    );
  }

  Widget _previewNote(AppTokens tokens) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIconButton(
            flat: true,
            tooltip: context.tr(_previewRunning ? 'pause' : 'video_preview'),
            onPressed: _busy ? null : _togglePreview,
            icon:
                _previewRunning
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
            color: tokens.brand,
          ),
          Flexible(
            child: Text(
              context.tr('video_preview_note'),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
        ],
      ),
    );
  }

  /// The composition controls: one floating glass panel at the foot of the
  /// page. Everything inside it is flat — glass in glass would double-refract —
  /// so the panel is declared solid for its children.
  Widget _controlBar(AppTokens tokens) {
    final progress = _progress;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        MediaQuery.paddingOf(context).bottom + AppSpacing.md,
      ),
      child: GlassContainer(
        borderRadius: AppRadii.xl,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: lg.InheritedGlassSurfaceStyle(
          surfaceStyle: lg.GlassSurfaceStyle.solid,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _chip(
                      tokens,
                      icon: Icons.wallpaper_rounded,
                      label: context.tr('share_background'),
                      onTap: _pickBackground,
                    ),
                    _chip(
                      tokens,
                      icon: Icons.format_list_numbered_rounded,
                      label: _rangeLabel(),
                      onTap: _pickRange,
                    ),
                    _chip(
                      tokens,
                      icon: Icons.format_size_rounded,
                      label: _spec.fontSize.round().toString(),
                      onTap: _pickTypography,
                    ),
                    _chip(
                      tokens,
                      icon: Icons.record_voice_over_outlined,
                      // The saved choice's own name, or the prompt to make one.
                      // `byId` answers an unknown id with al-Afasy, so the chip
                      // used to name a sheikh the export would not have used.
                      label:
                          VerseReciters.find(_spec.reciterCode)?.nameAr ??
                          context.tr('reciter'),
                      onTap: _pickReciter,
                    ),
                    _chip(
                      tokens,
                      icon: Icons.tune_rounded,
                      label: context.tr('share_options'),
                      onTap: _openOptions,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (progress != null) ...[
                _progressRow(tokens, progress),
                const SizedBox(height: AppSpacing.md),
              ],
              // A video is its recitation; without one there is nothing to cut
              // to. Saying so beats a disabled button with no reason, and beats
              // an export in a reading the reader did not choose.
              if (_spec.reciterCode.isEmpty) ...[
                Text(
                  context.tr('no_reciters_for_surah'),
                  style: AppTextStyles.caption(context, color: tokens.inkMuted),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: AppGlassButton(
                      expand: true,
                      style: AppButtonStyle.primary,
                      onPressed:
                          _busy || _spec.reciterCode.isEmpty
                              ? null
                              : _exportVideo,
                      icon: Icons.videocam_rounded,
                      label: context.tr('video_create'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: AppGlassButton(
                      expand: true,
                      onPressed: _busy ? null : _exportImage,
                      icon: Icons.image_outlined,
                      label: context.tr('video_as_image'),
                    ),
                  ),
                  if (_busy) ...[
                    const SizedBox(width: AppSpacing.xs),
                    AppIconButton(
                      flat: true,
                      tooltip: context.tr('cancel'),
                      onPressed: AyahVideoExporter.cancel,
                      icon: Icons.stop_circle_outlined,
                      color: tokens.danger,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _progressRow(AppTokens tokens, VideoExportProgress progress) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr(progress.labelKey),
          textAlign: TextAlign.center,
          style: AppTextStyles.caption(context, color: tokens.inkMuted),
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: AppRadii.pillAll,
          child: LinearProgressIndicator(
            value: progress.isIndeterminate ? null : progress.fraction,
            minHeight: 5,
            backgroundColor: tokens.groundAlt,
            valueColor: AlwaysStoppedAnimation(tokens.gold),
          ),
        ),
      ],
    );
  }

  Widget _chip(
    AppTokens tokens, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? swatch,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: Material(
        color: tokens.groundAlt.withValues(alpha: 0.9),
        borderRadius: AppRadii.pillAll,
        child: InkWell(
          onTap: _busy ? null : onTap,
          borderRadius: AppRadii.pillAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (swatch != null)
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: swatch,
                      ),
                    )
                  else
                    Icon(icon, size: 17, color: tokens.inkMuted),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.ink,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _rangeLabel() =>
      _spec.fromVerse == _spec.toVerse
          ? '${_spec.fromVerse}'
          : '${_spec.fromVerse}–${_spec.toVerse}';

  static IconData _aspectIcon(VideoAspect aspect) => switch (aspect) {
    VideoAspect.square => Icons.crop_square_rounded,
    VideoAspect.portrait => Icons.crop_portrait_rounded,
    VideoAspect.landscape => Icons.crop_landscape_rounded,
  };

  // ------------------------------------------------------------- the sheets

  Future<void> _pickBackground() async {
    final chosen = await ShareBackgroundSheet.show(
      context,
      current: _spec.style.background,
    );
    if (chosen != null) {
      _updateStyle(_spec.style.withBackground(chosen));
    }
  }

  Future<void> _openOptions() {
    return ShareOptionsSheet.show(
      context,
      read: () => _spec.style,
      onChanged: _updateStyle,
      options: ShareOptions(
        ratios: const [ShareRatio.story, ShareRatio.square, ShareRatio.wide],
        // The size has its own sheet: it is a number the passage decides.
        fontSize: false,
        westernDigits: true,
        extra: [
          (context, style, change) => _VideoSwitches(style: style, onChanged: change),
        ],
      ),
    );
  }

  Future<void> _pickAspect() async {
    final chosen = await _choose<VideoAspect>(
      titleKey: 'video_aspect',
      options: [
        for (final aspect in VideoAspect.values)
          (
            aspect,
            '${context.tr('video_aspect_${aspect.name}')} · '
                '${aspect.width}×${aspect.height}',
          ),
      ],
      selected: _spec.aspect,
    );
    if (chosen != null) {
      _update(
        _spec.copyWith(
          aspect: chosen,
          fontSize: AyahVideoSpec.suggestedFontSize(
            _verses.map((verse) => verse.text),
            aspect: chosen,
          ),
        ),
      );
    }
  }

  Future<void> _pickReciter() async {
    // Files only. The exporter downloads one recording per ayah and stitches
    // them; a verse clipped out of a longer file has no URL of its own to
    // fetch, so offering one here would list a voice the export cannot use.
    final chosen = await RecitationPickerSheet.showVerse(
      context,
      selectedId: _spec.reciterCode,
      edition: ref.read(readerSettingsProvider).edition,
      filesOnly: true,
    );
    if (chosen != null) {
      _update(
        _spec.copyWith(reciterCode: chosen.id, reciterName: chosen.nameAr),
      );
      ref.read(readerSettingsProvider.notifier).setReciter(chosen.id);
    }
  }

  Future<void> _pickTypography() async {
    await AppSheet.show<void>(
      context: context,
      title: context.tr('video_typography'),
      builder:
          (sheetContext) => StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PillSelector<ShareFont>(
                    value: _spec.style.font,
                    onChanged: (font) {
                      _updateStyle(_spec.style.copyWith(font: font));
                      setSheetState(() {});
                    },
                    options: [
                      for (final font in ShareFont.values)
                        PillOption(
                          value: font,
                          label: sheetContext.tr(font.labelKey),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  QuranSliderCard(
                    children: [
                      QuranSliderRow(
                        label: sheetContext.tr('font_size'),
                        display: '${_spec.fontSize.round()}',
                        value: _spec.fontSize,
                        min: AyahVideoSpec.minFontSize,
                        max: AyahVideoSpec.maxFontSize,
                        onChanged: (value) {
                          _update(_spec.copyWith(fontSize: value));
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppGlassButton(
                      style: AppButtonStyle.quiet,
                      onPressed: () {
                        _update(
                          _spec.copyWith(
                            fontSize: AyahVideoSpec.suggestedFontSize(
                              _verses.map((verse) => verse.text),
                              aspect: _spec.aspect,
                            ),
                          ),
                        );
                        setSheetState(() {});
                      },
                      icon: Icons.auto_fix_high_rounded,
                      label: sheetContext.tr('video_font_auto'),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }

  Future<void> _pickRange() async {
    await AppSheet.show<void>(
      context: context,
      title: context.tr('video_range'),
      builder:
          (sheetContext) => StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              final last = _surahVerseCount.toDouble();
              final tokens = sheetContext.tokens;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppLocalizations.translate(
                      Localizations.localeOf(sheetContext).languageCode,
                      'video_range_limit',
                      replacements: {'max': '${AyahVideoSpec.maxVerses}'},
                    ),
                    style: AppTextStyles.caption(
                      sheetContext,
                      color: tokens.inkMuted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RangeSlider(
                    activeColor: tokens.brand,
                    inactiveColor: tokens.groundAlt,
                    values: RangeValues(
                      _spec.fromVerse.toDouble(),
                      _spec.toVerse.toDouble().clamp(
                        _spec.fromVerse.toDouble(),
                        last,
                      ),
                    ),
                    min: 1,
                    max: last,
                    divisions: _surahVerseCount > 1 ? _surahVerseCount - 1 : 1,
                    labels: RangeLabels(
                      '${_spec.fromVerse}',
                      '${_spec.toVerse}',
                    ),
                    onChanged: (values) {
                      final from = values.start.round();
                      // Clamping here rather than refusing later means the
                      // slider simply will not go past the limit.
                      final to = values.end.round().clamp(
                        from,
                        from + AyahVideoSpec.maxVerses - 1,
                      );
                      _update(_spec.copyWith(fromVerse: from, toVerse: to));
                      setSheetState(() {});
                    },
                  ),
                  Center(
                    child: Text(
                      '${sheetContext.tr('ayah_word')} '
                      '${_spec.fromVerse} – ${_spec.toVerse}',
                      style: AppTextStyles.display(
                        sheetContext,
                        fontSize: 17,
                        color: tokens.ink,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }

  /// One list sheet for every "pick one of these" control on this screen.
  Future<T?> _choose<T>({
    required String titleKey,
    required List<(T, String)> options,
    required T selected,
    Color Function(T value)? swatch,
  }) {
    return AppSheet.show<T>(
      context: context,
      title: context.tr(titleKey),
      builder:
          (sheetContext) => AppSettingsSection(
            children: [
              for (final (value, label) in options)
                AppListTile(
                  leading:
                      swatch == null
                          ? null
                          : Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: swatch(value),
                            ),
                          ),
                  title: label,
                  trailing:
                      value == selected
                          ? Icon(
                            Icons.check_rounded,
                            color: sheetContext.tokens.brand,
                          )
                          : null,
                  onTap: () => Navigator.of(sheetContext).pop(value),
                ),
            ],
          ),
    );
  }
}

/// The export frame, shrunk to whatever room the screen has. Drag and pinch
/// move and zoom the photograph, as on the other cards.
class _Preview extends StatefulWidget {
  const _Preview({
    required this.frame,
    required this.aspect,
    required this.style,
    required this.onStyle,
  });

  final Widget frame;
  final VideoAspect aspect;
  final ShareStyle style;
  final ValueChanged<ShareStyle> onStyle;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  double _baseZoom = 1;

  @override
  Widget build(BuildContext context) {
    final aspect = widget.aspect;
    final style = widget.style;
    return AspectRatio(
      aspectRatio: aspect.ratio,
      child: LayoutBuilder(
        builder:
            (context, constraints) => GestureDetector(
              onScaleStart: (_) => _baseZoom = style.photoZoom,
              onScaleUpdate:
                  style.background.isPhoto
                      ? (d) => widget.onStyle(
                        style.copyWith(
                          photoX: (style.photoX -
                                  d.focalPointDelta.dx /
                                      math.max(1.0, constraints.maxWidth) *
                                      2)
                              .clamp(-1.0, 1.0),
                          photoY: (style.photoY -
                                  d.focalPointDelta.dy /
                                      math.max(1.0, constraints.maxHeight) *
                                      2)
                              .clamp(-1.0, 1.0),
                          photoZoom: (_baseZoom * d.scale).clamp(
                            1.0,
                            ShareStyle.maxZoom,
                          ),
                        ),
                      )
                      : null,
              child: ClipRRect(
                borderRadius: AppRadii.mdAll,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: aspect.width.toDouble(),
                    height: aspect.height.toDouble(),
                    child: widget.frame,
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

/// The switches only a video has: what is printed on it, and whether the
/// photograph drifts.
class _VideoSwitches extends StatelessWidget {
  const _VideoSwitches({required this.style, required this.onChanged});

  final ShareStyle style;
  final ValueChanged<ShareStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tile(String titleKey, String extraKey) => AppSwitchTile(
      title: context.tr(titleKey),
      value: style.extra(extraKey, 'on') == 'on',
      onChanged: (v) => onChanged(style.withExtra(extraKey, v ? 'on' : 'off')),
    );

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: AppSettingsSection(
        header: context.tr('video_on_the_video'),
        children: [
          tile('video_show_surah', 'surah'),
          tile('video_show_reciter', 'reciter'),
          tile('video_show_progress', 'progress'),
          if (style.background.isPhoto) tile('video_slow_zoom', 'zoom'),
        ],
      ),
    );
  }
}
