import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/models/adhan_sound.dart';
import '../../../../core/services/adhan_library.dart';
import '../../../../core/services/adhan_preview_player.dart';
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
import '../widgets/staggered_entrance.dart';

enum _LibraryFilter { all, fajr, rare }

/// Adhans from around the Muslim world, one tap to hear and one to keep.
///
/// The page does not know which prayer it was opened for. The caller hands in
/// the current selection and [onSelected] for that scope (all prayers, or
/// Fajr alone), so choosing here lands exactly where an imported file would —
/// no second set of preferences to keep in step.
class AdhanLibraryPage extends StatefulWidget {
  const AdhanLibraryPage({
    super.key,
    required this.current,
    required this.onSelected,
    this.forFajr = false,
  });

  final AdhanSoundSelection current;

  /// Saves the chosen selection for the scope the user came from.
  final Future<void> Function(AdhanSoundSelection selection) onSelected;

  /// Opens on the Fajr filter, since those are the adhans that include
  /// «الصلاة خير من النوم» and suit only that prayer.
  final bool forFajr;

  @override
  State<AdhanLibraryPage> createState() => _AdhanLibraryPageState();
}

class _AdhanLibraryPageState extends State<AdhanLibraryPage> {
  late final Future<void> _loaded = AdhanLibrary.load();
  late AdhanSoundSelection _current = widget.current;
  late _LibraryFilter _filter =
      widget.forFajr ? _LibraryFilter.fajr : _LibraryFilter.all;

  String? _installingId;
  String? _previewId;
  bool _previewLoading = false;
  StreamSubscription<PlayerState>? _stateSub;

  @override
  void initState() {
    super.initState();
    AdhanPreviewPlayer.playing.addListener(_onPlayingChanged);
  }

  @override
  void dispose() {
    AdhanPreviewPlayer.playing.removeListener(_onPlayingChanged);
    _stateSub?.cancel();
    // A preview left running would keep singing after the page is gone.
    unawaited(AdhanPreviewPlayer.stop());
    super.dispose();
  }

  void _onPlayingChanged() {
    if (!mounted) {
      return;
    }
    setState(() {
      if (AdhanPreviewPlayer.playingId != _previewId) {
        _previewId = null;
        _previewLoading = false;
      }
    });
  }

  String _previewKey(AdhanVoice voice) => 'library_${voice.id}';

  Future<void> _preview(AdhanVoice voice) async {
    final key = _previewKey(voice);
    final stopping = AdhanPreviewPlayer.playingId == key;
    if (!stopping) {
      setState(() {
        _previewId = key;
        _previewLoading = true;
      });
      // The player reports buffering itself; the spinner follows it rather
      // than guessing how long a remote file takes to start.
      _stateSub ??= AdhanPreviewPlayer.stateStream.listen((state) {
        if (!mounted || _previewId == null) {
          return;
        }
        final loading =
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering;
        if (loading != _previewLoading) {
          setState(() => _previewLoading = loading);
        }
      });
    }

    // The id is per voice: a shared custom id would make a second voice look
    // like the one already playing and stop it instead of switching.
    final result = await AdhanPreviewPlayer.toggle(
      AdhanSoundSelection(id: key, uri: voice.url, title: voice.nameAr),
    );
    if (!mounted) {
      return;
    }
    final message = switch (result) {
      AdhanPreviewResult.unavailable => context.tr('preview_unavailable'),
      AdhanPreviewResult.failed => context.tr('preview_failed'),
      AdhanPreviewResult.started || AdhanPreviewResult.stopped => null,
    };
    if (message != null) {
      setState(() {
        _previewId = null;
        _previewLoading = false;
      });
      _toast(message);
    }
  }

  Future<void> _choose(AdhanVoice voice) async {
    if (_installingId != null) {
      return;
    }
    setState(() => _installingId = voice.id);
    try {
      final selection = await AdhanLibrary.install(voice);
      if (!mounted) {
        return;
      }
      await widget.onSelected(selection);
      if (!mounted) {
        return;
      }
      setState(() => _current = selection);
      _toast(
        context
            .tr('adhan_library_chosen')
            .replaceAll('{name}', voice.name(_lang)),
        type: AppToastType.success,
      );
    } on AdhanLibraryException catch (error) {
      AppLogger.warning('Adhan library choose failed: $error');
      if (mounted) {
        _toast(
          context.tr(switch (error.reason) {
            'network' => 'adhan_library_err_network',
            'unsupported' => 'adhan_library_err_unsupported',
            _ => 'adhan_library_err_install',
          }),
        );
      }
    } catch (error, stack) {
      // A full disk or a write the system refused: still say it did not
      // work, rather than let the spinner simply stop.
      AppLogger.error('Adhan library choose failed', error, stack);
      if (mounted) {
        _toast(context.tr('adhan_library_err_install'));
      }
    } finally {
      if (mounted) {
        setState(() => _installingId = null);
      }
    }
  }

