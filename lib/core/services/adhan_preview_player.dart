import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../models/adhan_sound.dart';
import '../utils/app_logger.dart';
import 'app_audio.dart';

/// Outcome of tapping preview, so the screen can tell silence from a real miss.
enum AdhanPreviewResult { started, stopped, unavailable, failed }

/// Plays an adhan out loud, right now, so it can be heard before it is chosen.
///
/// The old preview posted a notification and hoped the channel would sound it.
/// That fails in the one moment it matters: a channel's sound is frozen when
/// the channel is created, foreground notifications are often silenced by the
/// system, and on the web there is no channel at all. Picking a call to prayer
/// you have never heard is not a choice — so the preview plays the file itself.
///
/// `just_audio_background` is initialized for Quran playback, so every source
/// here carries a [MediaItem] or the plugin throws and the screen used to
/// pretend the file belonged to the OS.
///
/// It runs on [AppAudio.player], the app's only player. It used to hold one of
/// its own, and since the background plugin supports exactly one, previewing an
/// adhan could take the notification hostage and leave the Quran silent.
class AdhanPreviewPlayer {
  AdhanPreviewPlayer._();

  static AudioPlayer get _player => AppAudio.player;
  static final ValueNotifier<String?> playing = ValueNotifier(null);
  static StreamSubscription<PlayerState>? _completionSub;

  static String? get playingId => playing.value;

  /// Bundled recordings, as Flutter assets. They are the same files Android
  /// notification channels use from `res/raw`, kept in both places because a
  /// raw resource is not reachable from Dart.
  static const Map<String, String> assets = {
    'rifat': 'assets/audio/adhan_rifat.mp3',
    'mustafa_ismail': 'assets/audio/adhan_mustafa_ismail.mp3',
    'fajr_abu_rahiq': 'assets/audio/adhan_fajr_abu_rahiq.mp3',
    'nasraldeen_tobar': 'assets/audio/adhan_nasraldeen_tobar.mp3',
    'nasraldeen_tobar_fajr': 'assets/audio/adhan_nasraldeen_tobar_fajr.mp3',
  };

  static Stream<PlayerState> get stateStream => _player.playerStateStream;

  /// Start [selection], or stop it if it is the one already playing.
  static Future<AdhanPreviewResult> toggle(
    AdhanSoundSelection selection,
  ) async {
    if (playing.value == selection.id) {
      await stop();
      return AdhanPreviewResult.stopped;
    }

    final source = _sourceFor(selection);
    if (source == null) {
      return AdhanPreviewResult.unavailable;
    }

    // Taken openly, so whatever was playing lets go and keeps its place —
    // a Taraweeh night paused for a preview must not have the adhan's few
    // seconds written down as where it was.
    AppAudio.claim(AudioOwner.adhanPreview);
    try {
      await _player.stop();
      await _player.setAudioSource(_audioSource(selection, source));
      playing.value = selection.id;
      _listenForCompletion();
      await _player.play();
      return AdhanPreviewResult.started;
    } catch (e, stack) {
      AppLogger.error('Could not preview the adhan', e, stack);
      playing.value = null;
      AppAudio.release(AudioOwner.adhanPreview);
      return AdhanPreviewResult.failed;
    }
  }

  static Future<void> stop() async {
    playing.value = null;
    if (AppAudio.owner != AudioOwner.adhanPreview) {
      // Someone else has the player now; theirs is not ours to stop.
      return;
    }
    await _player.stop();
    AppAudio.release(AudioOwner.adhanPreview);
  }

  static void _listenForCompletion() {
    _completionSub?.cancel();
    _completionSub = _player.playerStateStream.listen((state) {
      if (AppAudio.owner != AudioOwner.adhanPreview) {
        // Taken over: the preview is no longer what the player is playing.
        playing.value = null;
        return;
      }
      if (state.processingState == ProcessingState.completed) {
        playing.value = null;
        AppAudio.release(AudioOwner.adhanPreview);
      }
    });
  }

  static AudioSource _audioSource(
    AdhanSoundSelection selection,
    String source,
  ) {
    final tag = MediaItem(
      id: 'adhan_preview_${selection.id}',
      album: 'Adhan',
      title: selection.title ?? selection.id,
      artist: 'فجر المسلم',
    );
    if (source.startsWith('assets/')) {
      return AudioSource.asset(source, tag: tag);
    }
    return AudioSource.uri(Uri.parse(source), tag: tag);
  }

  /// Where the audio for a selection lives, or null if it cannot be played.
  static String? _sourceFor(AdhanSoundSelection selection) {
    if (selection.uri != null && selection.uri!.isNotEmpty) {
      return selection.uri;
    }
    return assets[selection.id];
  }
}
