import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/data_saver.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../data/services/audio_download_service.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/reciter_catalogue.dart';
import '../../data/services/mushaf_service.dart';
import '../../domain/entities/riwaya.dart';
import '../widgets/quran_states.dart';
import '../widgets/recitation_picker_sheet.dart';
import '../providers/downloads_provider.dart';
import '../providers/reader_settings_provider.dart';

/// The reciter library: pick a reciter, download surahs, listen offline.
class DownloadsPage extends ConsumerStatefulWidget {
  const DownloadsPage({super.key});

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage> {
  late String _reciterCode = ref.read(readerSettingsProvider).reciterCode;
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  /// Filled once the catalogue is known, so the field can show a name rather
  /// than the identifier it is stored under.
  String? _reciterLabel;

  @override
  void initState() {
    super.initState();
    _resolveReciterName();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _resolveReciterName() async {
    final voices = await ReciterCatalogue.load();
    final voice = ReciterCatalogue.byId(_reciterCode, voices);
    if (mounted && voice != null) {
      setState(() => _reciterLabel = voice.label);
    }
  }

  String get _reciterName =>
      _reciterLabel ?? ReciterCatalogue.displayName(_reciterCode);

  Future<void> _pickReciter() async {
    final voice = await RecitationPickerSheet.showSurah(
      context,
      selectedId: _reciterCode,
      edition: ref.read(readerSettingsProvider).edition,
    );
    if (voice == null || !mounted) {
      return;
    }
    setState(() {
      _reciterCode = voice.id;
      _reciterLabel = voice.label;
    });
    await ref.read(readerSettingsProvider.notifier).setReciter(voice.id);
  }

  @override
  Widget build(BuildContext context) {
    final downloads = ref.watch(downloadsProvider);

    return AppScaffold(
      showBack: true,
      title: 'reciter_library',
      body: Builder(
        builder: (context) {
          final padding = AppScaffold.scrollPaddingOf(context);
          final state = downloads.value;
          final surahs = QuranLocalService.searchSurahs(_query);

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: padding.copyWith(bottom: 0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Say it once, at the top, rather than letting every row
                    // offer a download button that cannot work.
                    if (!AudioDownloadService.isSupported)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: HintPill(
                          icon: Icons.info_outline_rounded,
                          text: context.tr('downloads_web_unsupported'),
                        ),
                      ),
                    for (final edition in MushafService.fetchable)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: _MushafTextSection(edition: edition),
                      ),
                    // A dropdown cannot hold two hundred and forty voices. The
                    // picker is a searchable sheet instead.
                    AppSettingsSection(
                      children: [
                        AppListTile(
                          icon: Icons.record_voice_over_outlined,
                          title: context.tr('reciter'),
                          subtitle: _reciterName,
                          chevron: true,
                          onTap: _pickReciter,
                        ),
                      ],
                    ),
                    GlassSearchField(
                      controller: _searchController,
                      hintText: context.tr('search_surah_or_number_hint'),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (state != null) ...[
                      _storageRow(context, state),
                      _bulkRow(context, state, surahs),
                    ],
                  ]),
                ),
              ),
              if (state == null && downloads.isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: QuranLoading(),
                )
              else if (state == null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: QuranErrorState(message: downloads.error.toString()),
                )
              else if (surahs.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: QuranEmptyState(
                    icon: Icons.search_off_rounded,
                    message: context.tr('no_surah_match'),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    padding.left,
                    0,
                    padding.right,
                    padding.bottom,
                  ),
                  sliver: SliverList.builder(
                    itemCount: surahs.length,
                    itemBuilder:
                        (context, index) =>
                            _surahTile(context, state, surahs[index]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Queue a batch, asking first when the data saver says it is a lot.
  ///
  /// The size is an estimate from a typical surah, not a measurement: these
  /// servers answer chunked, so nothing states a length until the bytes are
  /// already arriving. An estimate is enough to warn on; it is not enough to
  /// report as a total, so it is never shown as one.
  Future<void> _downloadAll(List<int> pending) async {
    if (DataSaver.shouldConfirmBatch(pending.length)) {
      final language = Localizations.localeOf(context).languageCode;
      final approved = await AppDialog.confirm(
        context: context,
        title: context.tr('data_saver'),
        message: AppLocalizations.translate(
          language,
          'download_batch_warning',
          replacements: {
            'count': '${pending.length}',
            'size': AudioDownloadService.formatBytes(
              DataSaver.estimateBatchBytes(pending.length),
            ),
          },
        ),
        confirmLabel: context.tr('download'),
      );
      if (!approved) {
        return;
      }
    }

    await ref
        .read(downloadsProvider.notifier)
        .downloadAll(_reciterCode, pending);
  }

  /// Queue everything the current search shows, in one tap.
  ///
  /// Tapping ninety download buttons one at a time is the same work for the
  /// phone and a great deal more for the person holding it.
  Widget _bulkRow(
    BuildContext context,
    DownloadsState state,
    List<QuranSurahInfo> surahs,
  ) {
    final pending = [
      for (final surah in surahs)
        if (!state.has(_reciterCode, surah.id) &&
            !state.isBusy(_reciterCode, surah.id))
          surah.id,
    ];
    final busy = state.progress.isNotEmpty || state.queue.isNotEmpty;

    if (!AudioDownloadService.isSupported || (pending.isEmpty && !busy)) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          if (pending.isNotEmpty)
            AppGlassButton(
              style: AppButtonStyle.primary,
              onPressed: () => _downloadAll(pending),
              icon: Icons.download_for_offline_outlined,
              label:
                  '${context.tr('download_all_visible')} (${pending.length})',
            ),
          if (busy)
            AppGlassButton(
              onPressed: ref.read(downloadsProvider.notifier).cancelAll,
              icon: Icons.stop_circle_outlined,
              label:
                  '${context.tr('cancel')} '
                  '(${state.progress.length + state.queue.length})',
            ),
        ],
      ),
    );
  }

  Widget _storageRow(BuildContext context, DownloadsState state) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.sd_storage_outlined, size: 18, color: tokens.inkFaint),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '${context.tr('downloads_size')}: '
              // Isolated, so "0 B" keeps its own left-to-right order inside an
              // Arabic line instead of being shuffled around the separator.
              '\u2066${AudioDownloadService.formatBytes(state.totalBytes)}\u2069'
              ' · ${localizeDigits(context, '${state.downloads.length}')}',
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
          if (state.downloads.isNotEmpty)
            AppGlassButton(
              style: AppButtonStyle.quiet,
              onPressed: () => ref.read(downloadsProvider.notifier).deleteAll(),
              label: context.tr('downloads_clear'),
            ),
        ],
      ),
    );
  }

  Widget _surahTile(
    BuildContext context,
    DownloadsState state,
    QuranSurahInfo surah,
  ) {
    final tokens = context.tokens;
    final isDownloaded = state.has(_reciterCode, surah.id);
    final progress = state.progressOf(_reciterCode, surah.id);
    final queued = state.isQueued(_reciterCode, surah.id);
    final notifier = ref.read(downloadsProvider.notifier);

    final Widget action =
        progress != null || queued
            ? AppIconButton(
              flat: true,
              tooltip: context.tr('cancel'),
              icon: Icons.close_rounded,
              onPressed: () => notifier.cancel(_reciterCode, surah.id),
            )
            : AppIconButton(
              flat: true,
              tooltip:
                  isDownloaded
                      ? context.tr('downloads_delete')
                      : context.tr('download'),
              icon:
                  isDownloaded
                      ? Icons.delete_outline_rounded
                      : Icons.download_rounded,
              color: isDownloaded ? tokens.danger : tokens.brand,
              onPressed:
                  () =>
                      isDownloaded
                          ? notifier.delete(_reciterCode, surah.id)
                          : notifier.download(_reciterCode, surah.id),
            );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md + 2,
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            // The surah number was printed into the title as "18. الكهف" while
            // the main surah list gives it a badge. Same list, two shapes.
            AppIconTile(
              isDownloaded
                  ? Icons.offline_pin_outlined
                  : Icons.menu_book_rounded,
              role: AppIconRole.row,
              tone: isDownloaded ? AppIconTone.brand : AppIconTone.neutral,
              selected: isDownloaded,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.isAppRtl ? surah.nameAr : surah.nameEn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.display(
                      context,
                      fontSize: 15.5,
                      color: tokens.ink,
                    ),
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: AppRadii.pillAll,
                      // Null means the server never stated a size, so the bar
                      // sweeps instead of standing still at zero.
                      child: LinearProgressIndicator(
                        value: progress.ratio,
                        minHeight: 5,
                        color: tokens.brand,
                        backgroundColor: tokens.groundAlt,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      progress.totalLabel != null
                          ? '${progress.receivedLabel} / ${progress.totalLabel}'
                          : progress.receivedLabel,
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 11,
                        color: tokens.inkFaint,
                      ),
                    ),
                  ] else
                    Text(
                      queued
                          ? context.tr('download_queued')
                          : isDownloaded
                          ? context.tr('downloaded_offline')
                          : '${surah.versesCount} ${context.tr('ayah_word')}',
                      style: AppTextStyles.caption(
                        context,
                        color: isDownloaded ? tokens.brand : tokens.inkFaint,
                      ),
                    ),
                ],
              ),
            ),
            action,
          ],
        ),
      ),
    );
  }
}

