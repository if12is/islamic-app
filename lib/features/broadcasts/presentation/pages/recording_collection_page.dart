import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../quran/presentation/providers/quran_audio_provider.dart';
import '../../data/recordings_catalogue.dart';
import '../../domain/recording.dart';
import '../providers/recordings_provider.dart';

/// The files of one curated collection, and the player for them.
class RecordingCollectionPage extends ConsumerStatefulWidget {
  const RecordingCollectionPage({super.key, required this.collection});

  final RecordingCollection collection;

  static Future<void> open(
    BuildContext context,
    RecordingCollection collection,
  ) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordingCollectionPage(collection: collection),
      ),
    );
  }

  @override
  ConsumerState<RecordingCollectionPage> createState() =>
      _RecordingCollectionPageState();
}

class _RecordingCollectionPageState
    extends ConsumerState<RecordingCollectionPage> {
  late final Future<String?> _lastTrackId = RecordingsController.lastTrackId(
    widget.collection.id,
  );

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final collection = widget.collection;
    final tracksAsync = ref.watch(recordingTracksProvider(collection.id));
    final playback = ref.watch(recordingsProvider);
    final isThisCollection = playback.collection?.id == collection.id;

    ref.listen<RecordingsState>(recordingsProvider, (previous, next) {
      final key = next.errorKey;
      // The page underneath may be listening too; only the one on screen
      // says it.
      if (key == null ||
          key == previous?.errorKey ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          return;
        }
        AppToast.show(context, context.tr(key), type: AppToastType.warning);
        ref.read(recordingsProvider.notifier).clearError();
      });
    });

    return AppScaffold(
      showBack: true,
      body: Column(
        children: [
          Expanded(
            child: tracksAsync.when(
              loading:
                  () => Column(
                    children: [
                      Padding(
                        padding: _topPad(context),
                        child: _Header(collection: collection),
                      ),
                      const Expanded(
                        child: Center(child: AppProgress.circular(size: 30)),
                      ),
                    ],
                  ),
              error: (_, _) => _failed(tokens, collection),
              data: (tracks) {
                if (tracks.isEmpty) {
                  return _failed(tokens, collection);
                }
                return _TrackList(
                  collection: collection,
                  tracks: tracks,
                  lastTrackId: _lastTrackId,
                  playback: playback,
                );
              },
            ),
          ),
          if (isThisCollection) _PlayerBar(state: playback),
        ],
      ),
    );
  }

  EdgeInsets _topPad(BuildContext context) {
    final pad = AppScaffold.scrollPaddingOf(context);
    return EdgeInsets.fromLTRB(pad.left, pad.top, pad.right, 0);
  }

  Widget _failed(AppTokens tokens, RecordingCollection collection) {
    return Column(
      children: [
        Padding(
          padding: _topPad(context),
          child: _Header(collection: collection),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('recording_list_failed'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(
                      context,
                      color: tokens.inkMuted,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppGlassButton(
                    label: context.tr('retry'),
                    icon: Icons.refresh_rounded,
                    style: AppButtonStyle.primary,
                    onPressed:
                        () => ref.invalidate(
                          recordingTracksProvider(collection.id),
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.collection, this.trackCount});

  final RecordingCollection collection;
  final int? trackCount;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;

    // An album sleeve: the artwork tile beside the reciter and the title.
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        corners: true,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppIconTile(
              Icons.album_rounded,
              role: AppIconRole.feature,
              tone: AppIconTone.accent,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizeDigits(context, collection.reciterAr),
                    style: AppTextStyles.display(
                      context,
                      fontSize: 21,
                      color: tokens.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    localizeDigits(context, collection.titleAr),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 15,
                      color: tokens.ink,
                    ),
                  ),
                  if (collection.subtitleAr.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      localizeDigits(context, collection.subtitleAr),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                  if (collection.noteAr.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      localizeDigits(context, collection.noteAr),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkFaint,
                      ),
                    ),
                  ],
                  if (trackCount != null && !collection.isSingle) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      AppLocalizations.translate(
                        language,
                        'recordings_count',
                        replacements: {
                          'count': localizeDigits(context, '$trackCount'),
                        },
                      ),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.brand,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackList extends ConsumerStatefulWidget {
  const _TrackList({
    required this.collection,
    required this.tracks,
    required this.lastTrackId,
    required this.playback,
  });

  final RecordingCollection collection;
  final List<RecordingTrack> tracks;
  final Future<String?> lastTrackId;
  final RecordingsState playback;

  @override
  ConsumerState<_TrackList> createState() => _TrackListState();
}

class _TrackListState extends ConsumerState<_TrackList> {
  final TextEditingController _search = TextEditingController();
  String? _group;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _showSearch => widget.tracks.length > 30;

  List<String> get _groups {
    final groups = <String>[];
    for (final track in widget.tracks) {
      final group = track.group;
      if (group == null || group.isEmpty || groups.contains(group)) {
        continue;
      }
      groups.add(group);
    }
    return groups;
  }

  bool get _showChips => _groups.length > 3;

  List<({int index, RecordingTrack track})> get _visible {
    final query = _foldForSearch(_search.text.trim());
    final group = _group;
    final matches = <({int index, RecordingTrack track})>[];
    for (var i = 0; i < widget.tracks.length; i++) {
      final track = widget.tracks[i];
      if (group != null && track.group != group) {
        continue;
      }
      if (query.isNotEmpty && !_trackMatches(track, query)) {
        continue;
      }
      matches.add((index: i, track: track));
    }
    return matches;
  }

  bool _trackMatches(RecordingTrack track, String query) {
    return _foldForSearch(track.titleAr).contains(query) ||
        _foldForSearch(track.subtitleAr).contains(query) ||
        _foldForSearch(track.group ?? '').contains(query);
  }

  Future<void> _refresh() async {
    if (widget.collection.isSingle) {
      return;
    }
    await RecordingsCatalogue.tracks(widget.collection, refresh: true);
    ref.invalidate(recordingTracksProvider(widget.collection.id));
  }

  @override
  Widget build(BuildContext context) {
    final collection = widget.collection;
    final tracks = widget.tracks;
    final playback = widget.playback;
    final groups = _groups;
    final visible = _visible;

    return FutureBuilder<String?>(
      future: widget.lastTrackId,
      builder: (context, snapshot) {
        // Not while this collection is already the one playing: the button
        // would name a place the player has moved on from, and pressing it
        // would jump back there.
        final loaded = playback.collection?.id == collection.id;
        final resumeId = loaded ? null : snapshot.data;
        final resumeIndex =
            resumeId == null
                ? -1
                : tracks.indexWhere((track) => track.id == resumeId);

        // Search and nights sit under the header, not above it: the header
        // is this page's title, and the first thing read should be what the
        // collection is.
        // Each item keeps the page padding itself, so that the row of nights
        // can run edge to edge.
        final page = AppScaffold.scrollPaddingOf(context);
        Widget inset(Widget child) => Padding(
          padding: EdgeInsets.only(left: page.left, right: page.right),
          child: child,
        );

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(top: page.top, bottom: page.bottom),
            itemCount: visible.isEmpty ? 2 : visible.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    inset(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Header(
                            collection: collection,
                            trackCount: tracks.length,
                          ),
                          if (resumeIndex >= 0) ...[
                            AppGlassButton(
                              label: context.tr('recordings_continue'),
                              icon: Icons.play_arrow_rounded,
                              style: AppButtonStyle.primary,
                              expand: true,
                              height: 52,
                              onPressed:
                                  () => ref
                                      .read(recordingsProvider.notifier)
                                      .play(collection, tracks, resumeIndex),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          if (_showSearch) _searchField(context),
                        ],
                      ),
                    ),
                    if (_showChips) _chipRow(context, groups, page.left),
                  ],
                );
              }

              if (visible.isEmpty) {
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    page.left,
                    AppSpacing.xxl,
                    page.right,
                    AppSpacing.xxl,
                  ),
                  child: Center(
                    child: Text(
                      context.tr('recordings_search_empty'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(
                        context,
                        color: context.tokens.inkMuted,
                        fontSize: 15,
                      ),
                    ),
                  ),
                );
              }

              final at = index - 1;
              final entry = visible[at];
              final track = entry.track;
              final previous = at == 0 ? null : visible[at - 1].track;
              final showGroup =
                  track.group != null && track.group != previous?.group;
              final isCurrent =
                  playback.collection?.id == collection.id &&
                  playback.current?.id == track.id;

              return inset(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showGroup)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpacing.md,
                          bottom: AppSpacing.sm,
                        ),
                        child: Text(
                          localizeDigits(context, track.group!),
                          style: AppTextStyles.display(
                            context,
                            fontSize: 16,
                            color: context.tokens.brand,
                          ),
                        ),
                      ),
                    AppListRow(
                      title: localizeDigits(context, track.titleAr),
                      meta:
                          track.subtitleAr.isEmpty
                              ? null
                              : localizeDigits(context, track.subtitleAr),
                      trailingText:
                          track.duration == null
                              ? null
                              : _formatRecordingClock(context, track.duration!),
                      selected: isCurrent,
                      leading: AppIconTile(
                        isCurrent && playback.playing
                            ? Icons.graphic_eq_rounded
                            : Icons.play_arrow_rounded,
                        role: AppIconRole.row,
                        tone:
                            isCurrent ? AppIconTone.brand : AppIconTone.neutral,
                        selected: isCurrent,
                      ),
                      onTap:
                          () => ref
                              .read(recordingsProvider.notifier)
                              .play(collection, tracks, entry.index),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _searchField(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: GlassSearchField(
        controller: _search,
        hintText: context.tr('recordings_search_hint'),
        onChanged: (_) => setState(() {}),
        onClear: () => setState(() {}),
      ),
    );
  }

  Widget _chipRow(BuildContext context, List<String> groups, double gutter) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppChipRow(
        gutter: gutter,
        selectedIndex: _group == null ? 0 : groups.indexOf(_group!) + 1,
        children: [
          AppChip(
            label: context.tr('all'),
            selected: _group == null,
            onChanged: (_) => setState(() => _group = null),
          ),
          for (final group in groups)
            AppChip(
              label: localizeDigits(context, group),
              selected: _group == group,
              onChanged: (_) => setState(() => _group = group),
            ),
        ],
      ),
    );
  }
}

