// UNCOMMITTED harness: opens one of the "settings & the rest" pages directly.
//   ?page=settings|storage|zakat|notif|gallery|seasonal|broadcasts|haramain
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_app/core/services/app_services.dart';
import 'package:islamic_app/core/services/notification_router.dart';
import 'package:islamic_app/core/models/adhan_sound.dart';
import 'package:islamic_app/features/broadcasts/data/recordings_catalogue.dart';
import 'package:islamic_app/features/broadcasts/domain/broadcast.dart';
import 'package:islamic_app/features/broadcasts/presentation/pages/broadcasts_page.dart';
import 'package:islamic_app/features/broadcasts/presentation/pages/live_tv_page.dart';
import 'package:islamic_app/features/broadcasts/presentation/pages/recording_collection_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/adhan_library_page.dart';
import 'package:islamic_app/features/haramain/presentation/pages/haramain_imams_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/design_gallery_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/notification_center_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/seasonal_preview_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/settings_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/storage_page.dart';
import 'package:islamic_app/features/settings/presentation/pages/zakat_page.dart';
import 'package:islamic_app/main.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  await AppServices.initialize();
  await initializeThemeProvider();
  runApp(const ProviderScope(child: IslamicApp()));
  final page = Uri.base.queryParameters['page'];
  if (page != null) {
    Timer(const Duration(seconds: 5), () {
      final Widget? w = switch (page) {
        'settings' => const SettingsPage(),
        'storage' => const StoragePage(),
        'zakat' => const ZakatPage(),
        'notif' => const NotificationCenterPage(),
        'gallery' => const DesignGalleryPage(),
        'seasonal' => const SeasonalPreviewPage(),
        'broadcasts' => const BroadcastsPage(),
        'haramain' => const HaramainImamsPage(),
        'adhan' => AdhanLibraryPage(
          current: const AdhanSoundSelection(id: 'x'),
          onSelected: (_) async {},
        ),
        'tv' => const LiveTvPage(
          channel: Broadcast(
            id: 'tv1',
            name: 'قناة القرآن الكريم',
            url: 'https://example.invalid/a.m3u8',
            kind: BroadcastKind.tv,
          ),
        ),
        'rec' => RecordingCollectionPage(
          collection: RecordingsCatalogue.collections.first,
        ),
        _ => null,
      };
      if (w != null) {
        appNavigatorKey.currentState?.push(
          MaterialPageRoute<void>(builder: (_) => w),
        );
      }
    });
  }
}
