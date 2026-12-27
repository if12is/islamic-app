import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../localization/app_localizations.dart';
import '../theme/app_density.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../utils/test_environment.dart';
import 'ambient_clock.dart';
import 'app_buttons.dart';
import 'app_glass_scope.dart';
import 'app_shell_scope.dart';
import '../services/seasonal_theme.dart';
import 'seasonal_decor.dart';

/// The living wash every page sits on.
///
/// Glass needs something to refract. A flat cream or flat green gives the
/// lens nothing to bend and the bar reads as a grey rectangle, so this paints
/// four soft colour orbs in the brand palette — the green identity, the gold
/// accent and a deeper green — that drift slowly behind everything. It is the
/// reason the floating bars and buttons look like glass at all.
///
/// * **Seasonal:** every colour comes from [AppTokens], so Ramadan and the Eids
///   re-tint it for free, and `SeasonalDecor` still paints on top.
/// * **Cheap:** the wash is drawn once per step into a small image and that
///   image is stretched over the screen, so a frame costs one texture rather
///   than four screen-sized gradients. It moves on the shared [AmbientClock]
///   (20×/s), holds still during a scroll, a page transition and behind the
///   notification shade, and stops entirely under reduce-motion, in solid mode, and whenever its
///   route is covered.
/// * **Single owner:** inside the home shell a tab's `AppScaffold` does not
///   paint another one (see `AppShellScope`).
class MeshBackground extends StatefulWidget {
  const MeshBackground({super.key, required this.child, this.animated});

  final Widget child;

  /// `false` for a static wash (screenshots, heavy screens). The default
  /// (`null`) animates — except under `flutter test`, where a perpetual
  /// animation would stop `pumpAndSettle` from ever settling.
  final bool? animated;

  @override
  State<MeshBackground> createState() => _MeshBackgroundState();
}

class _MeshBackgroundState extends State<MeshBackground> {
  final ValueNotifier<double> _clock = ValueNotifier<double>(restingPose);
  final _MeshCache _cache = _MeshCache();
  bool _following = false;

  /// A pose that looks balanced when nothing moves.
  static const double restingPose = 7;

  void _onBeat() => _clock.value = restingPose + AmbientClock.instance.seconds;

  void _follow(bool follow) {
    if (follow == _following) {
      return;
    }
    _following = follow;
    if (follow) {
      AmbientClock.instance.addListener(_onBeat);
      // Take the current pose now: a page slides in with the clock held, and
      // would otherwise jump to it when the slide ends.
      _onBeat();
    } else {
      AmbientClock.instance.removeListener(_onBeat);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MeshBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animated != widget.animated) {
      _sync();
    }
  }

  void _sync() {
    final animate =
        (widget.animated ?? !isRunningFlutterTest) &&
        !MediaQuery.disableAnimationsOf(context) &&
        !AppGlass.of(context).isSolid;
    final shown = TickerMode.valuesOf(context).enabled;
    _follow(animate && shown);
    if (!animate) {
      _clock.value = restingPose;
    }
  }

  @override
  void dispose() {
    _follow(false);
    _clock.dispose();
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _MeshPainter(
                clock: _clock,
                cache: _cache,
                tokens: tokens,
                // In a season the green washes give way to the season's own
                // wash colour (indigo, nur-blue, teal, sky, terracotta).
                seasonTint: SeasonalTheme.paletteFor(
                  SeasonalDecorScope.of(context),
                )?.of(dark: tokens.isDark).meshTop.withValues(alpha: 1),
              ),
            ),
          ),
        ),
        // The season's moving decoration sits between the wash and the
        // content, so it dresses every screen without any screen asking.
        Positioned.fill(child: const SeasonalDecor(child: SizedBox.expand())),
        widget.child,
      ],
    );
  }
}

/// The last drawn wash, and what it was drawn from.
class _MeshCache {
  ui.Image? image;
  Object? key;

  void dispose() {
    image?.dispose();
    image = null;
    key = null;
  }
}