class _PlayerBar extends ConsumerWidget {
  const _PlayerBar({required this.state});

  final RecordingsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final controller = ref.read(recordingsProvider.notifier);
    final current = state.current;
    if (current == null) {
      return const SizedBox.shrink();
    }

    // One floating glass panel over the list (a pushed page hides the shell's
    // own mini-player). Everything inside is flat: glass does not nest.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.sm,
          AppSpacing.page,
          AppSpacing.md,
        ),
        child: GlassContainer(
          borderRadius: AppRadii.xl,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      localizeDigits(
                        context,
                        RecordingsController.displayTitle(current),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: tokens.ink,
                      ),
                    ),
                  ),
                  GhostIconButton(
                    tooltip: context.tr('stop'),
                    onTap: () => controller.stop(),
                    icon: Icons.stop_rounded,
                    size: 22,
                  ),
                ],
              ),
              _SeekBar(onSeek: controller.seek),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  GhostIconButton(
                    tooltip: context.tr('previous'),
                    onTap:
                        state.hasPrevious ? () => controller.previous() : null,
                    icon: Icons.skip_previous_rounded,
                    size: 26,
                  ),
                  GhostIconButton(
                    tooltip: context.tr('recordings_back_30'),
                    onTap: () => controller.skip(const Duration(seconds: -30)),
                    icon: Icons.replay_30_rounded,
                    size: 26,
                  ),
                  _PlayPause(state: state, onToggle: controller.toggle),
                  GhostIconButton(
                    tooltip: context.tr('recordings_forward_30'),
                    onTap: () => controller.skip(const Duration(seconds: 30)),
                    icon: Icons.forward_30_rounded,
                    size: 26,
                  ),
                  GhostIconButton(
                    tooltip: context.tr('next'),
                    onTap: state.hasNext ? () => controller.next() : null,
                    icon: Icons.skip_next_rounded,
                    size: 26,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayPause extends StatelessWidget {
  const _PlayPause({required this.state, required this.onToggle});

  final RecordingsState state;
  final Future<void> Function() onToggle;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final onBrand = Theme.of(context).colorScheme.onPrimary;
    final label = context.tr(state.playing ? 'pause' : 'play');

    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: tokens.brand,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onToggle,
            child: SizedBox(
              width: 60,
              height: 60,
              child: Center(
                child:
                    state.loading
                        ? SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: onBrand,
                          ),
                        )
                        : AnimatedSwitcher(
                          duration: AppMotion.fast,
                          child: Icon(
                            state.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            key: ValueKey(state.playing),
                            size: 34,
                            color: onBrand,
                          ),
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar({required this.onSeek});

  final Future<void> Function(Duration position) onSeek;

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final player = ref.watch(quranAudioPlayerProvider);

    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, snapshot) {
        final duration = player.duration ?? Duration.zero;
        final position = snapshot.data ?? Duration.zero;
        final max = duration.inMilliseconds.toDouble();
        final value = (_dragging ?? position.inMilliseconds.toDouble()).clamp(
          0,
          max <= 0 ? 1 : max,
        );

        return Column(
          children: [
            AppSlider(
              value: value.toDouble(),
              min: 0,
              max: max <= 0 ? 1 : max,
              onChanged:
                  max <= 0 ? null : (raw) => setState(() => _dragging = raw),
              onChangeEnd: (raw) async {
                await widget.onSeek(Duration(milliseconds: raw.round()));
                if (mounted) {
                  setState(() => _dragging = null);
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatRecordingClock(
                      context,
                      Duration(milliseconds: value.round()),
                    ),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                  Text(
                    duration > Duration.zero
                        ? _formatRecordingClock(context, duration)
                        : localizeDigits(context, '0:00'),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Fold Arabic so a typed query matches titles that differ only in harakat,
/// hamza form, ta marbuta, alef maqsura, or digit shape.
String _foldForSearch(String input) {
  final western = toWesternDigits(input);
  final buffer = StringBuffer();
  for (final rune in western.runes) {
    if ((rune >= 0x064B && rune <= 0x0652) ||
        rune == 0x0670 ||
        rune == 0x0640) {
      continue;
    }
    final mapped = switch (rune) {
      0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627,
      0x0629 => 0x0647,
      0x0649 => 0x064A,
      _ => rune,
    };
    buffer.writeCharCode(mapped);
  }
  return buffer.toString();
}

/// `h:mm:ss` past an hour, otherwise `m:ss`. Digits follow the locale.
String _formatRecordingClock(BuildContext context, Duration value) {
  final hours = value.inHours;
  final minutes = value.inMinutes.remainder(60);
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  final raw =
      hours > 0
          ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
          : '$minutes:$seconds';
  return localizeDigits(context, raw);
}
