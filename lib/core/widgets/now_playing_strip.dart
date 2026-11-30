import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

/// Feeds the capsule the play position, and nothing else.
///
/// Kept apart so the position stream — which ticks several times a second —
/// rebuilds only the hairline progress, not the whole glass capsule.
class _MiniPlayerProgress extends ConsumerWidget {
  const _MiniPlayerProgress({required this.entry});

  final NowPlayingEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(quranAudioPlayerProvider);

    return _MiniPlayerCapsule(
      entry: entry,
      progress: StreamBuilder<Duration>(
        stream: player.positionStream,
        builder: (context, snapshot) {
          final total = player.duration;
          final position = snapshot.data ?? Duration.zero;
          // A live stream reports no duration, and a bar with nothing to
          // measure against should not be drawn rather than sit at zero.
          final value =
              (total == null || total.inMilliseconds <= 0)
                  ? null
                  : (position.inMilliseconds / total.inMilliseconds).clamp(
                    0.0,
                    1.0,
                  );
          return _Hairline(value: value);
        },
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline({required this.value});

  final double? value;

  @override
  Widget build(BuildContext context) {
    if (value == null) {
      return const SizedBox.shrink();
    }
    final tokens = context.tokens;
    return ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: LinearProgressIndicator(
        value: value,
        minHeight: 2.5,
        backgroundColor: tokens.ink.withValues(alpha: 0.10),
        valueColor: AlwaysStoppedAnimation(tokens.brand),
      ),
    );
  }
}

class _MiniPlayerCapsule extends StatelessWidget {
  const _MiniPlayerCapsule({required this.entry, required this.progress});

  final NowPlayingEntry entry;
  final Widget progress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = AppGlass.of(context).isSolid;
    final placement = GlassTabBarAccessoryPlacementScope.of(context);
    final inline = placement == GlassTabBarAccessoryPlacement.inline;

    final tile = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () {
        HapticFeedback.mediumImpact();
        entry.onStop();
      },
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [tokens.brand, tokens.brandDeep],
          ),
          boxShadow: AppShadows.glow(tokens.brand, alpha: 0.28),
        ),
        child: Icon(
          entry.icon,
          size: 22,
          color: tokens.isDark ? tokens.ink : tokens.surfaceRaised,
        ),
      ),
    );

    final playButton = _CapsuleButton(
      tooltip: context.tr(entry.playing ? 'pause' : 'play'),
      onTap: entry.onToggle,
      child:
          entry.loading
              ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation(tokens.ink),
                ),
              )
              : Icon(
                entry.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 30,
                color: tokens.ink,
              ),
    );

    final skip = entry.onSkip;

    final body = SizedBox(
      height: MiniPlayer.height,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 8,
              end: 6,
              top: 8,
              bottom: 8,
            ),
            child: Row(
              children: [
                tile,
                if (!inline) ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    // What is playing is one announcement — the surah and the
                    // reciter together — and the buttons beside it stay their
                    // own, because they are what a listener reaches for.
                    child: MergeSemantics(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.body(
                              context,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                              color: tokens.ink,
                            ),
                          ),
                          if (entry.subtitle.isNotEmpty)
                            Text(
                              entry.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption(
                                context,
                                fontSize: 11.5,
                                height: 1.35,
                                color: tokens.inkMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ] else
                  // Condensed beside the tab pill: the title alone, if there is
                  // room for it after the tile and the play button.
                  Expanded(
                    child: LayoutBuilder(
                      builder:
                          (context, box) =>
                              box.maxWidth < 64
                                  ? const SizedBox.shrink()
                                  : Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      start: AppSpacing.md,
                                    ),
                                    child: Text(
                                      entry.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.body(
                                        context,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.35,
                                        color: tokens.ink,
                                      ),
                                    ),
                                  ),
                    ),
                  ),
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
          ),
          if (!inline)
            PositionedDirectional(
              start: 30,
              end: 30,
              bottom: 3,
              child: IgnorePointer(child: progress),
            ),
        ],
      ),
    );

    final capsule = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: entry.onOpen,
      // A downward flick dismisses, the way a sheet would.
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 400) {
          HapticFeedback.mediumImpact();
          entry.onStop();
        }
      },
      child: body,
    );

    return Semantics(
      container: true,
      customSemanticsActions: {
        CustomSemanticsAction(label: context.tr('stop')): () => entry.onStop(),
      },
      child: GlassContainer(
        height: MiniPlayer.height,
        shape: const LiquidRoundedSuperellipse(borderRadius: 30),
        useOwnLayer: true,
        settings: solid ? null : AppGlass.denseSettingsOf(context),
        quality: solid ? GlassQuality.minimal : null,
        color: solid ? tokens.surfaceRaised : null,
        child: capsule,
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
  });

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
          child: SizedBox(width: 48, height: 48, child: Center(child: child)),
        ),
      ),
    );
  }
}
