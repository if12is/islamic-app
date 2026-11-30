import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../data/playlist_store.dart';
import '../../data/services/quran_local_service.dart';
import '../providers/surah_audio_provider.dart';
import '../widgets/quran_reveal.dart';
import '../widgets/quran_states.dart';
import 'now_playing_page.dart';

/// Listening lists: a run of surahs to put on and leave on.
///
/// One list can be marked as the daily listening wird, which is the only one
/// the app ever asks about — a screen that nags about six lists is a screen
/// people stop opening.
class PlaylistsPage extends ConsumerStatefulWidget {
  const PlaylistsPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const PlaylistsPage()));
  }

  @override
  ConsumerState<PlaylistsPage> createState() => _PlaylistsPageState();
}

class _PlaylistsPageState extends ConsumerState<PlaylistsPage> {
  final PlaylistStore _store = PlaylistStore();
  List<Playlist> _playlists = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    // Finishing a list is the one thing worth recording, and only the
    // controller knows when the last surah ran out.
    ref.read(surahAudioProvider.notifier).onPlaylistFinished((id) async {
      await _store.markPlayed(id);
      if (mounted) {
        await _load();
      }
    });
  }

  Future<void> _load() async {
    final playlists = await _store.all();
    if (mounted) {
      setState(() {
        _playlists = playlists;
        _loading = false;
      });
    }
  }

  Future<void> _create() async {
    final name = await _askName(context.tr('playlist_new'), '');
    if (name == null || name.isEmpty) {
      return;
    }
    final playlist = Playlist(
      id: PlaylistStore.mintId(DateTime.now()),
      name: name,
      surahs: const [],
    );
    await _store.save(playlist);
    await _load();
    if (mounted) {
      await _edit(playlist);
    }
  }

  Future<String?> _askName(String title, String initial) async {
    final controller = TextEditingController(text: initial);
    final saved = await AppDialog.show<bool>(
      context: context,
      title: title,
      content: AppTextField(
        controller: controller,
        autofocus: true,
        hintText: context.tr('playlist_name_hint'),
      ),
      actions: [
        AppDialogAction<bool>(label: context.tr('cancel'), value: false),
        AppDialogAction<bool>(
          label: context.tr('save'),
          value: true,
          isPrimary: true,
        ),
      ],
    );
    final text = controller.text.trim();
    controller.dispose();
    if (saved != true) {
      return null;
    }
    return text.length > 60 ? text.substring(0, 60) : text;
  }

  Future<void> _edit(Playlist playlist) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PlaylistEditorPage(playlist: playlist, store: _store),
      ),
    );
    await _load();
  }

  Future<void> _play(Playlist playlist) async {
    if (playlist.isEmpty) {
      return;
    }
    await ref
        .read(surahAudioProvider.notifier)
        .playQueue(playlist.surahs, playlistId: playlist.id);
    if (mounted) {
      await NowPlayingPage.open(context);
    }
  }

  Future<void> _delete(Playlist playlist) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: context.tr('playlist_delete'),
      message: playlist.name,
      confirmLabel: context.tr('delete'),
      destructive: true,
    );
    if (confirmed) {
      await _store.delete(playlist.id);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return AppScaffold(
      title: 'playlists',
      showBack: true,
      floatingActionButton: AppGlassButton(
        style: AppButtonStyle.primary,
        onPressed: _create,
        icon: Icons.add_rounded,
        label: context.tr('playlist_new'),
      ),
      body:
          _loading
              ? const QuranLoading()
              : _playlists.isEmpty
              ? QuranEmptyState(
                icon: Icons.queue_music_rounded,
                message:
                    '${context.tr('playlists_desc')}\n\n'
                    '${context.tr('playlists_empty')}',
              )
              : Builder(
                builder:
                    (context) => ListView(
                      padding: AppScaffold.scrollPaddingOf(context),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.md,
                            left: AppSpacing.xs,
                            right: AppSpacing.xs,
                          ),
                          child: Text(
                            context.tr('playlists_desc'),
                            style: AppTextStyles.caption(
                              context,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ),
                        for (var i = 0; i < _playlists.length; i++)
                          QuranReveal(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: _row(_playlists[i], tokens),
                            ),
                          ),
                      ],
                    ),
              ),
    );
  }

  Widget _row(Playlist playlist, AppTokens tokens) {
    final doneToday = playlist.doneOn(DateTime.now());

    return AppCard(
      onTap: () => _edit(playlist),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: context.tr('play'),
            child: GestureDetector(
              onTap: playlist.isEmpty ? null : () => _play(playlist),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: playlist.isEmpty ? tokens.groundAlt : tokens.brand,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 28,
                  color:
                      playlist.isEmpty
                          ? tokens.inkFaint
                          : (tokens.isDark
                              ? tokens.ground
                              : tokens.surfaceRaised),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.display(
                          context,
                          fontSize: 16,
                          color: tokens.ink,
                        ),
                      ),
                    ),
                    if (playlist.isDailyWird) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        doneToday
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 16,
                        color: doneToday ? tokens.brand : tokens.goldInk,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  playlist.isEmpty
                      ? context.tr('playlist_empty')
                      : '${localizeDigits(context, '${playlist.surahs.length}')} '
                          '${context.tr('surah_word')}'
                          '${playlist.isDailyWird ? ' · ${context.tr('playlist_daily')}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context, color: tokens.inkFaint),
                ),
              ],
            ),
          ),
          AppIconButton(
            flat: true,
            tooltip: context.tr('delete'),
            onPressed: () => _delete(playlist),
            icon: Icons.delete_outline_rounded,
            color: tokens.inkFaint,
          ),
        ],
      ),
    );
  }
}

