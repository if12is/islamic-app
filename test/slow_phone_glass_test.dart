import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/theme/glass_settings.dart';
import 'package:islamic_app/core/theme/slow_phone_glass.dart';
import 'package:islamic_app/core/widgets/app_controls.dart';
import 'package:islamic_app/core/widgets/glass_style_settings_section.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/utils/glass_quality_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

FrameTiming _frame(int rasterMs) => FrameTiming(
  vsyncStart: 0,
  buildStart: 0,
  buildFinish: 1000,
  rasterStart: 1000,
  rasterFinish: 1000 + rasterMs * 1000,
  rasterFinishWallTime: 1000 + rasterMs * 1000,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SlowPhoneGlass.lightened.value = false;
    GlassQualityAdapter.clearSessionCache();
    GlassQualityAdapter.resetMeasurementHoldsForTesting();
    GlassQualityAdapter.skipStaticProbeForTesting = true;
  });

  test('lightens standard and auto, never premium or solid', () {
    GlassAdaptiveScopeConfig? config(
      GlassQualityMode quality, {
      bool reduceTransparency = false,
      bool slow = false,
    }) => SlowPhoneGlass.configFor(
      GlassSettings(quality: quality, reduceTransparency: reduceTransparency),
      slow: slow,
    );

    expect(
      config(GlassQualityMode.standard)!.maxQuality,
      GlassQuality.standard,
    );
    expect(config(GlassQualityMode.auto)!.maxQuality, GlassQuality.premium);
    expect(config(GlassQualityMode.premium), isNull);
    expect(config(GlassQualityMode.solid), isNull);
    expect(config(GlassQualityMode.standard, reduceTransparency: true), isNull);

    expect(config(GlassQualityMode.standard)!.initialQuality, isNull);
    expect(config(GlassQualityMode.standard)!.allowStepUp, isFalse);
    expect(
      config(GlassQualityMode.standard, slow: true)!.initialQuality,
      GlassQuality.minimal,
    );
  });

  test('remembers a verdict for one version and for a week', () {
    final at = DateTime(2026, 12, 27, 12);
    final stored = SlowPhoneGlass.stamp('22', at);
    bool remembered(String? value, {String version = '22', Duration? later}) =>
        SlowPhoneGlass.remembered(
          value,
          version: version,
          now: at.add(later ?? const Duration(hours: 1)),
        );

    expect(remembered(stored), isTrue);
    expect(remembered(stored, later: const Duration(days: 6)), isTrue);
    expect(remembered(stored, later: const Duration(days: 7)), isFalse);
    expect(remembered(stored, later: const Duration(days: -1)), isFalse);
    expect(remembered(stored, version: '23'), isFalse);
    expect(remembered(null), isFalse);
    expect(remembered('nonsense'), isFalse);
  });

  test('keeps a second verdict for as long as the version', () {
    final at = DateTime(2026, 12, 27, 12);
    final first = SlowPhoneGlass.stamp('22', at);
    final second = SlowPhoneGlass.stamp(
      '22',
      at.add(const Duration(days: 8)),
      previous: first,
    );
    bool remembered(String version) => SlowPhoneGlass.remembered(
      second,
      version: version,
      now: at.add(const Duration(days: 90)),
    );

    expect(remembered('22'), isTrue);
    expect(remembered('23'), isFalse);
    expect(
      SlowPhoneGlass.stamp('23', at, previous: first),
      SlowPhoneGlass.stamp('23', at),
    );
  });

  test(
    'the switch off keeps the chosen glass and forgets the verdict',
    () async {
      SharedPreferences.setMockInitialValues({
        SlowPhoneGlass.prefsKey: SlowPhoneGlass.stamp('22', DateTime.now()),
      });
      addTearDown(() => SlowPhoneGlass.allowed.value = true);
      SlowPhoneGlass.lightened.value = true;

      await SlowPhoneGlass.setAllowed(false);

      final prefs = await SharedPreferences.getInstance();
      expect(SlowPhoneGlass.lightened.value, isFalse);
      expect(prefs.getString(SlowPhoneGlass.prefsKey), isNull);
      expect(prefs.getBool(SlowPhoneGlass.allowedKey), isFalse);
      expect(
        SlowPhoneGlass.configFor(const GlassSettings(), slow: false),
        isNull,
      );
    },
  );

  test('keeps a measured step down, not a restored or repeated one', () async {
    Future<String?> after(
      GlassQuality from,
      GlassQualityChangeReason reason,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await SlowPhoneGlass.record(
        GlassAdaptiveDiagnostic(
          from: from,
          to: GlassQuality.minimal,
          reason: reason,
          phase: AdaptivePhase.runtime,
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(SlowPhoneGlass.prefsKey);
    }

    expect(
      await after(
        GlassQuality.standard,
        GlassQualityChangeReason.warmupComplete,
      ),
      isNotNull,
    );
    expect(
      await after(
        GlassQuality.standard,
        GlassQualityChangeReason.restoredFromCache,
      ),
      isNull,
    );
    expect(
      await after(
        GlassQuality.minimal,
        GlassQualityChangeReason.warmupComplete,
      ),
      isNull,
    );
  });

  GlassQualityAdapter adapter(List<GlassQuality> changes) {
    final config =
        SlowPhoneGlass.configFor(const GlassSettings(), slow: false)!;
    return GlassQualityAdapter(
      minQuality: config.minQuality,
      maxQuality: config.maxQuality,
      targetFrameMs: config.targetFrameMs,
      allowStepUp: config.allowStepUp,
      onQualityChanged: (_, to) => changes.add(to),
    )..start();
  }

  void feed(GlassQualityAdapter adapter, int rasterMs, int frames) {
    for (var i = 0; i < frames; i++) {
      adapter.simulateFrameTimings([_frame(rasterMs)]);
    }
  }

  test('steps down on slow frames and never back up', () {
    final changes = <GlassQuality>[];
    final measuring = adapter(changes);
    feed(measuring, 45, 100);
    feed(measuring, 4, 3000);
    measuring.reset();
    feed(measuring, 4, 3000);
    measuring.stop();

    expect(changes, [GlassQuality.minimal]);
  });

  test('leaves a phone holding 60 frames a second alone', () {
    final changes = <GlassQuality>[];
    final measuring = adapter(changes);
    feed(measuring, 16, 3000);
    measuring.stop();

    expect(changes, isEmpty);
  });

  test('counts nothing while a measurement is held', () {
    final changes = <GlassQuality>[];
    final measuring = adapter(changes);
    final hold = GlassAdaptiveScope.holdMeasurement();
    feed(measuring, 200, 500);
    hold.release();
    measuring.stop();

    expect(changes, isEmpty);
  });

  testWidgets('the settings show what was done and let it be undone', (
    tester,
  ) async {
    SlowPhoneGlass.supportedOverride = true;
    SlowPhoneGlass.lightened.value = true;
    addTearDown(() {
      SlowPhoneGlass.supportedOverride = null;
      SlowPhoneGlass.allowed.value = true;
      SlowPhoneGlass.lightened.value = false;
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          home: const Scaffold(
            body: SingleChildScrollView(child: GlassStyleSettingsSection()),
          ),
        ),
      ),
    );
    final note = find.textContaining('Lightened automatically');
    expect(note, findsOneWidget);

    final toggle = find.byWidgetPredicate(
      (widget) =>
          widget is AppSwitch &&
          widget.semanticLabel == 'Lighten the glass on a slow phone',
    );
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(SlowPhoneGlass.allowed.value, isFalse);
    expect(note, findsNothing);
  });
}