/// One drifting colour pool: where it lives, how far it wanders, how big.
class _Orb {
  const _Orb({
    required this.anchor,
    required this.sway,
    required this.speed,
    required this.phase,
    required this.radius,
  });

  /// Rest position in unit coordinates (0..1 of width/height).
  final Offset anchor;

  /// How far it drifts, in unit coordinates.
  final Offset sway;

  /// Radians per second — all well under 0.1, so a lap takes over a minute.
  final double speed;
  final double phase;

  /// Fraction of the screen's longer side.
  final double radius;
}

class _MeshPainter extends CustomPainter {
  _MeshPainter({
    required this.clock,
    required this.cache,
    required this.tokens,
    this.seasonTint,
  }) : super(repaint: clock);

  final ValueNotifier<double> clock;
  final _MeshCache cache;
  final AppTokens tokens;

  /// Replaces the brand green of the washes while a season is worn.
  final Color? seasonTint;

  static const _orbs = [
    _Orb(
      anchor: Offset(0.88, 0.06),
      sway: Offset(0.10, 0.05),
      speed: 0.071,
      phase: 0.0,
      radius: 0.62,
    ),
    _Orb(
      anchor: Offset(0.04, 0.44),
      sway: Offset(0.09, 0.08),
      speed: 0.053,
      phase: 2.1,
      radius: 0.56,
    ),
    _Orb(
      anchor: Offset(0.80, 0.78),
      sway: Offset(0.11, 0.07),
      speed: 0.062,
      phase: 4.0,
      radius: 0.66,
    ),
    _Orb(
      anchor: Offset(0.18, 0.96),
      sway: Offset(0.12, 0.04),
      speed: 0.046,
      phase: 1.2,
      radius: 0.5,
    ),
  ];

  /// Image pixels per logical pixel. Soft gradients survive the stretch.
  static const double _resolution = 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final key = (clock.value, size, tokens, seasonTint);
    if (cache.key != key) {
      final width = (size.width * _resolution).ceil();
      final height = (size.height * _resolution).ceil();
      final recorder = ui.PictureRecorder();
      final offscreen = Canvas(recorder)
        ..scale(width / size.width, height / size.height);
      _draw(offscreen, size);
      final picture = recorder.endRecording();
      cache.image?.dispose();
      cache.image = picture.toImageSync(width, height);
      cache.key = key;
      picture.dispose();
    }
    final image = cache.image!;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  void _draw(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = tokens.ground);
    final t = clock.value;
    final longSide = math.max(size.width, size.height);
    final dark = tokens.isDark;

    // gold (accent) / brand / deep brand / brand — the order in [_orbs].
    final wash = seasonTint ?? tokens.brand;
    final colours = [
      tokens.gold.withValues(alpha: dark ? 0.20 : 0.30),
      wash.withValues(alpha: dark ? 0.30 : 0.24),
      wash.withValues(alpha: dark ? 0.34 : 0.26),
      (dark ? tokens.gold : tokens.goldBright).withValues(
        alpha: dark ? 0.15 : 0.26,
      ),
    ];

    for (var i = 0; i < _orbs.length; i++) {
      final orb = _orbs[i];
      final angle = t * orb.speed * math.pi * 2 + orb.phase;
      final centre = Offset(
        (orb.anchor.dx + math.sin(angle) * orb.sway.dx) * size.width,
        (orb.anchor.dy + math.cos(angle * 0.83) * orb.sway.dy) * size.height,
      );
      final radius = orb.radius * longSide;
      final rect = Rect.fromCircle(center: centre, radius: radius);
      final paint =
          Paint()
            ..shader = RadialGradient(
              colors: [colours[i], colours[i].withValues(alpha: 0)],
              stops: const [0, 1],
            ).createShader(rect);
      canvas.drawCircle(centre, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MeshPainter old) =>
      old.seasonTint != seasonTint || old.tokens != tokens;
}

/// The collapsing large title. Put it first in a `CustomScrollView` whose
/// `controller` is the same [GlassLargeTitleController]'s `scrollController`,
/// and pass that controller to `AppScaffold(largeTitleController:)` so the bar's
/// small title fades in as this one scrolls away.
///
/// ```dart
/// final _title = GlassLargeTitleController();
/// // …
/// AppScaffold(
///   title: 'quran',
///   largeTitleController: _title,
///   body: CustomScrollView(
///     controller: _title.scrollController,
///     slivers: [
///       AppLargeTitle(text: context.tr('quran'), controller: _title),
///       // …content slivers
///     ],
///   ),
/// )
/// ```
class AppLargeTitle extends StatelessWidget {
  const AppLargeTitle({
    super.key,
    required this.text,
    required this.controller,
    this.trailing,
    this.searchBar,
  });