/// Building a list: search the Mushaf, tap to add, drag to reorder.
class _PlaylistEditorPage extends StatefulWidget {
  const _PlaylistEditorPage({required this.playlist, required this.store});

  final Playlist playlist;
  final PlaylistStore store;

  @override
  State<_PlaylistEditorPage> createState() => _PlaylistEditorPageState();
}

class _PlaylistEditorPageState extends State<_PlaylistEditorPage> {
  final TextEditingController _search = TextEditingController();
  late Playlist _playlist = widget.playlist;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _persist(Playlist next) async {
    setState(() => _playlist = next);
    await widget.store.save(next);
  }

  List<QuranSurahInfo> get _matches {
    final all = QuranLocalService.surahs();
    if (_query.trim().isEmpty) {
      return all;
    }
    return QuranLocalService.searchSurahs(_query);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return AppScaffold(
      showBack: true,
      titleWidget: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          _playlist.name,
          maxLines: 1,
          style: AppTextStyles.display(
            context,
            fontSize: 18,
            color: tokens.ink,
          ),
        ),
      ),
      body: Builder(
        builder: (context) {
          final padding = AppScaffold.scrollPaddingOf(context);
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  padding.left,
                  AppSpacing.sm,
                  padding.right,
                  0,
                ),
                child: AppSettingsSection(
                  children: [
                    AppSwitchTile(
                      icon: Icons.wb_twilight_rounded,
                      value: _playlist.isDailyWird,
                      onChanged:
                          (value) =>
                              _persist(_playlist.copyWith(isDailyWird: value)),
                      title: context.tr('playlist_daily'),
                      subtitle: context.tr('playlist_daily_desc'),
                    ),
                  ],
                ),
              ),
              if (_playlist.surahs.isNotEmpty)
                SizedBox(
                  height: 52,
                  child: ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: false,
                    padding: EdgeInsets.symmetric(horizontal: padding.left),
                    proxyDecorator:
                        (child, _, _) =>
                            Material(color: Colors.transparent, child: child),
                    itemCount: _playlist.surahs.length,
                    // onReorderItem, not onReorder: it hands back an index
                    // already adjusted for the removal, so the off-by-one
                    // correction the old callback needed is gone.
                    onReorderItem: (from, to) {
                      final surahs = [..._playlist.surahs];
                      surahs.insert(to, surahs.removeAt(from));
                      _persist(_playlist.copyWith(surahs: surahs));
                    },
                    itemBuilder: (context, index) {
                      final number = _playlist.surahs[index];
                      return ReorderableDragStartListener(
                        key: ValueKey('$index-$number'),
                        index: index,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: AppSpacing.sm,
                          ),
                          child: Center(
                            child: _QueueChip(
                              label: QuranLocalService.surahInfo(number).nameAr,
                              onDelete: () {
                                final surahs = [..._playlist.surahs]
                                  ..removeAt(index);
                                _persist(_playlist.copyWith(surahs: surahs));
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  padding.left,
                  AppSpacing.md,
                  padding.right,
                  AppSpacing.sm,
                ),
                child: GlassSearchField(
                  controller: _search,
                  hintText: context.tr('search_surah_hint'),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: padding.copyWith(top: AppSpacing.sm),
                  itemCount: _matches.length,
                  itemBuilder: (context, index) {
                    final info = _matches[index];
                    // A surah can appear twice on purpose — repeating al-Mulk
                    // at the end of a list is a normal thing to want.
                    final count =
                        _playlist.surahs.where((n) => n == info.id).length;

                    return AppListRow(
                      dense: true,
                      badge: localizeDigits(context, '${info.id}'),
                      title: context.isAppRtl ? info.nameAr : info.nameEn,
                      meta:
                          '${localizeDigits(context, '${info.versesCount}')} ${context.tr('verses')}'
                          '${count > 0 ? ' · ×${localizeDigits(context, '$count')}' : ''}',
                      trailing: Icon(
                        Icons.add_circle_outline_rounded,
                        size: 22,
                        color: tokens.brand,
                      ),
                      onTap:
                          () => _persist(
                            _playlist.copyWith(
                              surahs: [..._playlist.surahs, info.id],
                            ),
                          ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One surah in the running order: a soft pill with its name and a way out.
class _QueueChip extends StatelessWidget {
  const _QueueChip({required this.label, required this.onDelete});

  final String label;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: 40,
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.md,
        end: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tokens.brand.withValues(alpha: tokens.isDark ? 0.22 : 0.12),
        borderRadius: AppRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: tokens.ink,
            ),
          ),
          InkResponse(
            onTap: onDelete,
            radius: 20,
            child: SizedBox(
              width: 32,
              height: 32,
              child: Icon(
                Icons.close_rounded,
                size: 17,
                color: tokens.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
