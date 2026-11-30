import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' show AudioPlayer;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../features/broadcasts/presentation/pages/broadcasts_page.dart';
import '../../features/broadcasts/presentation/pages/recording_collection_page.dart';
import '../../features/broadcasts/presentation/providers/radio_provider.dart';
import '../../features/broadcasts/presentation/providers/recordings_provider.dart';
import '../../features/quran/data/services/quran_local_service.dart';
import '../../features/quran/presentation/pages/now_playing_page.dart';
import '../../features/quran/presentation/pages/surah_reader_page.dart';
import '../../features/quran/presentation/providers/quran_audio_provider.dart';
import '../../features/quran/presentation/providers/surah_audio_provider.dart';
import '../localization/app_localizations.dart';
import '../services/app_audio.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_glass_scope.dart';

/// Who holds the shared player, as something the widget tree can watch.
///
/// The three controllers each change state when they gain or lose the player,
/// so watching them is usually enough — but only usually. This closes the gap
/// where the owner changes and the losing controller's state happens to come
/// out identical, which would leave the mini-player naming audio that has
/// stopped.
final audioOwnerProvider = StreamProvider<AudioOwner>(
  (ref) => AppAudio.ownerChanges,
);

/// Whether there is anything to show in the mini-player right now.
///
/// The home shell watches this to slide the player in above the tab bar and to
/// leave room for it at the foot of every scrollable.
final nowPlayingActiveProvider = Provider<bool>((ref) {
  ref.watch(audioOwnerProvider);
  final surah = ref.watch(surahAudioProvider);
  final verses = ref.watch(quranAudioProvider);
  final radio = ref.watch(radioProvider);
  final recordings = ref.watch(recordingsProvider);

  switch (AppAudio.owner) {
    case AudioOwner.radio:
      return radio.station != null;
    case AudioOwner.surah:
      return surah.surahNumber != null;
    case AudioOwner.verses:
      final key = verses.currentKey;
      return key != null &&
          verses.hasQueue &&
          int.tryParse(key.split(':').first) != null;
    case AudioOwner.recordings:
      return recordings.current != null && recordings.collection != null;
    case AudioOwner.adhanPreview:
    case AudioOwner.none:
      return false;
  }
});

/// One line of "this is playing", with everything the player needs to act on it.
class NowPlayingEntry {
  const NowPlayingEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.playing,
    required this.loading,
    required this.onToggle,
    required this.onStop,
    required this.onOpen,
    this.onSkip,
    this.skipIcon = Icons.forward_30_rounded,
    this.skipTooltipKey = 'skip_forward_30',
    this.isLive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool playing;
  final bool loading;
  final Future<void> Function() onToggle;
  final Future<void> Function() onStop;
  final VoidCallback onOpen;

  /// Forward 30 seconds (or the next verse). `null` for a live stream, which
  /// has nowhere to skip to.
  final Future<void> Function()? onSkip;
  final IconData skipIcon;
  final String skipTooltipKey;

  /// A live broadcast: no duration, so a live dot replaces the progress.
  final bool isLive;
}

