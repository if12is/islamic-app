// UNCOMMITTED visual-check harness for the Azkar pages: the real app, plus
// ?page=<name> pushes that page 7 s after launch.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_app/core/services/app_services.dart';
import 'package:islamic_app/core/services/azkar_data_service.dart';
import 'package:islamic_app/core/services/notification_router.dart';
import 'package:islamic_app/features/azkar/data/models/azkar_models.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/presentation/pages/all_azkar_categories_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_details_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_share_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/divine_names_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/dua_library_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/rizq_duas_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/ruqyah_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/salawat_page.dart';
import 'package:islamic_app/main.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Future<List<AzkarCategory>> _categories() async {
  final data = await AzkarDataService().loadAzkarData();
  final raw = data['categories'] as List? ?? [];
  return raw.map((c) {
    final list = c['azkar'] as List? ?? [];
    return AzkarCategory(
      id: c['id']?.toString() ?? '',
      nameAr: c['nameAr']?.toString() ?? '',
      nameEn: c['nameEn']?.toString() ?? '',
      azkar:
          list
              .map(
                (z) => ZekrItem(
                  id: (z['id'] as num?)?.toInt() ?? 0,
                  textAr: z['textAr']?.toString() ?? '',
                  textEn: z['textEn']?.toString() ?? '',
                  targetCount: (z['count'] as num?)?.toInt() ?? 1,
                  virtue: z['virtue']?.toString() ?? '',
                  reference: z['reference']?.toString() ?? '',
                ),
              )
              .toList(),
    );
  }).toList();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  await AppServices.initialize();
  await initializeThemeProvider();
  runApp(const ProviderScope(child: IslamicApp()));

  final page = Uri.base.queryParameters['page'];
  if (page == null) {
    return;
  }
  Timer(const Duration(seconds: 7), () async {
    final cats = await _categories();
    final morning = cats.firstWhere((c) => c.id == 'morning');
    final Widget? widget = switch (page) {
      'details' => AzkarDetailsPage(category: morning),
      'all' => AllAzkarCategoriesPage(categories: cats),
      'names' => const DivineNamesPage(),
      'dua' => DuaLibraryPage(categories: cats),
      'rizq' => const RizqDuasPage(),
      'ruqyah' => const RuqyahPage(),
      'salawat' => const SalawatPage(),
      'share' => const AzkarSharePage(period: AzkarSharePeriod.morning),
      _ => null,
    };
    if (widget != null) {
      appNavigatorKey.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => widget),
      );
    }
  });
}
