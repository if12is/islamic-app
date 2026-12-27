import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter/gestures.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show LiquidGlassWidgets;
import 'core/localization/app_localizations.dart';
import 'core/services/app_services.dart';
import 'core/services/crash_reporting.dart';
import 'core/services/notification_router.dart';
import 'core/services/notification_scheduler.dart';
import 'core/services/delivery_check.dart';
import 'core/services/notification_service.dart';
import 'core/services/seasonal_theme.dart';
import 'core/theme/design_tokens.dart';
import 'core/theme/slow_phone_glass.dart';
import 'core/widgets/ambient_clock.dart';
import 'core/widgets/app_glass_scope.dart';
import 'core/widgets/seasonal_decor.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/app_logger.dart';
import 'features/quran/data/services/reciter_catalogue.dart';
import 'features/quran/presentation/providers/reader_settings_provider.dart';
import 'features/onboarding/presentation/pages/splash_screen.dart';
import 'shared/providers/app_providers.dart';
import 'shared/providers/app_text_scale_provider.dart';
import 'shared/providers/display_font_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _bootstrap();
  await SlowPhoneGlass.load().timeout(
    const Duration(seconds: 2),
    onTimeout: () {},
  );
  runApp(const ProviderScope(child: IslamicApp()));
}

/// Start the UI even if a plugin hangs. A native splash freeze is worse than
/// a missing notification channel on first launch.
Future<void> _bootstrap() async {
  // Not awaited: a launch never waits for crash reporting.
  unawaited(CrashReporting.instance.start());

  // Surface a duplicate key between an extra strings file and the base
  // dictionary right at launch (debug), not on whichever screen needs it first.
  AppLocalizations.ensureMerged();

  // Liquid Glass: preload the shader programs so the first glass surface does
  // not flash a placeholder frame. A failure just means plainer glass.
  try {
    await LiquidGlassWidgets.initialize();
  } catch (e, stack) {
    AppLogger.error('Glass shader preload failed', e, stack);
  }

  try {
    await AppServices.initialize();
  } catch (e, stack) {
    AppLogger.error('App services failed to initialize', e, stack);
  }

  if (!kIsWeb) {
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.islamicapp.islamic_app.audio',
        androidNotificationChannelName: 'تشغيل القرآن',
        androidNotificationChannelDescription: 'التلاوة من الجزيرة وشاشة القفل',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
        androidNotificationIcon: 'drawable/ic_stat_fajr',
        androidShowNotificationBadge: true,
        notificationColor: AppTokens.notificationTint,
        preloadArtwork: true,
        artDownscaleWidth: 256,
        artDownscaleHeight: 256,
      ).timeout(const Duration(seconds: 20));
    } catch (e, stack) {
      AppLogger.error('Background audio init failed', e, stack);
    }
  }

  try {
    await initializeThemeProvider();
  } catch (e, stack) {
    AppLogger.error('Preferences init failed', e, stack);
  }

  // Before the scheduler, which writes the ayah of the day into a
  // notification and would otherwise write it in Hafs for a reader of Warsh
  // or Qalun on every cold start.
  publishStoredEdition();

  unawaited(runStartupSync());
  unawaited(_prepareNotifications());
  unawaited(NotificationService.handleLaunchPayload());
  // Teach the audio URL builder about every reciter before anything asks it
  // for one. Cached after the first run, so this is usually a disk read.
  unawaited(ReciterCatalogue.load());
}

/// Permissions first, then the week's alarms. Exact-alarm and lock-screen
/// prompts are skipped once the system already allows them. Battery and
/// autostart are asked once: repeating those screens on every launch trains
/// people to dismiss them.
Future<void> _prepareNotifications() async {
  try {
    await NotificationService.prepareForBackgroundDelivery();
  } catch (e, stack) {
    AppLogger.error('Notification permission request failed', e, stack);
  }

  await NotificationScheduler.refresh();

  try {
    if (appPreferences.getBool('delivery_vendor_prompted') == true) {
      return;
    }
    await appPreferences.setBool('delivery_vendor_prompted', true);
    final report = await DeliveryCheck.run();
    final batteryRestricted = report.conditions.any(
      (condition) => condition.id == 'battery' && condition.ok != true,
    );
    await NotificationService.requestFullScreenIntentPermission();
    if (batteryRestricted) {
      await DeliveryCheck.requestBatteryExemption();
    }
    if (report.vendorRestricts) {
      await DeliveryCheck.openAutostartSettings();
    }
  } catch (e, stack) {
    AppLogger.error('Background delivery setup failed', e, stack);
  }
}

