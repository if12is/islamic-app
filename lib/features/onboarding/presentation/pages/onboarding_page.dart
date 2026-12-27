import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassPageControl;

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/fajr_mark.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../../core/widgets/seasonal_art.dart';
import '../../../../core/widgets/staggered_entrance.dart';
import '../../../../core/widgets/star_outline.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/providers/app_text_scale_provider.dart';
import '../../../home/presentation/pages/home_page.dart';

/// Onboarding page showing welcome screens for new users.
///
/// Features:
/// - 4-page welcome flow: welcome, text size, location, notifications
/// - Location permission request
/// - Notification permission request
/// - An animated hero per step over the living glass backdrop
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  /// Welcome, text size, location, notifications.
  static const int _pageCount = 4;

  /// The page that asks for the location permission. Named rather than counted
  /// at the call sites, which is what broke when a page was inserted before it.
  static const int _locationPage = 2;

  late PageController _pageController;
  int _currentPage = 0;
  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    unawaited(
      _pageController.animateToPage(
        page,
        duration: AppMotion.slow,
        curve: AppMotion.enter,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final season = ref.watch(seasonalEventProvider);
    final seasonal = season != SeasonalEvent.none;

    return Directionality(
      textDirection: context.appTextDirection,
      child: MeshBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppGlassBar(
            leading:
                _currentPage > 0
                    ? AppBackButton(
                      onPressed:
                          _isFinishing ? null : () => _goTo(_currentPage - 1),
                    )
                    : null,
            title: Text(
              AppLocalizations.translate(
                Localizations.localeOf(context).languageCode,
                'home_onb_page_of',
                replacements: {
                  'n': '${_currentPage + 1}',
                  'total': '$_pageCount',
                },
              ),
              maxLines: 1,
              style: AppTextStyles.caption(
                context,
                color: tokens.inkMuted,
                fontSize: 13,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            actions: [
              AppGlassButton(
                label: context.tr('skip'),
                style: AppButtonStyle.quiet,
                onPressed:
                    _isFinishing
                        ? null
                        : () => _finishOnboarding(),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Arriving for the first time during Ramadan or an Eid should
                // look like arriving during Ramadan: the skyline and the
                // lanterns take the top of the screen.
                if (seasonal)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: SeasonalHeroArt(
                        event: season,
                        height: MediaQuery.sizeOf(context).height * 0.34,
                        tint: tokens.gold,
                        silhouette: tokens.brandDeep.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                Column(
                  children: [
                    if (seasonal)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Column(
                          children: [
                            Text(
                              context.tr(SeasonalTheme.greetingKey(season)),
                              textAlign: TextAlign.center,
                              style: AppTextStyles.display(
                                context,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: tokens.goldInk,
                              ),
                            ),
                            Text(
                              context.tr(SeasonalTheme.subtitleKey(season)),
                              textAlign: TextAlign.center,
                              style: AppTextStyles.caption(
                                context,
                                color: tokens.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: PageView(
                        controller: _pageController,
                        onPageChanged:
                            (page) => setState(() => _currentPage = page),
                        children: [
                          _OnboardingPane(
                            hero: _OnboardingHero(
                              icon: Icons.nightlight_round,
                              useMark: true,
                              compact: seasonal,
                            ),
                            title: context.tr('onboarding_welcome_title'),
                            body: context.tr('onboarding_welcome_body'),
                            extra: const _ValueProps(),
                          ),
                          // Asked here rather than left in Settings. Someone who
                          // needs larger text needs it on this screen already,
                          // and the menu it otherwise lives in is exactly the
                          // kind of place they will not go looking.
                          _OnboardingPane(
                            hero: const _OnboardingHero(
                              icon: Icons.format_size_rounded,
                            ),
                            title: context.tr('onboarding_text_size_title'),
                            body: context.tr('onboarding_text_size_body'),
                            extra: const _TextSizeChoices(),
                          ),
                          _OnboardingPane(
                            hero: const _OnboardingHero(
                              icon: Icons.explore_rounded,
                              ripples: true,
                            ),
                            title: context.tr('onboarding_location_title'),
                            body: context.tr('onboarding_location_body'),
                            extra: _WhyCard(
                              icon: Icons.lock_outline_rounded,
                              text: context.tr('home_onb_why_location'),
                            ),
                          ),
                          _OnboardingPane(
                            hero: const _OnboardingHero(
                              icon: Icons.notifications_active_rounded,
                              ripples: true,
                              swing: true,
                            ),
                            title: context.tr('onboarding_notifications_title'),
                            body: context.tr('onboarding_notifications_body'),
                            extra: _WhyCard(
                              icon: Icons.tune_rounded,
                              text: context.tr('home_onb_why_notifications'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildBottomNavigation(context),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleLocationPermission() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!mounted) {
      return;
    }
    if (!serviceEnabled) {
      AppToast.show(
        context,
        context.tr('location_services_disabled'),
        type: AppToastType.warning,
      );
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      AppToast.show(
        context,
        context.tr('location_permission_required'),
        type: AppToastType.warning,
      );
    } else {
      retryLocation(ref);
      unawaited(runStartupSync(force: true));
    }

    if (!mounted) {
      return;
    }

    unawaited(
      _pageController.nextPage(
        duration: AppMotion.slow,
        curve: AppMotion.enter,
      ),
    );
  }

  /// Skipping the tour is not declining the alerts: they are on from the start,
  /// and the system's own question is where they are declined.
  Future<void> _finishOnboarding() async {
    if (_isFinishing) {
      return;
    }

    setState(() {
      _isFinishing = true;
    });

    try {
      await NotificationService.requestPermissions().timeout(
        const Duration(seconds: 8),
        onTimeout: () {
          AppLogger.warning('Notification permission request timed out');
          return false;
        },
      );
      unawaited(runStartupSync(force: true));
    } catch (error, stackTrace) {
      AppLogger.error('Failed to finish onboarding', error, stackTrace);
    }

    try {
      await ref.read(firstLaunchProvider.notifier).completeOnboarding();
      // It may have been read behind these pages, before the permission.
      if (mounted) {
        retryLocation(ref);
      }
    } catch (error, stackTrace) {
      AppLogger.error(
        'Failed to persist onboarding completion',
        error,
        stackTrace,
      );
    }

    if (!mounted) {
      return;
    }

    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
  }

  Widget _buildBottomNavigation(BuildContext context) {
    final tokens = context.tokens;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.sm,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassPageControl(
            count: _pageCount,
            currentPage: _currentPage,
            onPageChanged: _isFinishing ? null : _goTo,
            activeColor: tokens.brand,
            inactiveColor: tokens.inkFaint.withValues(alpha: 0.45),
            height: 44,
            semanticLabel: AppLocalizations.translate(
              Localizations.localeOf(context).languageCode,
              'home_onb_page_of',
              replacements: {
                'n': '${_currentPage + 1}',
                'total': '$_pageCount',
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppGlassButton(
            label: _primaryActionLabel(context),
            style: AppButtonStyle.accent,
            height: 56,
            expand: true,
            loading: _isFinishing,
            onPressed:
                _isFinishing
                    ? null
                    : () async {
                      if (_currentPage < _locationPage) {
                        await _pageController.nextPage(
                          duration: AppMotion.slow,
                          curve: AppMotion.enter,
                        );
                        return;
                      }
                      if (_currentPage == _locationPage) {
                        await _handleLocationPermission();
                        return;
                      }
                      await _finishOnboarding();
                    },
          ),
        ],
      ),
    );
  }

  String _primaryActionLabel(BuildContext context) {
    if (_currentPage < _locationPage) {
      return context.tr('next_btn');
    }

    if (_currentPage == _locationPage) {
      return context.tr('enable_location');
    }

    return context.tr('enable_notifications');
  }
}

/// One step: a hero, a title, a sentence, and whatever the step needs. Centred
/// when it fits, scrolls when it does not (a small phone, a large text size).
class _OnboardingPane extends StatelessWidget {
  const _OnboardingPane({
    required this.hero,
    required this.title,
    required this.body,
    this.extra,
  });

  final Widget hero;
  final String title;
  final String body;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                StaggeredEntrance(child: hero),
                const SizedBox(height: AppSpacing.lg),
                StaggeredEntrance(
                  index: 1,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.display(
                      context,
                      fontSize: 28,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: tokens.ink,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                StaggeredEntrance(
                  index: 2,
                  child: Text(
                    body,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(
                      context,
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
                if (extra != null) ...[
                  const SizedBox(height: AppSpacing.xl),
                  StaggeredEntrance(index: 3, child: extra!),
                ],
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The animated centrepiece: a glass tile holding the step's icon, over two
/// slowly counter-rotating eight-point stars. Location and notifications add
/// ripples that go out from the tile; the bell swings. All of it holds still
/// under reduce-motion and in tests.
class _OnboardingHero extends StatefulWidget {
  const _OnboardingHero({
    required this.icon,
    this.useMark = false,
    this.ripples = false,
    this.swing = false,
    this.compact = false,
  });

  final IconData icon;
  final bool useMark;
  final bool ripples;
  final bool swing;
  final bool compact;

  @override
  State<_OnboardingHero> createState() => _OnboardingHeroState();
}

class _OnboardingHeroState extends State<_OnboardingHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
    value: 0.08,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        isRunningFlutterTest || MediaQuery.disableAnimationsOf(context);
    if (still) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final short = MediaQuery.sizeOf(context).height < 640;
    final box = widget.compact || short ? 170.0 : 220.0;
    final tile = box * 0.50;

    return SizedBox(
      width: box,
      height: box,
      child: AnimatedBuilder(
        animation: _clock,
        builder: (context, _) {
          final t = _clock.value;
          final float = math.sin(t * math.pi * 2 * 6) * 4;
          final tilt =
              widget.swing ? math.sin(t * math.pi * 2 * 12) * 0.16 : 0.0;

          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: t * math.pi * 2,
                child: SizedBox.square(
                  dimension: box,
                  child: CustomPaint(
                    painter: StarOutlinePainter(
                      color: tokens.brand.withValues(
                        alpha: tokens.isDark ? 0.46 : 0.34,
                      ),
                    ),
                  ),
                ),
              ),
              Transform.rotate(
                angle: -t * math.pi * 2 * 1.5,
                child: SizedBox.square(
                  dimension: box * 0.76,
                  child: CustomPaint(
                    painter: StarOutlinePainter(
                      color: tokens.gold.withValues(
                        alpha: tokens.isDark ? 0.50 : 0.60,
                      ),
                      strokeWidth: 1.4,
                    ),
                  ),
                ),
              ),
              if (widget.ripples)
                for (final offset in const [0.0, 0.5])
                  _Ripple(
                    phase: ((t * 8) + offset) % 1,
                    size: box,
                    color: tokens.brand,
                  ),
              Transform.translate(
                offset: Offset(0, float),
                child: SizedBox.square(
                  dimension: tile,
                  child: GlassContainer(
                    borderRadius: AppRadii.xl,
                    child: Center(
                      child: Transform.rotate(
                        angle: tilt,
                        child:
                            widget.useMark
                                ? FajrMark(size: tile * 0.58)
                                : Icon(
                                  widget.icon,
                                  size: tile * 0.46,
                                  color: tokens.brand,
                                ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Ripple extends StatelessWidget {
  const _Ripple({required this.phase, required this.size, required this.color});

  final double phase;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scale = 0.5 + phase * 0.5;
    return Container(
      width: size * scale,
      height: size * scale,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: 0.30 * (1 - phase)),
          width: 1.6,
        ),
      ),
    );
  }
}

/// What the app gives you, in three lines, on the welcome step.
class _ValueProps extends StatelessWidget {
  const _ValueProps();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final rows = [
      (Icons.mosque_outlined, 'home_onb_vp_times'),
      (Icons.menu_book_rounded, 'home_onb_vp_quran'),
      (Icons.wb_twilight_rounded, 'home_onb_vp_azkar'),
    ];

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                AppIconTile(rows[i].$1, role: AppIconRole.row),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    context.tr(rows[i].$2),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.ink,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Why a permission is asked for, in one line, before the system asks.
class _WhyCard extends StatelessWidget {
  const _WhyCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          AppIconTile(icon, role: AppIconRole.row),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.body(
                context,
                fontSize: 14,
                color: tokens.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The one question worth asking before anything else is shown.
///
/// Each choice is drawn at the size it sets, so it can be judged by looking
/// rather than by trying — and the sentence above them is set at the chosen
/// size too, which turns the row into a preview of the whole app.
class _TextSizeChoices extends ConsumerWidget {
  const _TextSizeChoices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final current = ref.watch(appTextScaleProvider);

    return Row(
      children: [
        for (final scale in AppTextScale.values) ...[
          if (scale != AppTextScale.values.first)
            const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Semantics(
              button: true,
              selected: scale == current,
              label: context.tr(scale.labelKey),
              child: ExcludeSemantics(
                child: AnimatedContainer(
                  duration: AppMotion.base,
                  curve: AppMotion.enter,
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.mdAll,
                    color:
                        scale == current
                            ? tokens.brand
                            : tokens.surface.withValues(
                              alpha: AppCard.surfaceOpacity(tokens),
                            ),
                    border: Border.all(
                      color:
                          scale == current
                              ? tokens.brand
                              : tokens.glassEdge.withValues(
                                alpha: tokens.isDark ? 0.14 : 0.6,
                              ),
                    ),
                    boxShadow: AppShadows.soft(tokens.ink),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: AppRadii.mdAll,
                    child: InkWell(
                      borderRadius: AppRadii.mdAll,
                      onTap:
                          () => ref
                              .read(appTextScaleProvider.notifier)
                              .set(scale),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 76),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Text(
                          context.tr(scale.labelKey),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: AppTextStyles.display(
                            context,
                            fontSize: 15 * scale.factor,
                            fontWeight: FontWeight.w700,
                            color:
                                scale == current
                                    ? tokens.surfaceRaised
                                    : tokens.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