/// Whichever source currently owns the shared player, as a [NowPlayingEntry].
///
/// Reading the owner rather than each controller's own `playing` flag is what
/// keeps two players from claiming the same audio: only one thing can hold the
/// player, and it says so. Call from a widget that already watches
/// [nowPlayingActiveProvider] (or the controllers).
NowPlayingEntry? resolveNowPlaying(BuildContext context, WidgetRef ref) {
  final surah = ref.watch(surahAudioProvider);
  final verses = ref.watch(quranAudioProvider);
  final radio = ref.watch(radioProvider);
  ref.watch(recordingsProvider);

  const thirty = Duration(seconds: 30);

  switch (AppAudio.owner) {
    case AudioOwner.radio:
      final station = radio.station;
      if (station == null) {
        return null;
      }
      return NowPlayingEntry(
        icon: Icons.radio_rounded,
        title: station.name,
        subtitle: context.tr(
          radio.connecting ? 'broadcast_connecting' : 'broadcast_live',
        ),
        playing: radio.playing,
        loading: radio.connecting,
        onToggle: ref.read(radioProvider.notifier).toggle,
        onStop: ref.read(radioProvider.notifier).stop,
        onOpen: () => BroadcastsPage.open(context),
        isLive: true,
      );

    case AudioOwner.surah:
      final number = surah.surahNumber;
      if (number == null) {
        return null;
      }
      final info = QuranLocalService.surahInfo(number);
      return NowPlayingEntry(
        icon: Icons.menu_book_rounded,
        title: 'سورة ${info.nameAr}',
        subtitle: SurahAudioController.displayNameFor(surah.reciterId),
        playing: surah.playing,
        loading: surah.loading,
        onToggle: ref.read(surahAudioProvider.notifier).toggle,
        onStop: ref.read(surahAudioProvider.notifier).stop,
        onOpen: () => NowPlayingPage.open(context),
        onSkip: () => ref.read(surahAudioProvider.notifier).skip(thirty),
      );

    case AudioOwner.verses:
      final key = verses.currentKey;
      if (key == null || !verses.hasQueue) {
        return null;
      }
      final parts = key.split(':');
      final surahNumber = int.tryParse(parts.first);
      final verseNumber = parts.length > 1 ? int.tryParse(parts[1]) : null;
      if (surahNumber == null) {
        return null;
      }
      final info = QuranLocalService.surahInfo(surahNumber);
      return NowPlayingEntry(
        icon: Icons.graphic_eq_rounded,
        title: 'سورة ${info.nameAr}',
        subtitle:
            verseNumber == null
                ? ''
                : '${context.tr('ayah_word')} $verseNumber',
        playing: verses.playing,
        loading: verses.loading,
        onToggle: ref.read(quranAudioProvider.notifier).toggle,
        onStop: ref.read(quranAudioProvider.notifier).stop,
        // Straight to the verse being recited, not the top of the surah.
        onOpen:
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder:
                    (_) => SurahReaderPage(
                      surahNumber: surahNumber,
                      initialVerse: verseNumber,
                    ),
              ),
            ),
        // A verse recitation has no "30 seconds": forward is the next verse.
        onSkip: ref.read(quranAudioProvider.notifier).next,
        skipIcon: Icons.skip_next_rounded,
        skipTooltipKey: 'next',
      );

    case AudioOwner.recordings:
      final recording = ref.read(recordingsProvider);
      final track = recording.current;
      final collection = recording.collection;
      if (track == null || collection == null) {
        return null;
      }
      return NowPlayingEntry(
        icon: Icons.album_rounded,
        title: RecordingsController.displayTitle(track),
        subtitle: collection.reciterAr,
        playing: recording.playing,
        loading: recording.loading,
        onToggle: ref.read(recordingsProvider.notifier).toggle,
        onStop: ref.read(recordingsProvider.notifier).stop,
        onOpen: () => RecordingCollectionPage.open(context, collection),
        onSkip: () => ref.read(recordingsProvider.notifier).skip(thirty),
      );

    case AudioOwner.adhanPreview:
    case AudioOwner.none:
      return null;
  }
}

/// The floating glass mini-player: a rounded icon tile, what is playing,
/// play/pause and a 30-second skip, in a capsule that appears only while audio
/// is loaded.
///
/// Mounted by the home shell as the tab bar's `bottomAccessory`, so it rides
/// above the bar and tucks in beside it when the bar condenses. Tapping the
/// capsule opens the full player; a downward swipe (or the long-press on the
/// tile) stops playback.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  /// How tall the capsule is, so the shell can leave room for it.
  static const double height = 60;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(nowPlayingActiveProvider);
    final entry = resolveNowPlaying(context, ref);
    if (entry == null) {
      return const SizedBox(width: double.infinity);
    }
    return _MiniPlayerProgress(entry: entry);
  }
}

/// The old name of the mini-player, kept for the one pushed page that mounts
/// it on its own (Broadcasts). It renders the same glass capsule, with its own
/// slide-in, outside the shell.
class NowPlayingStrip extends ConsumerWidget {
  const NowPlayingStrip({super.key});

  /// Capsule plus its breathing room.
  static const double height = MiniPlayer.height + AppSpacing.sm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(nowPlayingActiveProvider);
    return AnimatedSize(
      duration: AppMotion.base,
      curve: AppMotion.enter,
      alignment: Alignment.bottomCenter,
      child:
          active
              ? const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: MiniPlayer(),
              )
              : const SizedBox(width: double.infinity),
    );
  }
}

/// How far through the current audio is, as a fraction `0..1`, or `null` when
/// there is nothing to measure against (a live stream, or a duration the player
/// has not reported yet).
double? playbackFraction(Duration position, Duration? total) {
  if (total == null || total.inMilliseconds <= 0) {
    return null;
  }
  return (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
}

/// Where the mini-player reads its position from. Kept as a small value so the
/// capsule can be mounted in a test with a stream of its own.
class PlaybackProgress {
  const PlaybackProgress({required this.positions, required this.duration});

  /// The shared player's position, which ticks several times a second.
  factory PlaybackProgress.of(AudioPlayer player) => PlaybackProgress(
    positions: player.positionStream,
    duration: () => player.duration,
  );

  final Stream<Duration> positions;
  final Duration? Function() duration;
}

/// The shared player's position source. A provider so a test (or the visual
/// harness) can swap in a position of its own.
final playbackProgressProvider = Provider<PlaybackProgress>(
  (ref) => PlaybackProgress.of(ref.watch(quranAudioPlayerProvider)),
);

/// Feeds the capsule the player's position source, and nothing else.
class _MiniPlayerProgress extends ConsumerWidget {
  const _MiniPlayerProgress({required this.entry});

  final NowPlayingEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MiniPlayerCapsule(
      entry: entry,
      progress: ref.watch(playbackProgressProvider),
    );
  }
}

