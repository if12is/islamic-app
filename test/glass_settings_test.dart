import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/services/backup_service.dart';
import 'package:islamic_app/core/theme/app_glass_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/theme/glass_settings.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/shared/providers/glass_settings_provider.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassQuality, GlassStyle;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  group('GlassSettings', () {
    test('defaults are auto / ios27 / 1.0 / transparent', () {
      const settings = GlassSettings();
      expect(settings.quality, GlassQualityMode.standard);
      expect(settings.style, GlassStyleMode.ios27);
      expect(settings.intensity, 1.0);
      expect(settings.reduceTransparency, isFalse);
      expect(settings.isSolid, isFalse);
    });

    test('solid mode and reduce-transparency both mean opaque', () {
      expect(
        const GlassSettings(quality: GlassQualityMode.solid).isSolid,
        isTrue,
      );
      expect(const GlassSettings(reduceTransparency: true).isSolid, isTrue);
    });

    test('intensity is clamped to 0.6 .. 1.4', () {
      expect(const GlassSettings().copyWith(intensity: 9).intensity, 1.4);
      expect(const GlassSettings().copyWith(intensity: 0).intensity, 0.6);
      expect(
        const GlassSettings().copyWith(intensity: double.nan).intensity,
        1.0,
      );
    });

    test('writes and reads back every field under glass_ keys', () async {
      final prefs = await SharedPreferences.getInstance();
      const stored = GlassSettings(
        quality: GlassQualityMode.standard,
        style: GlassStyleMode.ios26,
        intensity: 1.25,
        reduceTransparency: true,
      );
      await stored.write(prefs);

      expect(GlassSettings.allKeys, everyElement(startsWith('glass_')));
      expect(prefs.getKeys(), containsAll(GlassSettings.allKeys));
      expect(GlassSettings.read(prefs), stored);
    });

    test('unknown or malformed stored values fall back to defaults', () async {
      SharedPreferences.setMockInitialValues({
        GlassSettings.qualityKey: 'ultra-hd',
        GlassSettings.styleKey: 7,
        GlassSettings.intensityKey: 'loud',
        GlassSettings.reduceTransparencyKey: 'yes',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(GlassSettings.read(prefs), const GlassSettings());
    });
  });

  group('glassSettingsProvider', () {
    test('starts from what is stored', () async {
      SharedPreferences.setMockInitialValues({
        GlassSettings.defaultsVersionKey: true,
        GlassSettings.qualityKey: 'premium',
        GlassSettings.intensityKey: 0.8,
      });
      await initializeThemeProvider();

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final settings = container.read(glassSettingsProvider);
      expect(settings.quality, GlassQualityMode.premium);
      expect(settings.intensity, 0.8);
    });

    test(
      'the first start resets an old choice to the current defaults',
      () async {
        SharedPreferences.setMockInitialValues({
          GlassSettings.qualityKey: 'premium',
          GlassSettings.styleKey: 'ios26',
          GlassSettings.intensityKey: 0.7,
          GlassSettings.reduceTransparencyKey: true,
        });
        await initializeThemeProvider();

        final container = ProviderContainer();
        addTearDown(container.dispose);

        final settings = container.read(glassSettingsProvider);
        expect(settings.quality, GlassQualityMode.standard);
        expect(settings.style, GlassStyleMode.ios27);
        expect(settings.intensity, 1.0);
        expect(settings.reduceTransparency, isFalse);
      },
    );

    test('changes persist and notify', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final seen = <GlassSettings>[];
      container.listen(glassSettingsProvider, (_, next) => seen.add(next));

      final notifier = container.read(glassSettingsProvider.notifier);
      await notifier.setQuality(GlassQualityMode.solid);
      await notifier.setStyle(GlassStyleMode.ios26);
      await notifier.setIntensity(1.3);
      await notifier.setReduceTransparency(true);

      expect(seen, hasLength(4));
      final prefs = await SharedPreferences.getInstance();
      expect(GlassSettings.read(prefs), seen.last);
      expect(prefs.getString('glass_quality'), 'solid');
      expect(prefs.getString('glass_style'), 'ios26');
      expect(prefs.getDouble('glass_intensity'), 1.3);
      expect(prefs.getBool('glass_reduce_transparency'), isTrue);

      await notifier.reset();
      expect(container.read(glassSettingsProvider), const GlassSettings());
    });
  });

  group('AppGlassTheme', () {
    GlassQuality? qualityOf(GlassSettings s) =>
        AppGlassTheme.build(
          light: AppTokens.light,
          dark: AppTokens.dark,
          settings: s,
        ).light.quality;

    test('auto leaves the quality to the package', () {
      expect(
        qualityOf(const GlassSettings(quality: GlassQualityMode.auto)),
        isNull,
      );
    });

    test('premium and standard pin the tier', () {
      expect(
        qualityOf(const GlassSettings(quality: GlassQualityMode.premium)),
        GlassQuality.premium,
      );
      expect(
        qualityOf(const GlassSettings(quality: GlassQualityMode.standard)),
        GlassQuality.standard,
      );
    });

    test('solid and reduce-transparency use the shader-free tier', () {
      expect(
        qualityOf(const GlassSettings(quality: GlassQualityMode.solid)),
        GlassQuality.minimal,
      );
      expect(
        qualityOf(const GlassSettings(reduceTransparency: true)),
        GlassQuality.minimal,
      );
    });

    test('style maps to the package style', () {
      GlassStyle styleOf(GlassStyleMode mode) =>
          AppGlassTheme.build(
            light: AppTokens.light,
            dark: AppTokens.dark,
            settings: GlassSettings(style: mode),
          ).style;
      expect(styleOf(GlassStyleMode.ios27), GlassStyle.ios27);
      expect(styleOf(GlassStyleMode.ios26), GlassStyle.ios26);
    });

    test('intensity changes the tint and the frost', () {
      final soft = AppGlassTheme.build(
        light: AppTokens.light,
        dark: AppTokens.dark,
        settings: const GlassSettings(intensity: 0.6),
      );
      final strong = AppGlassTheme.build(
        light: AppTokens.light,
        dark: AppTokens.dark,
        settings: const GlassSettings(intensity: 1.4),
      );
      expect(
        strong.light.settings!.glassColor!.a,
        greaterThan(soft.light.settings!.glassColor!.a),
      );
      expect(
        strong.dark.settings!.frost!,
        greaterThan(soft.dark.settings!.frost!),
      );
    });

    test('the tint is derived from the tokens, not a literal', () {
      final theme = AppGlassTheme.build(
        light: AppTokens.light,
        dark: AppTokens.dark,
        settings: const GlassSettings(),
      );
      final tint = theme.light.settings!.glassColor!;
      expect(tint.r, closeTo(AppTokens.light.surface.r, 0.001));
      expect(tint.g, closeTo(AppTokens.light.surface.g, 0.001));
    });
  });

  group('BackupService', () {
    test('carries the glass_ preferences', () async {
      final hiveDir = await Directory.systemTemp.createTemp('glass_backup');
      Hive.init(hiveDir.path);
      addTearDown(() async {
        await Hive.close();
        if (await hiveDir.exists()) {
          await hiveDir.delete(recursive: true);
        }
      });

      final prefs = await SharedPreferences.getInstance();
      await const GlassSettings(
        quality: GlassQualityMode.solid,
        intensity: 0.7,
      ).write(prefs);

      final payload = await BackupService.buildPayload();
      final settings = payload['settings'] as Map<String, dynamic>;
      for (final key in GlassSettings.allKeys) {
        expect(settings.containsKey(key), isTrue, reason: key);
      }
      expect(settings['glass_quality'], 'solid');
    });
  });
}
