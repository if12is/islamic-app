import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/reciter_catalogue.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/reader_settings_provider.dart';
import '../providers/surah_audio_provider.dart';
import '../widgets/quran_reveal.dart';
import '../widgets/recitation_picker_sheet.dart';
import '../widgets/surah_cover_art.dart';
import 'downloads_page.dart';

/// The full player: one recitation, and every control it needs.
///
/// The mini bar on the Quran screen is a summary of this, not a separate
/// player — both read [surahAudioProvider], so a speed set here is the speed
/// there and closing this screen does not stop anything.
class NowPlayingPage extends ConsumerWidget {
  const NowPlayingPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: AppMotion.base,
        reverseTransitionDuration: AppMotion.base,
        pageBuilder: (_, animation, _) => const NowPlayingPage(),
        transitionsBuilder: (_, animation, _, child) {
          // Rises from the bar it was tapped on, and drops back onto it.
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: AppMotion.enter),
            ),
            child: child,
          );
        },
      ),
    );
  }

  static const List<int> _sleepMinutes = [15, 30, 45, 60];
  static const List<double> _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final state = ref.watch(surahAudioProvider);
    final controller = ref.read(surahAudioProvider.notifier);
    final player = ref.read(quranAudioPlayerProvider);

    final surah = state.surahNumber;
    if (surah == null) {
      // Playback ended while this was open. Fall back rather than show a
      // player with nothing in it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.of(context).maybePop();
        }
      });
      return const AppScaffold(body: SizedBox.shrink());
    }

    final info = QuranLocalService.surahInfo(surah);

    return AppScaffold(
      title: 'now_playing',
      leading: AppIconButton(
        tooltip: context.tr('offline_downloads'),
        icon: Icons.cloud_download_outlined,
        onPressed:
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DownloadsPage()),
            ),
      ),
      actions: [
        AppIconButton(
          tooltip: context.tr('close'),
          icon: Icons.keyboard_arrow_down_rounded,
          iconSize: 26,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          // The artwork gives up its room first on a short screen, so the
          // controls never slide under the edge.
          final art = math.min(
            constraints.maxWidth - AppSpacing.page * 2,
            constraints.maxHeight * 0.38,
          );

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              children: [
                QuranReveal(
                  child: _Artwork(
                    playing: state.playing,
                    size: math.max(art, 150),
                    child: SurahCoverArt(size: math.max(art, 150), info: info),
                  ),
                ),
                // The name, the kind of surah and its length are all on the
                // tile now. The line that used to sit here said "7 آية" —
                // the singular, with a Latin digit, in an Arabic interface.
                const SizedBox(height: AppSpacing.lg),
                QuranReveal(
                  index: 1,
                  child: _reciterRow(context, ref, state, tokens),
                ),
                const SizedBox(height: AppSpacing.lg),
                QuranReveal(
                  index: 2,
                  child: GlassContainer(
                    borderRadius: AppRadii.xl,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: Column(
                      children: [
                        _Seekbar(player: player, onSeek: controller.seek),
                        const SizedBox(height: AppSpacing.sm),
                        _transport(context, state, controller, tokens),
                        const SizedBox(height: AppSpacing.md),
                        _extras(context, ref, state, controller, tokens),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _reciterRow(
    BuildContext context,
    WidgetRef ref,
    SurahPlaybackState state,
    AppTokens tokens,
  ) {
    return FutureBuilder<List<ReciterVoice>>(
      future: ReciterCatalogue.load(),
      builder: (context, snapshot) {
        final voices = snapshot.data ?? ReciterCatalogue.bundled;
        final voice = ReciterCatalogue.byId(state.reciterId, voices);
        final name = ReciterCatalogue.displayName(state.reciterId, voices);
        final style = voice?.styleAr ?? '';

        return Material(
          color: tokens.surface.withValues(alpha: tokens.isDark ? 0.7 : 0.78),
          borderRadius: AppRadii.pillAll,
          child: InkWell(
            borderRadius: AppRadii.pillAll,
            onTap: () async {
              final surahNumber = state.surahNumber;
              if (surahNumber == null) {
                return;
              }
              final chosen = await RecitationPickerSheet.showSurah(
                context,
                selectedId: state.reciterId,
                edition: ref.read(readerSettingsProvider).edition,
                surahNumber: surahNumber,
              );
              if (chosen == null) {
                return;
              }
              ref.read(readerSettingsProvider.notifier).setReciter(chosen.id);
              await ref.read(surahAudioProvider.notifier).setReciter(chosen.id);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.record_voice_over_outlined,
                      size: 18,
                      color: tokens.brand,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption(
                              context,
                              color: tokens.ink,
                              fontSize: 13.5,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (style.isNotEmpty)
                            Text(
                              style,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption(
                                context,
                                color: tokens.inkFaint,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: tokens.inkFaint,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _transport(
    BuildContext context,
    SurahPlaybackState state,
    SurahAudioController controller,
    AppTokens tokens,
  ) {
    final rtl = context.isAppRtl;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // The skip glyphs point along the direction of reading, so they turn
        // round in Arabic; the ten-second arrows describe time, not place.
        _round(
          context,
          icon: rtl ? Icons.skip_next_rounded : Icons.skip_previous_rounded,
          tooltipKey: 'previous_surah',
          onTap: controller.previousSurah,
        ),
        _round(
          context,
          icon: Icons.replay_10_rounded,
          tooltipKey: 'back_ten',
          onTap: () => controller.skip(const Duration(seconds: -10)),
        ),
        _PlayButton(
          playing: state.playing,
          loading: state.loading,
          onTap: controller.toggle,
          tokens: tokens,
        ),
        _round(
          context,
          icon: Icons.forward_10_rounded,
          tooltipKey: 'forward_ten',
          onTap: () => controller.skip(const Duration(seconds: 10)),
        ),
        _round(
          context,
          icon: rtl ? Icons.skip_previous_rounded : Icons.skip_next_rounded,
          tooltipKey: 'next_surah',
          onTap: controller.nextSurah,
        ),
      ],
    );
  }

  Widget _round(
    BuildContext context, {
    required IconData icon,
    required String tooltipKey,
    required VoidCallback onTap,
  }) {
    return AppIconButton(
      flat: true,
      size: 48,
      iconSize: 28,
      icon: icon,
      tooltip: context.tr(tooltipKey),
      onPressed: onTap,
    );
  }

  Widget _extras(
    BuildContext context,
    WidgetRef ref,
    SurahPlaybackState state,
    SurahAudioController controller,
    AppTokens tokens,
  ) {
    final remaining = state.sleepTimerRemaining;

    return Column(
      children: [
        Divider(height: 1, color: tokens.line.withValues(alpha: 0.6)),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _toggle(
              context,
              tokens,
              icon: Icons.repeat_rounded,
              labelKey: 'repeat_surah',
              active: state.repeatSurah,
              onTap: () => controller.setRepeatSurah(!state.repeatSurah),
            ),
            _toggle(
              context,
              tokens,
              icon: Icons.bedtime_outlined,
              labelKey: 'sleep_timer',
              active: state.hasSleepTimer,
              onTap: () => _sleepSheet(context, state, controller),
            ),
            _toggle(
              context,
              tokens,
              icon: Icons.speed_rounded,
              labelKey: 'playback_speed',
              label: '${state.speed.toStringAsFixed(2)}×',
              active: state.speed != 1.0,
              onTap: () => _speedSheet(context, state, controller),
            ),
            _toggle(
              context,
              tokens,
              icon: Icons.stop_circle_outlined,
              labelKey: 'stop',
              active: false,
              onTap: controller.stop,
            ),
          ],
        ),
        if (remaining != null || state.stopAtEnd) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            state.stopAtEnd
                ? context.tr('end_of_passage')
                : '${context.tr('sleep_timer')}: '
                    '${remaining!.inMinutes + 1} '
                    '${context.tr('minutes_short')}',
            style: AppTextStyles.caption(
              context,
              color: tokens.goldInk,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }

  Widget _toggle(
    BuildContext context,
    AppTokens tokens, {
    required IconData icon,
    required String labelKey,
    required bool active,
    required VoidCallback onTap,
    String? label,
  }) {
    final colour = active ? tokens.brand : tokens.inkMuted;

    return Semantics(
      button: true,
      toggled: active,
      label: context.tr(labelKey),
      child: ExcludeSemantics(
        child: InkResponse(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          radius: 36,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: AppMotion.fast,
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        active
                            ? tokens.brand.withValues(
                              alpha: tokens.isDark ? 0.30 : 0.16,
                            )
                            : Colors.transparent,
                  ),
                  child: Icon(icon, size: 22, color: colour),
                ),
                const SizedBox(height: 2),
                Text(
                  label ?? context.tr(labelKey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(
                    context,
                    color: colour,
                    fontSize: 11,
                  ).copyWith(
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _sleepSheet(
    BuildContext context,
    SurahPlaybackState state,
    SurahAudioController controller,
  ) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('sleep_timer'),
      builder:
          (sheetContext) => AppSettingsSection(
            children: [
              AppListTile(
                icon: Icons.timer_off_outlined,
                title: sheetContext.tr('minutes_off'),
                trailing:
                    state.hasSleepTimer
                        ? null
                        : Icon(
                          Icons.check_rounded,
                          color: sheetContext.tokens.brand,
                        ),
                onTap: () {
                  controller.setSleepTimer(null);
                  Navigator.of(sheetContext).pop();
                },
              ),
              for (final minutes in _sleepMinutes)
                AppListTile(
                  icon: Icons.bedtime_outlined,
                  title: AppLocalizations.translate(
                    Localizations.localeOf(sheetContext).languageCode,
                    'minutes_value',
                    replacements: {'minutes': '$minutes'},
                  ),
                  onTap: () {
                    controller.setSleepTimer(Duration(minutes: minutes));
                    Navigator.of(sheetContext).pop();
                  },
                ),
              AppListTile(
                icon: Icons.flag_outlined,
                title: sheetContext.tr('end_of_passage'),
                trailing:
                    state.stopAtEnd
                        ? Icon(
                          Icons.check_rounded,
                          color: sheetContext.tokens.brand,
                        )
                        : null,
                onTap: () {
                  controller.stopAtEndOfSurah();
                  Navigator.of(sheetContext).pop();
                },
              ),
            ],
          ),
    );
  }

  Future<void> _speedSheet(
    BuildContext context,
    SurahPlaybackState state,
    SurahAudioController controller,
  ) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('playback_speed'),
      builder:
          (sheetContext) => AppSettingsSection(
            children: [
              for (final speed in _speeds)
                AppListTile(
                  icon: Icons.speed_rounded,
                  title: '${speed.toStringAsFixed(2)}×',
                  trailing:
                      (state.speed - speed).abs() < 0.01
                          ? Icon(
                            Icons.check_rounded,
                            color: sheetContext.tokens.brand,
                          )
                          : null,
                  onTap: () {
                    controller.setSpeed(speed);
                    Navigator.of(sheetContext).pop();
                  },
                ),
            ],
          ),
    );
  }
}

/// The cover, which breathes with the recitation: full size while it plays,
/// settled a little smaller while it is paused — the way a record sleeve sits
/// back when the needle lifts — over a soft pool of the brand's own colours.
class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.playing,
    required this.size,
    required this.child,
  });

  final bool playing;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // A pool of light that fades out well beyond the tile, so it has no
          // edge of its own to show.
          Positioned(
            left: -size * 0.35,
            right: -size * 0.35,
            top: -size * 0.35,
            bottom: -size * 0.35,
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: AppMotion.slow,
                opacity: playing ? 1 : 0.45,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.5,
                      colors: [
                        tokens.gold.withValues(
                          alpha: tokens.isDark ? 0.22 : 0.34,
                        ),
                        tokens.gold.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedScale(
            scale: playing ? 1 : 0.9,
            duration: AppMotion.slow,
            curve: Curves.easeOutBack,
            child: child,
          ),
        ],
      ),
    );
  }
}

/// The big play control, with the buffering state inside it rather than beside
/// it — a spinner next to a play button leaves you unsure which one is live.
class _PlayButton extends StatefulWidget {
  const _PlayButton({
    required this.playing,
    required this.loading,
    required this.onTap,
    required this.tokens,
  });

  final bool playing;
  final bool loading;
  final VoidCallback onTap;
  final AppTokens tokens;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final foreground = tokens.isDark ? tokens.ground : tokens.surfaceRaised;

    return Semantics(
      button: true,
      label: context.tr(widget.playing ? 'pause' : 'play'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.92 : 1,
          duration: AppMotion.fast,
          curve: Curves.easeOut,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(tokens.brand, Colors.white, 0.14)!,
                  tokens.brand,
                ],
              ),
              boxShadow: AppShadows.glow(tokens.brand),
            ),
            child:
                widget.loading
                    ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation(foreground),
                      ),
                    )
                    : AnimatedSwitcher(
                      duration: AppMotion.fast,
                      transitionBuilder:
                          (child, animation) => ScaleTransition(
                            scale: animation,
                            child: FadeTransition(
                              opacity: animation,
                              child: child,
                            ),
                          ),
                      child: Icon(
                        widget.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        key: ValueKey(widget.playing),
                        size: 42,
                        color: foreground,
                      ),
                    ),
          ),
        ),
      ),
    );
  }
}

/// Position, duration, and a bar you can drag.
///
/// It holds the value being dragged locally: reading straight from the stream
/// makes the thumb snap back under the finger every time a position event
/// arrives, which feels like the drag is being fought.
class _Seekbar extends StatefulWidget {
  const _Seekbar({required this.player, required this.onSeek});

  final AudioPlayer player;
  final Future<void> Function(Duration position) onSeek;

  @override
  State<_Seekbar> createState() => _SeekbarState();
}

class _SeekbarState extends State<_Seekbar> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return StreamBuilder<Duration>(
      stream: widget.player.positionStream,
      builder: (context, snapshot) {
        final duration = widget.player.duration ?? Duration.zero;
        final position = snapshot.data ?? Duration.zero;
        final max = duration.inMilliseconds.toDouble();
        final value = (_dragging ?? position.inMilliseconds.toDouble()).clamp(
          0,
          max <= 0 ? 1 : max,
        );

        return Column(
          children: [
            // Time runs one way whatever the language: the bar always fills
            // from the start edge of the reading direction, and the slider
            // follows the ambient direction by itself.
            // A plain, high-contrast track: the shared glass slider's idle
            // track vanishes against the glass panel it sits on, and a seek
            // bar that cannot be seen cannot be used.
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
                activeTrackColor: tokens.brand,
                inactiveTrackColor: tokens.ink.withValues(alpha: 0.16),
                thumbColor: tokens.brand,
              ),
              child: Slider(
                value: value.toDouble(),
                max: max <= 0 ? 1 : max,
                // Nothing loaded yet: a bar that can be dragged but does
                // nothing is worse than one that plainly cannot.
                onChanged:
                    max <= 0 ? null : (raw) => setState(() => _dragging = raw),
                onChangeEnd: (raw) async {
                  await widget.onSeek(Duration(milliseconds: raw.round()));
                  if (mounted) {
                    setState(() => _dragging = null);
                  }
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatDuration(Duration(milliseconds: value.round())),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                  Text(
                    duration > Duration.zero
                        ? formatDuration(duration)
                        : '--:--',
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

  /// `05:48`, or `1:05:48` once it passes the hour.
  static String formatDuration(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }
}