  final String text;
  final GlassLargeTitleController controller;
  final Widget? trailing;

  /// Collapses after the title, like iOS's search field under a large title.
  final Widget? searchBar;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final page = AppDensity.of(context).pagePadding;

    return DefaultTextStyle.merge(
      style: TextStyle(fontFamily: AppTextStyles.displayFamily),
      child: GlassLargeTitle(
        text: text,
        controller: controller,
        trailing: trailing,
        searchBar: searchBar,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: tokens.ink,
        padding: EdgeInsetsDirectional.fromSTEB(page, 4, page, AppSpacing.md),
      ),
    );
  }
}

/// The glass header every page wears: a glass back button, a centred title in
/// the display face, glass action buttons — a `GlassAppBar` dressed for this
/// app. [AppScaffold] builds it; use it directly only for custom scaffolds.
class AppGlassBar extends StatelessWidget implements PreferredSizeWidget {
  const AppGlassBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.largeTitleController,
    this.scrollUnder = false,
  });

  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final GlassLargeTitleController? largeTitleController;

  /// Content scrolls under the bar, which then frosts in (iOS 27).
  final bool scrollUnder;

  static const double toolbarHeight = 56;

  @override
  Size get preferredSize => const Size.fromHeight(toolbarHeight);

  /// The page's own scroll, not that of a menu opened from the bar: the menu
  /// reports itself at the top, and the bar would clear over the text.
  static bool _isPageScroll(ScrollNotification notification) =>
      defaultScrollNotificationPredicate(notification) &&
      notification.context?.findAncestorWidgetOfExactType<AppGlassBar>() ==
          null;

  @override
  Widget build(BuildContext context) {
    return GlassAppBar(
      notificationPredicate: _isPageScroll,
      toolbarHeight: toolbarHeight,
      centerTitle: true,
      title: title,
      leading: leading,
      largeTitleController: largeTitleController,
      surfaceStyle:
          scrollUnder
              ? GlassAppBarSurfaceStyle.automatic
              : GlassAppBarSurfaceStyle.transparent,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      actions: actions,
    );
  }
}

/// How much of the top of the screen a scroll-under bar covers, for the page's
/// scrollable to clear. Only present when `AppScaffold(scrollUnderBar: true)`.
class _BarInset extends InheritedWidget {
  const _BarInset({required this.top, required super.child});

  final double top;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BarInset>()?.top ?? 0;

  @override
  bool updateShouldNotify(_BarInset oldWidget) => oldWidget.top != top;
}