/// The slim progress bar of the expanded mini-player, under the title.
///
/// Rebuilds on the position stream alone, so the glass capsule around it is not
/// repainted several times a second. While the duration is unknown it keeps its
/// place (so nothing jumps when it arrives) but fades out.
class MiniPlayerProgressBar extends StatelessWidget {
  const MiniPlayerProgressBar({
    super.key,
    required this.progress,
    this.live = false,
  });

  final PlaybackProgress progress;

  /// A live broadcast: no fill, a steady "live" dot and a faint rule instead.
  final bool live;

  static const double height = 3.5;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final track = tokens.ink.withValues(alpha: tokens.isDark ? 0.16 : 0.12);

    if (live) {
      return Row(
        children: [
          _LiveDot(color: tokens.danger),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: AppRadii.pillAll,
              child: ColoredBox(
                color: tokens.danger.withValues(alpha: 0.28),
                child: const SizedBox(height: height, width: double.infinity),
              ),
            ),
          ),
        ],
      );
    }

    return StreamBuilder<Duration>(
      stream: progress.positions,
      builder: (context, snapshot) {
        final value = playbackFraction(
          snapshot.data ?? Duration.zero,
          progress.duration(),
        );
        return AnimatedOpacity(
          duration: AppMotion.base,
          opacity: value == null ? 0 : 1,
          child: ClipRRect(
            borderRadius: AppRadii.pillAll,
            child: SizedBox(
              height: height,
              child: LinearProgressIndicator(
                value: value ?? 0,
                minHeight: height,
                backgroundColor: track,
                valueColor: AlwaysStoppedAnimation(tokens.brand),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      boxShadow: [
        BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 5),
      ],
    ),
    child: const SizedBox(width: 7, height: 7),
  );
}

/// The floating glass mini-player capsule.
///
/// **Anatomy** (the same in both shapes, so the eye finds the same things in the
/// same order, in the reading direction): artwork tile, title (and subtitle,
/// when there is width), play/pause, skip.
///
/// * **Expanded** (above the bar, 60 high): a 44 tile with 8 padding on every
///   side, title + subtitle, a slim progress bar beneath them, play/pause, skip.
/// * **Condensed** (beside the condensed tab circle, 50 high — the same height
///   and centre line as that circle and the search button): a 38 tile with the
///   same concentric padding, title (and subtitle if it fits), and play/pause
///   with the progress as a ring around it. No skip.
///
/// Both shapes use a fully rounded capsule (radius = height / 2), the same
/// roundness as the circles beside it. Live radio shows a steady "live" dot in
/// place of the progress.
class MiniPlayerCapsule extends StatelessWidget {
  const MiniPlayerCapsule({
    super.key,
    required this.entry,
    required this.progress,
  });

  final NowPlayingEntry entry;
  final PlaybackProgress progress;

  /// Height beside the condensed bar: equal to the condensed tab circle.
  static const double condensedHeight = 50;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = AppGlass.of(context).isSolid;
    final inline =
        GlassTabBarAccessoryPlacementScope.of(context) ==
        GlassTabBarAccessoryPlacement.inline;

    // The package keeps the accessory slot at [MiniPlayer.height] and centres
    // it on the bar's centre line; the capsule itself shrinks inside it, so
    // when condensed it is exactly as tall as the circles beside it.
    return SizedBox(
      height: MiniPlayer.height,
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(
            end: inline ? condensedHeight : MiniPlayer.height,
          ),
          duration: AppMotion.base,
          curve: AppMotion.enter,
          builder: (context, height, _) {
            return Semantics(
              container: true,
              customSemanticsActions: {
                CustomSemanticsAction(label: context.tr('stop')):
                    () => entry.onStop(),
              },
              child: GlassContainer(
                height: height,
                shape: LiquidRoundedSuperellipse(borderRadius: height / 2),
                useOwnLayer: true,
                settings: solid ? null : AppGlass.denseSettingsOf(context),
                quality: solid ? GlassQuality.minimal : null,
                color: solid ? tokens.surfaceRaised : null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: entry.onOpen,
                  // A downward flick dismisses, the way a sheet would.
                  onVerticalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) > 400) {
                      HapticFeedback.mediumImpact();
                      entry.onStop();
                    }
                  },
                  child: _CapsuleBody(
                    entry: entry,
                    progress: progress,
                    inline: inline,
                    height: height,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CapsuleBody extends StatelessWidget {
  const _CapsuleBody({
    required this.entry,
    required this.progress,
    required this.inline,
    required this.height,
  });

  final NowPlayingEntry entry;
  final PlaybackProgress progress;
  final bool inline;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    // Concentric: the padding around the tile is what is left of the height,
    // so the tile's corners follow the capsule's.
    final tileSize = inline ? 36.0 : 44.0;
    final pad = (height - tileSize) / 2;
    final titleSize = inline ? 12.5 : 14.0;

    final tile = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () {
        HapticFeedback.mediumImpact();
        entry.onStop();
      },
      child: Container(
        width: tileSize,
        height: tileSize,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(tileSize * 0.32),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [tokens.brand, tokens.brandDeep],
          ),
          boxShadow: AppShadows.glow(tokens.brand, alpha: 0.24),
        ),
        child: Icon(
          entry.icon,
          size: tileSize * 0.5,
          color: tokens.isDark ? tokens.ink : tokens.surfaceRaised,
        ),
      ),
    );

    Widget titleBlock(bool withSubtitle, bool withProgress) => MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        // Stretch so the progress bar spans the whole text column; the texts
        // still start at the reading-direction edge.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.body(
              context,
              fontSize: titleSize,
              fontWeight: FontWeight.w700,
              height: 1.3,
              color: tokens.ink,
            ),
          ),
          if (withSubtitle && entry.subtitle.isNotEmpty)
            Text(
              entry.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(
                context,
                fontSize: inline ? 11 : 11.5,
                height: 1.3,
                color: tokens.inkMuted,
              ),
            ),
          if (withProgress) ...[
            const SizedBox(height: 5),
            MiniPlayerProgressBar(progress: progress, live: entry.isLive),
          ],
        ],
      ),
    );

    final text = Expanded(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: inline ? 6 : 10,
          end: inline ? 2 : 8,
        ),
        child:
            inline
                ? LayoutBuilder(
                  builder: (context, box) {
                    if (box.maxWidth < 44) {
                      return const SizedBox.shrink();
                    }
                    // Title alone when tight; the subtitle joins it when the
                    // text column is wide enough to carry both.
                    return Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: titleBlock(box.maxWidth >= 116, false),
                    );
                  },
                )
                : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: titleBlock(true, true),
                ),
      ),
    );

    final glyph =
        entry.loading
            ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation(tokens.ink),
              ),
            )
            : Icon(
              entry.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: inline ? 22 : 30,
              color: tokens.ink,
            );

    final playButton = _CapsuleButton(
      width: inline ? 44 : 48,
      tooltip: context.tr(entry.playing ? 'pause' : 'play'),
      onTap: entry.onToggle,
      child:
          inline
              // The progress as a ring around the button: a thin determinate
              // arc on a faint track, inside the 48 target.
              ? _ProgressRing(
                progress: progress,
                live: entry.isLive,
                child: glyph,
              )
              : glyph,
    );

    final skip = entry.onSkip;

    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: pad,
        end: pad > 4 ? pad - 2 : 3,
      ),
      child: Row(
        children: [
          tile,
          text,
          playButton,
          if (!inline && skip != null)
            _CapsuleButton(
              tooltip: context.tr(entry.skipTooltipKey),
              onTap: skip,
              child: Icon(
                entry.skipIcon,
                size: 26,
                color: tokens.ink,
                // The canonical "forward 30" glyph in both directions —
                // mirrored it reads as a rewind.
                textDirection: TextDirection.ltr,
              ),
            ),
        ],
      ),
    );
  }
}