  String get _lang => Localizations.localeOf(context).languageCode;

  void _toast(String message, {AppToastType type = AppToastType.neutral}) {
    AppToast.show(context, message, type: type);
  }

  bool _matches(AdhanVoice voice) => switch (_filter) {
    _LibraryFilter.all => true,
    _LibraryFilter.fajr => voice.fajr,
    _LibraryFilter.rare => voice.rare,
  };

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      showBack: true,
      title: 'adhan_library_title',
      body: FutureBuilder<void>(
        future: _loaded,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: AppProgress.circular(size: 30));
          }
          return Builder(builder: _list);
        },
      ),
    );
  }

  Widget _list(BuildContext context) {
    final tokens = context.tokens;
    final selected = AdhanLibrary.voiceFor(_current);
    final children = <Widget>[
      PillSelector<_LibraryFilter>(
        value: _filter,
        onChanged: (filter) => setState(() => _filter = filter),
        options: [
          for (final filter in _LibraryFilter.values)
            PillOption(
              value: filter,
              label: context.tr('adhan_filter_${filter.name}'),
            ),
        ],
      ),
    ];

    var any = false;
    for (final region in AdhanRegion.values) {
      final voices = [
        for (final voice in AdhanLibrary.voices)
          if (voice.region == region && _matches(voice)) voice,
      ];
      if (voices.isEmpty) {
        continue;
      }
      any = true;
      children.add(
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.xl,
            bottom: AppSpacing.md,
          ),
          child: Text(
            context.tr('adhan_region_${region.name}'),
            style: AppTextStyles.display(
              context,
              fontSize: 18,
              color: tokens.ink,
            ),
          ),
        ),
      );
      for (final voice in voices) {
        children.add(_row(context, voice, isSelected: voice == selected));
      }
    }
    if (!any) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppIconTile(
                  Icons.graphic_eq_rounded,
                  role: AppIconRole.feature,
                  tone: AppIconTone.neutral,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  context.tr('adhan_library_empty'),
                  style: AppTextStyles.body(context, color: tokens.inkMuted),
                ),
              ],
            ),
          ),
        ),
      );
    }
    children.add(
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xl),
        child: Text(
          context.tr('adhan_library_note'),
          style: AppTextStyles.caption(
            context,
          ).copyWith(color: tokens.inkMuted),
        ),
      ),
    );

    return ListView(
      padding: AppScaffold.scrollPaddingOf(context),
      children: [
        for (var i = 0; i < children.length; i++)
          i < 6 ? StaggeredEntrance(index: i, child: children[i]) : children[i],
      ],
    );
  }

  Widget _row(
    BuildContext context,
    AdhanVoice voice, {
    required bool isSelected,
  }) {
    final tokens = context.tokens;
    final installing = _installingId == voice.id;
    final previewing = _previewId == _previewKey(voice);
    final size = localizeDigits(
      context,
      (voice.bytes / (1024 * 1024)).toStringAsFixed(1),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        accent: isSelected ? tokens.brand.withValues(alpha: 0.12) : null,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child:
                  previewing && _previewLoading
                      ? const Center(child: AppProgress.circular(size: 24))
                      : AppIconButton(
                        tooltip: context.tr('preview_sound'),
                        flat: true,
                        size: 48,
                        iconSize: 26,
                        icon:
                            previewing
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded,
                        color: previewing ? tokens.brand : tokens.ink,
                        onPressed: () => _preview(voice),
                      ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    voice.name(_lang),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: tokens.ink,
                    ),
                  ),
                  Text(
                    voice.place(_lang),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (voice.fajr) _chip(context, 'adhan_chip_fajr'),
                      if (voice.rare) _chip(context, 'adhan_chip_rare'),
                      Text(
                        context.tr('adhan_size_mb').replaceAll('{n}', size),
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.inkFaint,
                        ),
                      ),
                      if (AdhanLibrary.isInstalled(voice))
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.download_done_rounded,
                              size: 14,
                              color: tokens.inkMuted,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              context.tr('adhan_installed'),
                              style: AppTextStyles.caption(
                                context,
                                color: tokens.inkMuted,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            if (installing)
              const SizedBox(
                width: 48,
                height: 48,
                child: Center(child: AppProgress.circular(size: 24)),
              )
            else if (isSelected)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_rounded, color: tokens.brand),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    context.tr('adhan_selected'),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.brand,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              )
            else
              AppGlassButton(
                label: context.tr('adhan_choose'),
                onPressed: _installingId == null ? () => _choose(voice) : null,
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String key) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.brand.withValues(alpha: 0.12),
        borderRadius: AppRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        child: Text(
          context.tr(key),
          style: AppTextStyles.caption(
            context,
            fontSize: 11.5,
            color: tokens.brand,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