/// How many of a fetched mushaf's 114 surahs are already on this device.
String _mushafOnDeviceLine(BuildContext context, int done) {
  return AppLocalizations.translate(
    Localizations.localeOf(context).languageCode,
    'mushaf_on_device',
    replacements: {
      'done': localizeDigits(context, '$done'),
      'total': localizeDigits(context, '114'),
    },
  );
}

/// Offline text of a fetched mushaf, next to the audio library.
///
/// One card per reading the app can fetch, rather than one card that says
/// Warsh: a reader of Qalun downloading "the mushaf" and getting someone
/// else's is the same substitution this whole feature is about.
class _MushafTextSection extends StatefulWidget {
  const _MushafTextSection({required this.edition});

  final MushafEdition edition;

  @override
  State<_MushafTextSection> createState() => _MushafTextSectionState();
}

class _MushafTextSectionState extends State<_MushafTextSection> {
  static const int _surahTotal = 114;

  int _cached = 0;
  int _progress = 0;
  bool _downloading = false;
  bool _failed = false;

  /// Bumped to drop an in-flight pass when the reader cancels or leaves.
  int _runId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshCount());
  }

  @override
  void dispose() {
    _runId++;
    super.dispose();
  }

  Future<void> _refreshCount() async {
    try {
      final count = await MushafService.cachedCount(widget.edition);
      if (mounted) {
        setState(() => _cached = count);
      }
    } catch (e) {
      AppLogger.warning('Could not count cached mushaf surahs: $e');
    }
  }

  Future<void> _downloadAll() async {
    final run = ++_runId;
    setState(() {
      _downloading = true;
      _progress = 0;
      _failed = false;
    });

    final failed = <int>[];
    for (var surah = 1; surah <= _surahTotal; surah++) {
      if (!mounted || run != _runId) {
        return;
      }

      final already = await MushafService.isCached(widget.edition, surah);
      if (!already) {
        final verses = await MushafService.surah(widget.edition, surah);
        if (verses.isEmpty) {
          failed.add(surah);
        }
        // Quranpedia allows 120 requests/minute. A short pause after each
        // fetch keeps a full 114-surah pass under that ceiling even if a
        // timed-out call is retried by the client.
        if (surah < _surahTotal) {
          await Future<void>.delayed(const Duration(milliseconds: 600));
        }
      }

      if (!mounted || run != _runId) {
        return;
      }
      setState(() => _progress = surah);
    }

    if (!mounted || run != _runId) {
      return;
    }

    try {
      final count = await MushafService.cachedCount(widget.edition);
      if (!mounted || run != _runId) {
        return;
      }
      setState(() {
        _downloading = false;
        _cached = count;
        _failed = failed.isNotEmpty;
      });
    } catch (e) {
      AppLogger.warning('Could not refresh mushaf count: $e');
      if (mounted && run == _runId) {
        setState(() {
          _downloading = false;
          _failed = true;
        });
      }
    }
  }

  void _cancel() {
    _runId++;
    setState(() => _downloading = false);
    _refreshCount();
  }

  Future<void> _delete() async {
    try {
      await MushafService.clear(widget.edition);
      if (mounted) {
        setState(() {
          _cached = 0;
          _progress = 0;
          _failed = false;
        });
      }
    } catch (e) {
      AppLogger.warning('Could not delete the cached mushaf: $e');
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.menu_book_rounded,
                role: AppIconRole.row,
                tone: AppIconTone.accent,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.edition.nameAr,
                      textDirection: TextDirection.rtl,
                      style: AppTextStyles.display(
                        context,
                        fontSize: 17,
                        color: tokens.ink,
                      ),
                    ),
                    Text(
                      _downloading
                          ? context.tr('mushaf_downloading')
                          : _mushafOnDeviceLine(context, _cached),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_downloading) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: AppRadii.pillAll,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: _progress / _surahTotal),
                duration: AppMotion.base,
                builder:
                    (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 6,
                      color: tokens.brand,
                      backgroundColor: tokens.brandSoft,
                    ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _mushafOnDeviceLine(context, _progress),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ],
          if (_failed) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              context.tr('mushaf_download_failed'),
              style: AppTextStyles.caption(context, color: tokens.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (_downloading)
            AppGlassButton(
              expand: true,
              onPressed: _cancel,
              icon: Icons.stop_circle_outlined,
              label: context.tr('cancel'),
            )
          else ...[
            if (_cached < _surahTotal)
              AppGlassButton(
                expand: true,
                style: AppButtonStyle.primary,
                onPressed: _downloadAll,
                icon: Icons.download_for_offline_outlined,
                label: context.tr('download_mushaf'),
              ),
            if (_cached > 0) ...[
              if (_cached < _surahTotal) const SizedBox(height: AppSpacing.sm),
              AppGlassButton(
                expand: true,
                onPressed: _delete,
                icon: Icons.delete_outline_rounded,
                label: context.tr('delete_mushaf'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
