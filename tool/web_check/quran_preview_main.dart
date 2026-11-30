// UNCOMMITTED Quran-area harness: the real app, with a fake playing surah, that
// pushes the page named by ?p=<name> a few seconds after launch.
//   ?p=reader&s=18&v=10   ?p=quran  ?p=bookmarks  ?p=notes  ?p=stats
//   ?p=downloads  ?p=playlists  ?p=player  ?p=studio
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_app/core/services/app_audio.dart';
import 'package:islamic_app/core/services/app_services.dart';
import 'package:islamic_app/core/services/notification_router.dart';
import 'package:islamic_app/features/quran/presentation/pages/ayah_video_studio_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/bookmarks_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/downloads_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/notes_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/now_playing_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/playlists_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/reading_stats_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/surah_audio_provider.dart';
import 'package:islamic_app/main.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class _FakeSurah extends SurahAudioController {
  @override
  SurahPlaybackState build() => SurahPlaybackState(
    surahNumber: 18,
    playing: true,
    sleepTimerEndsAt: Uri.base.queryParameters['sleep'] != null
        ? DateTime.now().add(const Duration(minutes: 20))
        : null,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  await AppServices.initialize();
  await initializeThemeProvider();
  AppAudio.claim(AudioOwner.surah);
  runApp(
    ProviderScope(
      overrides: [surahAudioProvider.overrideWith(_FakeSurah.new)],
      child: const IslamicApp(),
    ),
  );
  final q = Uri.base.queryParameters;
  final which = q['p'];
  if (which != null) {
    Timer(const Duration(seconds: 7), () {
      final page = switch (which) {
        'reader' => SurahReaderPage(
          surahNumber: int.tryParse(q['s'] ?? '') ?? 18,
          initialVerse: int.tryParse(q['v'] ?? ''),
        ),
        'juz' => SurahReaderPage(juzNumber: int.tryParse(q['s'] ?? '') ?? 30),
        'bookmarks' => const BookmarksPage(),
        'notes' => const NotesPage(),
        'stats' => const ReadingStatsPage(),
        'downloads' => const DownloadsPage(),
        'playlists' => const PlaylistsPage(),
        'player' => const NowPlayingPage(),
        'studio' => const AyahVideoStudioPage(surahNumber: 1, fromVerse: 1, toVerse: 3),
        _ => const SizedBox.shrink(),
      };
      appNavigatorKey.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => page),
      );
    });
  }
}
