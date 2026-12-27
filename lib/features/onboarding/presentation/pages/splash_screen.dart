import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../../core/services/seasonal_intro_service.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../home/presentation/pages/home_page.dart';
import '../widgets/splash_reveal.dart';
import 'onboarding_page.dart';
import 'seasonal_intro_screen.dart';

/// The first thing every launch shows, and the host of the home shell.
///
/// It opens on the logo over the brand backdrop. For a returning user the home
/// shell is built *underneath* from the first frame — so providers warm up
/// while the logo is on screen — and when the (optional) seasonal film is done
/// the logo pops and dissolves, the app is uncovered beneath it, and the glass
/// bar materializes last ([SplashTimeline]). That is a true reveal, not a route
/// replace: the shell never rebuilds.
///
/// A first launch still goes to onboarding, which later replaces this route.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: SplashTimeline.duration,
  );

  /// The bar stays hidden until the reveal has uncovered the page.
  final ValueNotifier<bool> _chromeVisible = ValueNotifier<bool>(false);

  /// Completes when nothing covers the shell any more; the shell waits on it
  /// before opening a notification's screen or the update prompt.
  final Completer<void> _gate = Completer<void>();

  late final bool _showOnboarding;
  bool _revealed = false;

  /// Start-up and the reveal are no evidence of how fast the phone is.
  final GlassMeasurementHold _hold = GlassAdaptiveScope.holdMeasurement();

  @override
  void initState() {
    super.initState();

    // Decided up front, so a returning user's shell can be built under the
    // splash instead of after it.
    var showOnboarding = true;
    try {
      showOnboarding =
          ref.read(firstLaunchProvider.notifier).shouldShowOnboarding;
    } catch (e, stack) {
      AppLogger.error('Could not read first-launch flag', e, stack);
    }
    _showOnboarding = showOnboarding;

    _reveal.addListener(_syncChrome);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_openNextScreen());
    });
  }

  @override
  void dispose() {
    _hold.release();
    _reveal.removeListener(_syncChrome);
    _reveal.dispose();
    _chromeVisible.dispose();
    if (!_gate.isCompleted) {
      _gate.complete();
    }
    super.dispose();
  }

  void _syncChrome() {
    if (!_chromeVisible.value && SplashTimeline.chromeVisible(_reveal.value)) {
      _chromeVisible.value = true;
    }
  }

  Future<void> _openNextScreen() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) {
      return;
    }

    // Ramadan and the Eids open with a short film — once a day, skippable.
    await _playSeasonalIntro();
    if (!mounted) {
      return;
    }

    if (_showOnboarding) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const OnboardingPage()),
      );
      return;
    }

    await _playReveal();
  }

  /// Pop the logo and uncover the shell.
  Future<void> _playReveal() async {
    final reduce = MediaQuery.disableAnimationsOf(context);
    _reveal.duration =
        reduce ? SplashTimeline.reducedDuration : SplashTimeline.duration;
    if (reduce) {
      // No travel, no blur: the bar simply arrives with the page.
      _chromeVisible.value = true;
    }
    try {
      await _reveal.forward();
    } on TickerCanceled {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _revealed = true);
    _hold.release();
    if (!_gate.isCompleted) {
      _gate.complete();
    }
  }

  /// Show the seasonal opening and wait for it to finish or be skipped.
  Future<void> _playSeasonalIntro() async {
    try {
      final event = ref.read(seasonalEventProvider);
      final asset = SeasonalIntroService.assetFor(event);
      if (asset == null ||
          !SeasonalIntroService.shouldShow(appPreferences, event)) {
        return;
      }

      if (!mounted) {
        return;
      }

      await Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 250),
          pageBuilder:
              (context, animation, _) => FadeTransition(
                opacity: animation,
                child: SeasonalIntroScreen(
                  assetPath: asset,
                  event: event,
                  onFinished: () => Navigator.of(context).maybePop(),
                ),
              ),
        ),
      );

      // Marked only after it has actually played. Marking first meant a file
      // that failed to open burned the day's one showing.
      await SeasonalIntroService.markShown(appPreferences);
    } catch (e, stack) {
      AppLogger.warning('Seasonal intro failed: $e');
      AppLogger.debug(stack.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_showOnboarding)
          HomePage(startupGate: _gate.future, chromeVisible: _chromeVisible),
        if (!_revealed) SplashCover(progress: _reveal, reduceMotion: reduce),
      ],
    );
  }
}