/// A thin determinate ring around the play/pause glyph (condensed chip).
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.progress,
    required this.live,
    required this.child,
  });

  final PlaybackProgress progress;
  final bool live;
  final Widget child;

  static const double size = 34;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final track = tokens.ink.withValues(alpha: tokens.isDark ? 0.16 : 0.12);

    Widget ring(double? value) => SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: value ?? (live ? 1 : 0),
              strokeWidth: 2.5,
              backgroundColor: track,
              valueColor: AlwaysStoppedAnimation(
                live ? tokens.danger.withValues(alpha: 0.5) : tokens.brand,
              ),
            ),
          ),
          child,
        ],
      ),
    );

    if (live) {
      return ring(null);
    }
    return StreamBuilder<Duration>(
      stream: progress.positions,
      builder:
          (context, snapshot) => ring(
            playbackFraction(
              snapshot.data ?? Duration.zero,
              progress.duration(),
            ),
          ),
    );
  }
}

/// A bare 44px icon button that sits *on* the capsule's glass, so there is
/// never a refractive button nested inside the refractive capsule.
class _CapsuleButton extends StatelessWidget {
  const _CapsuleButton({
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.width = 48,
  });

  final double width;
  final Widget child;
  final Future<void> Function() onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          radius: 26,
          child: SizedBox(
            width: width,
            height: 48,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