/// Main application widget.
///
/// This is the root of the entire application tree.
/// It sets up:
/// - Material 3 design
/// - RTL support for Arabic
/// - Light and dark themes
/// - Provider scope for Riverpod
class IslamicApp extends ConsumerWidget {
  const IslamicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the theme mode - will rebuild when theme changes
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final seasonState = ref.watch(seasonalStateProvider);
    final seasonSettings = ref.watch(seasonalSettingsProvider);
    final season = seasonState.event;
    // Read here so the theme below is built with the chosen title face.
    ref.watch(displayFontProvider);

    // A season repaints the ground, the surfaces and the accent (night-indigo
    // for Ramadan, mint for Fitr, brown-black for Adha); the green identity
    // stays put so the app never becomes unfamiliar.
    final lightTokens = SeasonalTheme.dress(AppTokens.light, season);
    final darkTokens = SeasonalTheme.dress(AppTokens.dark, season);

    return MaterialApp(
      // App metadata
      onGenerateTitle: (context) => context.tr('app_title'),
      debugShowCheckedModeBanner: false,

      /// Lets notification taps open a screen without a BuildContext.
      navigatorKey: appNavigatorKey,

      // ========================
      // Theme Configuration
      // ========================
      theme: AppTheme.from(lightTokens),
      darkTheme: AppTheme.from(darkTokens),
      themeMode: themeMode,

      // ========================
      // Localization & RTL Support
      // ========================
      localizationsDelegates: const [
        /// Provides localized strings for Material widgets like buttons, dialogs, etc.
        GlobalMaterialLocalizations.delegate,

        /// Provides localized text directions (LTR/RTL)
        GlobalWidgetsLocalizations.delegate,

        /// Provides localized strings for Cupertino (iOS-style) widgets
        GlobalCupertinoLocalizations.delegate,
      ],

      /// Supported locales for the app
      supportedLocales: const [
        /// Arabic - RTL language
        Locale('ar', ''),

        /// English - LTR language
        Locale('en', ''),
      ],

      /// Locale is user-selectable and persisted via Riverpod/SharedPreferences.
      locale: locale,

      // ========================
      // Home Screen
      // ========================
      home: const SplashScreen(),

      /// Once the first screen is up, open whatever a notification asked for.
      builder: (context, child) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          NotificationRouter.flushPending();
        });
        // One place tells the whole tree which season it is; every scaffold
        // and the nav bar pick their decoration up from here. And one place
        // tells it how large to set its own text, so the choice reaches the
        // screens that never had a size control of their own.
        //
        // The glass scope sits innermost-but-one: it needs Theme and
        // MediaQuery (so it lives in the builder), and it must wrap the
        // Navigator so dialogs, sheets and menus pick the glass theme up too.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.systemOverlay(
            dark: context.tokens.isDark,
            ground: context.tokens.ground,
          ),
          child: AppTextScaleScope(
            child: AppGlassScope(
              lightTokens: lightTokens,
              darkTokens: darkTokens,
              child: SeasonalDecorScope(
                state: seasonState,
                animate: seasonSettings.animate,
                intensity: seasonSettings.intensity,
                child: AmbientScrollGate(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
      },

      // ========================
      // Global Settings
      // ========================

      /// Enable scrollbar visibilty by default
      scrollBehavior: const ScrollBehavior(),
    );
  }
}

/// Scroll behavior configuration.
///
/// Customizes scrolling behavior across platforms.
class ScrollBehavior extends MaterialScrollBehavior {
  const ScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };
}
