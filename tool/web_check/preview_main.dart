// A visual-check harness (NOT shipped): the real app, with a fake "audio is
// playing" state so the mini-player can be screenshotted without a network.
//
//   flutter build web --release --no-tree-shake-icons --no-web-resources-cdn \
//     -t tool/web_check/preview_main.dart --output build/web_preview
//
// Query parameters: ?gallery=1 opens the design gallery after launch.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_app/core/services/app_audio.dart';
import 'package:islamic_app/core/services/app_services.dart';
import 'package:islamic_app/core/services/notification_router.dart';
import 'package:islamic_app/features/quran/presentation/providers/surah_audio_provider.dart';
import 'package:islamic_app/features/settings/presentation/pages/design_gallery_page.dart';
import 'package:islamic_app/main.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class _FakeSurah extends SurahAudioController {
  @override
  SurahPlaybackState build() =>
      const SurahPlaybackState(surahNumber: 18, playing: true);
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
  if (Uri.base.queryParameters['gallery'] != null) {
    Timer(const Duration(seconds: 7), () {
      appNavigatorKey.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => const DesignGalleryPage()),
      );
    });
  }
}
