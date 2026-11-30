import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/theme/glass_settings.dart';
import 'package:islamic_app/core/widgets/app_buttons.dart';
import 'package:islamic_app/core/widgets/app_cards.dart';
import 'package:islamic_app/core/widgets/app_controls.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/app_overlays.dart';
import 'package:islamic_app/core/widgets/app_scaffold.dart';
import 'package:islamic_app/core/widgets/app_section.dart';
import 'package:islamic_app/core/widgets/glass_container.dart';
import 'package:islamic_app/core/widgets/glass_style_settings_section.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/shared/providers/glass_settings_provider.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassLargeTitleController;
import 'package:shared_preferences/shared_preferences.dart';

/// The shared Liquid Glass widgets, mounted the way the app mounts them
/// (`AppGlassScope` inside the `MaterialApp`), at the sizes and directions the
/// app really runs in. Nothing may overflow, and the controls must still do
/// their jobs — a glass tab bar is no use if it eats the tap.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  Widget app(
    Widget home, {
    bool dark = false,
    TextDirection direction = TextDirection.rtl,
    ProviderContainer? container,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    final child = MaterialApp(
      theme: AppTheme.from(light),
      darkTheme: AppTheme.from(night),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(direction == TextDirection.rtl ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder:
          (context, child) => AppGlassScope(
            lightTokens: light,
            darkTokens: night,
            child: child!,
          ),
      home: Directionality(textDirection: direction, child: home),
    );
    return container == null
        ? ProviderScope(child: child)
        : UncontrolledProviderScope(container: container, child: child);
  }

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget catalogue(BuildContext context) {
    return ListView(
      padding: AppScaffold.scrollPaddingOf(context),
      children: [
        for (var i = 0; i < 3; i++) AppCard(child: Text('بطاقة ${i + 1}')),
        const SizedBox(height: AppSpacing.md),
        AppGlassButton(
          label: 'تشغيل',
          icon: Icons.play_arrow,
          onPressed: () {},
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            AppIconButton(icon: Icons.add, onPressed: () {}, tooltip: 'add'),
            AppIconButton(icon: Icons.add, flat: true, onPressed: () {}),
            AppIconButton(icon: Icons.add, badge: '3', onPressed: () {}),
          ],
        ),
        PillSelector<int>(
          value: 0,
          onChanged: (_) {},
          options: const [
            PillOption(value: 0, label: 'السور'),
            PillOption(value: 1, label: 'الأجزاء'),
            PillOption(value: 2, label: 'الأحزاب'),
            PillOption(value: 3, label: 'الصفحات'),
            PillOption(value: 4, label: 'السجدات'),
          ],
        ),
        AppSettingsSection(
          header: 'عام',
          footer: 'ملاحظة',
          children: [
            AppSwitchTile(
              title: 'تنبيهات الصلاة بصوت الأذان الطويل جداً جداً',
              subtitle: 'وصف طويل يلتف على أكثر من سطر ليختبر التخطيط',
              value: true,
              onChanged: (_) {},
            ),
            AppListTile(title: 'اللغة', subtitle: 'العربية', chevron: true),
          ],
        ),
        AppSlider(value: 0.5, onChanged: (_) {}),
        const AppProgress.linear(value: 0.4),
        AppChip(label: 'مكية', selected: true, onChanged: (_) {}),
        GlassSearchField(
          controller: TextEditingController(),
          hintText: 'ابحث',
          onVoiceSearch: () {},
        ),
        const GlassStyleSettingsSection(),
      ],
    );
  }

  group('AppScaffold hosts the shared widgets without overflow', () {
    for (final width in [320.0, 390.0, 768.0]) {
      for (final dark in [false, true]) {
        for (final direction in TextDirection.values) {
          testWidgets(
            '${width.toInt()}px · ${dark ? 'dark' : 'light'} · ${direction.name}'
            ' · 1.3× text',
            (tester) async {
              viewport(tester, Size(width, 780));
              await tester.pumpWidget(
                app(
                  dark: dark,
                  direction: direction,
                  MediaQuery(
                    data: const MediaQueryData(
                      textScaler: TextScaler.linear(1.3),
                    ),
                    child: AppScaffold(
                      title: 'settings',
                      showBack: true,
                      actions: [
                        AppIconButton(icon: Icons.add, onPressed: () {}),
                      ],
                      body: Builder(builder: catalogue),
                    ),
                  ),
                ),
              );
              await tester.pump(const Duration(milliseconds: 600));
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }

    testWidgets('a scroll-under header clears its content', (tester) async {
      viewport(tester, const Size(390, 780));
      late double topPadding;
      await tester.pumpWidget(
        app(
          AppScaffold(
            title: 'home',
            scrollUnderBar: true,
            body: Builder(
              builder: (context) {
                topPadding = AppScaffold.scrollPaddingOf(context).top;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        topPadding,
        greaterThanOrEqualTo(AppGlassBar.toolbarHeight),
        reason: 'content must start below the glass header',
      );
    });
  });

  group('the collapsing large title', () {
    testWidgets('collapses into the bar as the page scrolls', (tester) async {
      viewport(tester, const Size(390, 780));
      final controller = GlassLargeTitleController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        app(
          AppScaffold(
            title: 'quran',
            largeTitleController: controller,
            scrollUnderBar: true,
            body: Builder(
              builder:
                  (context) => CustomScrollView(
                    controller: controller.scrollController,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.only(
                          top: AppScaffold.scrollPaddingOf(context).top,
                        ),
                        sliver: AppLargeTitle(
                          text: 'القرآن',
                          controller: controller,
                        ),
                      ),
                      SliverList.builder(
                        itemCount: 40,
                        itemBuilder:
                            (_, i) => SizedBox(height: 80, child: Text('$i')),
                      ),
                    ],
                  ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.collapseProgress, 0);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.collapseProgress, greaterThan(0.9));
      expect(tester.takeException(), isNull);
    });
  });

  group('controls still work', () {
    testWidgets('AppGlassButton fires, and is inert when disabled', (
      tester,
    ) async {
      viewport(tester, const Size(390, 780));
      var taps = 0;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppGlassButton(label: 'نعم', onPressed: () => taps++),
                  const AppGlassButton(label: 'لا', onPressed: null),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('نعم'));
      await tester.tap(find.text('لا'));
      expect(taps, 1);
    });

    testWidgets(
      'PillSelector picks the option that was tapped (RTL, scrolling)',
      (tester) async {
        viewport(tester, const Size(360, 780));
        var value = 0;
        await tester.pumpWidget(
          app(
            Scaffold(
              body: StatefulBuilder(
                builder:
                    (context, setState) => Padding(
                      padding: const EdgeInsets.all(AppSpacing.page),
                      child: PillSelector<int>(
                        value: value,
                        onChanged: (v) => setState(() => value = v),
                        options: const [
                          PillOption(value: 0, label: 'السور'),
                          PillOption(value: 1, label: 'الأجزاء'),
                          PillOption(value: 2, label: 'الأحزاب'),
                          PillOption(value: 3, label: 'الصفحات'),
                          PillOption(value: 4, label: 'السجدات'),
                        ],
                      ),
                    ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('الأجزاء').first);
        await tester.pump(const Duration(milliseconds: 600));
        expect(value, 1, reason: 'the tap must land on the option under it');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('AppSwitchTile toggles from the whole row', (tester) async {
      viewport(tester, const Size(390, 780));
      var on = false;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: StatefulBuilder(
              builder:
                  (context, setState) => AppSettingsSection(
                    children: [
                      AppSwitchTile(
                        title: 'إشعارات',
                        value: on,
                        onChanged: (v) => setState(() => on = v),
                      ),
                    ],
                  ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('إشعارات'));
      await tester.pump();
      expect(on, isTrue);
    });
  });

  group('overlays', () {
    testWidgets('AppDialog.confirm resolves true, false, and on dismiss', (
      tester,
    ) async {
      viewport(tester, const Size(390, 780));
      bool? result;
      late BuildContext captured;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      Future<void> open() async {
        result = null;
        unawaited(
          AppDialog.confirm(
            context: captured,
            title: 'حذف',
            message: 'هل أنت متأكد؟',
            confirmLabel: 'احذف',
            cancelLabel: 'إلغاء',
            destructive: true,
          ).then((v) => result = v),
        );
        await tester.pump(const Duration(milliseconds: 500));
      }

      await open();
      expect(find.text('هل أنت متأكد؟'), findsOneWidget);
      await tester.tap(find.text('احذف'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(result, isTrue);

      await open();
      await tester.tap(find.text('إلغاء'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(result, isFalse);
    });

    testWidgets('AppSheet opens, shows its title and returns a value', (
      tester,
    ) async {
      viewport(tester, const Size(390, 780));
      String? picked;
      late BuildContext captured;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      unawaited(
        AppSheet.show<String>(
          context: captured,
          title: 'اختر',
          builder:
              (sheet) => AppListTile(
                title: 'الخيار الأول',
                onTap: () => Navigator.pop(sheet, 'first'),
              ),
        ).then((v) => picked = v),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('اختر'), findsOneWidget);
      await tester.tap(find.text('الخيار الأول'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(picked, 'first');
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppToast shows its message', (tester) async {
      viewport(tester, const Size(390, 780));
      late BuildContext captured;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      final dismiss = AppToast.show(
        captured,
        'تم النسخ',
        type: AppToastType.success,
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('تم النسخ'), findsOneWidget);
      dismiss();
      await tester.pump(const Duration(milliseconds: 500));
    });
  });

  group('GlassStyleSettingsSection drives the provider', () {
    testWidgets('choosing Solid and reducing transparency persist', (
      tester,
    ) async {
      viewport(tester, const Size(390, 1400));
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        app(
          container: container,
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(AppSpacing.page),
              children: const [GlassStyleSettingsSection()],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('مصمت').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        container.read(glassSettingsProvider).quality,
        GlassQualityMode.solid,
      );

      await tester.tap(find.text('تقليل الشفافية'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(container.read(glassSettingsProvider).reduceTransparency, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('glass_quality'), 'solid');
      expect(prefs.getBool('glass_reduce_transparency'), isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