/// The scaffold every screen uses.
///
/// It carries four things no screen should have to remember: the living glass
/// backdrop ([MeshBackground]), the right text direction, a glass header, and
/// the clearance the floating tab bar needs.
///
/// ```dart
/// AppScaffold(
///   title: 'bookmarks',                       // a localization key
///   showBack: true,                           // glass back button
///   actions: [AppIconButton(icon: Icons.add, onPressed: _add)],
///   body: ListView(padding: AppScaffold.scrollPaddingOf(context), …),
/// )
/// ```
///
/// Inside the home shell (a tab page) it stays transparent over the shell's
/// own backdrop; pushed over the shell it paints its own.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.title,
    this.titleWidget,
    this.actions,
    this.leading,
    this.showBack = false,
    this.onBack,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomBar,
    this.extendBody = true,
    this.scrollUnderBar = false,
    this.largeTitleController,
  });

  final Widget body;

  /// Localization key for the app-bar title.
  final String? title;

  /// Used instead of [title] when the header is not a plain string.
  final Widget? titleWidget;

  final List<Widget>? actions;
  final Widget? leading;
  final bool showBack;
  final VoidCallback? onBack;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomBar;
  final bool extendBody;

  /// Let the page scroll *under* the glass header (iOS 27): the bar frosts in
  /// as content passes beneath it. The page's scrollable must then pad its top
  /// with `AppScaffold.scrollPaddingOf(context)` (which adds the bar's height).
  final bool scrollUnderBar;

  /// Collapsing large title; see [AppLargeTitle].
  final GlassLargeTitleController? largeTitleController;

  /// Padding for a scrollable that must clear the floating nav bar.
  static const EdgeInsets scrollPadding = EdgeInsets.fromLTRB(
    AppSpacing.page,
    AppSpacing.sm,
    AppSpacing.page,
    AppSpacing.navClearance,
  );

  /// [scrollPadding] with side gutters that shrink on a narrow phone, a bottom
  /// that also clears the mini-player while it is up, and — under a
  /// `scrollUnderBar` scaffold — a top that clears the glass header.
  static EdgeInsets scrollPaddingOf(BuildContext context) {
    final page = AppDensity.of(context).pagePadding;
    final shell = AppShellScope.maybeOf(context);
    return EdgeInsets.fromLTRB(
      page,
      AppSpacing.sm + _BarInset.of(context),
      page,
      AppSpacing.navClearance + (shell?.extraBottomInset ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final hasHeader =
        title != null || titleWidget != null || showBack || actions != null;
    final shell = AppShellScope.maybeOf(context);
    final scrollUnder = scrollUnderBar && hasHeader;

    final bar =
        hasHeader
            ? AppGlassBar(
              scrollUnder: scrollUnder,
              largeTitleController: largeTitleController,
              leading:
                  leading ??
                  (showBack ? AppBackButton(onPressed: onBack) : null),
              title:
                  titleWidget ??
                  (title == null
                      ? null
                      : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          context.tr(title!),
                          maxLines: 1,
                          style: AppTextStyles.display(
                            context,
                            fontSize: 18,
                            color: tokens.ink,
                          ),
                        ),
                      )),
              actions:
                  actions == null
                      ? null
                      : [
                        for (final action in actions!)
                          SizedBox(width: 44, child: Center(child: action)),
                      ],
            )
            : null;

    Widget content = Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: extendBody,
      // Behind the bar only when there is no bar or the page opted into
      // scrolling under it: otherwise extending pushes the first row of content
      // underneath the title and the two read as one stuck-together block.
      extendBodyBehindAppBar: !hasHeader || scrollUnder,
      appBar: bar,
      body:
          scrollUnder
              ? _BarInset(
                top:
                    MediaQuery.paddingOf(context).top +
                    AppGlassBar.toolbarHeight,
                child: body,
              )
              : SafeArea(bottom: false, child: body),
      bottomNavigationBar: bottomBar,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
    );

    if (shell == null || !shell.providesBackdrop) {
      content = MeshBackground(child: content);
    }

    if (shell != null) {
      // A tab page lives under the floating bar, so a plain SnackBar would
      // slide in *behind* it. Lift snackbars above the bar (and the mini-player
      // while it is up). New code should prefer `AppToast`, which floats at the
      // top and needs no help.
      final theme = Theme.of(context);
      content = Theme(
        data: theme.copyWith(
          snackBarTheme: theme.snackBarTheme.copyWith(
            insetPadding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.navClearance - 12 + shell.extraBottomInset,
            ),
          ),
        ),
        child: content,
      );
    }

    return Directionality(
      textDirection: context.appTextDirection,
      child: content,
    );
  }
}
