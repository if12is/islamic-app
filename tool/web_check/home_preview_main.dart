// UNCOMMITTED harness: the real app with the network-only verse faked, so the
// dashboard's data state can be screenshotted offline.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_app/core/services/app_services.dart';
import 'package:islamic_app/features/home/presentation/providers/ayah_provider.dart';
import 'package:islamic_app/main.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  await AppServices.initialize();
  await initializeThemeProvider();
  final failAyah = Uri.base.queryParameters['ayah'] == 'error';
  runApp(
    ProviderScope(
      overrides: [
        dailyAyahProvider.overrideWith((ref) async {
          ref.watch(dailyAyahIndexProvider);
          if (failAyah) {
            throw Exception('offline');
          }
          await Future<void>.delayed(const Duration(milliseconds: 600));
          return {
            'number': 1,
            'text':
                'إِنَّ مَعَ الْعُسْرِ يُسْرًا ۝ فَإِذَا فَرَغْتَ فَانصَبْ',
            'numberInSurah': 5,
            'surah': {'name': 'سُورَةُ الشرح', 'englishName': 'Ash-Sharh'},
          };
        }),
      ],
      child: const IslamicApp(),
    ),
  );
}
