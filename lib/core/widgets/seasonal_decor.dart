import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/seasonal_settings.dart';
import '../services/seasonal_theme.dart';
import 'app_glass_scope.dart';
import 'photo_card_background.dart';
import 'seasonal_banner.dart';
import 'seasonal_ornaments.dart';

/// Carries the season — and the one shared animation clock — down the tree so
/// any surface can dress for it.
///
/// The alternative, every widget reading a provider, would drag Riverpod into
/// `core/widgets` and make the decoration impossible to preview in isolation.
///
/// The clock is the whole performance story: **one** ticker for the whole app,
/// capped at 30 frames a second, that stops entirely under reduce-motion, in
/// solid glass quality ("weak phone" mode), with the "animated decoration"
/// switch off, while the app is in the background, and while no season is
/// worn. Painters listen to it and replay cached pictures; none owns a
/// controller of its own.
class SeasonalDecorScope extends StatefulWidget {
  const SeasonalDecorScope({
    super.key,
    required this.state,
    required this.child,
    this.animate = true,
    this.intensity = SeasonalIntensity.full,
  });

  final SeasonalState state;
  final Widget child;

  /// The user's "animated decoration" switch.
  final bool animate;

  final SeasonalIntensity intensity;

  /// The season worn (none outside a season).
  static SeasonalEvent of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ScopeData>()?.state.event ??
      SeasonalEvent.none;

  /// The whole state: the phase, and whether the theme is worn off-season.
  static SeasonalState stateOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ScopeData>()?.state ??
      SeasonalState.none;

  /// 0..1, looping every [period]; fixed at a resting pose when still.
  static ValueListenable<double> clockOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ScopeData>()?.clock ?? _stillClock;

  static bool quietOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ScopeData>()?.quiet ?? false;

  static final ValueNotifier<double> _stillClock = ValueNotifier<double>(0.22);

  /// One full loop of the clock.
  static const Duration period = Duration(seconds: 12);

  @override
  State<SeasonalDecorScope> createState() => _SeasonalDecorScopeState();
}

class _SeasonalDecorScopeState extends State<SeasonalDecorScope>
    with WidgetsBindingObserver {
  static const double _resting = 0.22;

  final ValueNotifier<double> _clock = ValueNotifier<double>(_resting);
  Ticker? _ticker;
  Duration _lastFrame = Duration.zero;
  bool _foreground = true;
  bool _reduceMotion = false;
  bool _solid = false;
  SeasonalEvent? _precached;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Warm the season's banner photograph as soon as a season is worn, so it
    // is there when Home draws and does not fade in late.
    final event = widget.state.event;
    if (event != SeasonalEvent.none && event != _precached) {
      _precached = event;
      unawaited(
        PhotoCardBackground.precache(context, [SeasonalBanner.photoFor(event)]),
      );
    }
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _solid = AppGlass.of(context).isSolid;
    _sync();
  }

  @override
  void didUpdateWidget(SeasonalDecorScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    _foreground = lifecycle == AppLifecycleState.resumed;
    _sync();
  }

  bool get _shouldRun =>
      widget.state.active &&
      widget.animate &&
      widget.intensity == SeasonalIntensity.full &&
      _foreground &&
      !_reduceMotion &&
      !_solid;

  void _sync() {
    if (_shouldRun) {
      _ticker ??= Ticker(_onTick);
      if (!_ticker!.isActive) {
        _lastFrame = Duration.zero;
        _ticker!.start();
      }
    } else {
      if (_ticker?.isActive ?? false) {
        _ticker!.stop();
      }
      if (_clock.value != _resting) {
        _clock.value = _resting;
      }
    }
  }

  void _onTick(Duration elapsed) {
    // 30 fps is plenty for slow ambient motion and halves the raster work.
    if (elapsed - _lastFrame < const Duration(milliseconds: 33)) {
      return;
    }
    _lastFrame = elapsed;
    _clock.value =
        (elapsed.inMicroseconds / SeasonalDecorScope.period.inMicroseconds) %
        1.0;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ScopeData(
      state: widget.state,
      clock: _clock,
      quiet: widget.intensity == SeasonalIntensity.quiet,
      child: widget.child,
    );
  }
}

class _ScopeData extends InheritedWidget {
  const _ScopeData({
    required this.state,
    required this.clock,
    required this.quiet,
    required super.child,
  });

  final SeasonalState state;
  final ValueListenable<double> clock;
  final bool quiet;

  @override
  bool updateShouldNotify(_ScopeData old) =>
      old.state != state || old.quiet != quiet;
}

/// The season's decoration, drawn along the top of every page.
///
/// Colour alone does not feel like an occasion. A lantern that sways, a star
/// that breathes, confetti that drifts do — and because they are painted
/// rather than fetched, they cost no bytes. The static parts are recorded once
/// into a picture and replayed; only a handful of moving parts are drawn per
/// frame, with no blur filter and no layer in the loop.
///
/// It never intercepts a touch.
class SeasonalDecor extends StatelessWidget {
  const SeasonalDecor({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final event = SeasonalDecorScope.of(context);
    if (event == SeasonalEvent.none || SeasonalDecorScope.quietOf(context)) {
      return child;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: SeasonalDecorPainter.height,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: SeasonalDecorPainter(
                    event: event,
                    dark: dark,
                    clock: SeasonalDecorScope.clockOf(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Hanging things along the top edge, in a 390 × 120 design space scaled to
/// the screen's width.
class SeasonalDecorPainter extends CustomPainter {
  SeasonalDecorPainter({
    required this.event,
    required this.dark,
    required this.clock,
  }) : super(repaint: clock);

  /// Height of the strip, in logical pixels.
  static const double height = 120;
  static const double _designWidth = 390;

  final SeasonalEvent event;
  final bool dark;
  final ValueListenable<double> clock;

  static final Map<String, ui.Picture> _statics = {};
  static final Map<String, ui.Picture> _parts = {};

  static ui.Picture _static(SeasonalEvent event) => _statics.putIfAbsent(
    event.name,
    () => OrnamentPicture.record(
      const Size(_designWidth, height),
      (c) => _drawStatic(c, event),
    ),
  );

  static ui.Picture _part(String key, void Function(Canvas) draw) =>
      _parts.putIfAbsent(
        key,
        () => OrnamentPicture.record(const Size(120, 120), (c) {
          c.translate(60, 0);
          draw(c);
        }),
      );

  static const Color _ink = Color(0xFFFFFFFF);

  static void _drawStatic(Canvas c, SeasonalEvent event) {
    switch (event) {
      case SeasonalEvent.none:
        return;
      case SeasonalEvent.ramadan:
        Orn.fairyLights(c, 390, 4, 8, const [
          Color(0xFFFFD98A),
          Color(0xFFFFB86B),
          Color(0xFFFFE9B0),
        ], n: 14);
      case SeasonalEvent.lastTenNights:
        Orn.starField(c, 390, 100, 34, 11, _ink, maxR: 1.4, spark: 0.18);
      case SeasonalEvent.eidFitr:
        Orn.bunting(
          c,
          390,
          0,
          8,
          const [
            Color(0xFF2DD4BF),
            Color(0xFFF0B429),
            Color(0xFFFF8F7A),
            Color(0xFFB6A6F2),
          ],
          n: 18,
          fw: 18,
          fh: 15,
          op: 0.95,
        );
      case SeasonalEvent.dhulHijjah:
        const gold = Color(0xFFE8B64C);
        c
          ..save()
          ..translate(195, -10)
          ..scale(1, 80 / 190);
        Orn.glow(c, Offset.zero, 190, const Color(0xFFFFD98A), from: 0.35);
        c.restore();
        c.drawRect(
          const Rect.fromLTWH(40, 2, 310, 1.6),
          Paint()
            ..shader = ui.Gradient.linear(
              const Offset(40, 0),
              const Offset(350, 0),
              [
                gold.withValues(alpha: 0),
                gold.withValues(alpha: 0.9),
                gold.withValues(alpha: 0),
              ],
              const [0, 0.5, 1],
            ),
        );
        Orn.sparkle(c, 298, 30, 5, gold, 0.8);
        Orn.sparkle(c, 330, 60, 3.5, gold, 0.6);
        Orn.sparkle(c, 56, 66, 3.5, gold, 0.6);
        Orn.star8(c, 195, 7, 5, gold);
      case SeasonalEvent.eidAdha:
        Orn.bunting(
          c,
          390,
          0,
          8,
          const [
            Color(0xFFC0643A),
            Color(0xFFE3A857),
            Color(0xFF6B7A33),
            Color(0xFFF6EBD2),
          ],
          n: 18,
          fw: 18,
          fh: 15,
          op: 0.95,
        );
        const palm = Color(0x8C3C2614);
        Orn.palm(c, -6, 96, 80, palm);
        Orn.palm(c, 396, 96, 80, palm, flip: -1);
        Orn.crescent(c, 298, 54, 10, const Color(0xFFC0643A));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _designWidth;
    final t = clock.value;
    final tau = 2 * math.pi;

    canvas
      ..save()
      ..scale(scale);
    canvas.drawPicture(_static(event));

    switch (event) {
      case SeasonalEvent.ramadan:
        // Two lanterns sway ±3° on different periods.
        _swing(
          canvas,
          92,
          4,
          math.sin(tau * t) * 0.052,
          _part('ramadan-c', (c) => Orn.lantern(c, kind: 'c', s: 0.8, drop: 8)),
        );
        _swing(
          canvas,
          298,
          6,
          math.sin(tau * t * 1.0 + 1.9) * 0.052 + 0.035,
          _part(
            'ramadan-a',
            (c) => Orn.lantern(c, kind: 'a', s: 0.8, drop: 14),
          ),
        );

      case SeasonalEvent.lastTenNights:
        // Three stars blink; the hanging ornaments barely move.
        final star = Paint()..color = _ink;
        for (final (i, p)
            in const [
              Offset(60, 20),
              Offset(150, 44),
              Offset(340, 28),
            ].indexed) {
          final beat = 0.5 + 0.5 * math.sin(tau * (t * 3 + i / 3));
          canvas.drawCircle(
            p,
            1.0 + beat * 1.6,
            star..color = _ink.withValues(alpha: 0.2 + beat * 0.6),
          );
        }
        _swing(
          canvas,
          92,
          0,
          math.sin(tau * t) * 0.03,
          _part('lastten-star', (c) {
            c.drawLine(
              Offset.zero,
              const Offset(0, 20),
              Paint()
                ..color = const Color(0x99FFD27A)
                ..strokeWidth = 1,
            );
            Orn.star8(c, 0, 30, 10, const Color(0xFFFFD27A));
          }),
        );
        _swing(
          canvas,
          298,
          0,
          math.sin(tau * t + 1.3) * 0.03,
          _part('lastten-moon', (c) {
            c.drawLine(
              Offset.zero,
              const Offset(0, 22),
              Paint()
                ..color = const Color(0x80EFE7D0)
                ..strokeWidth = 1,
            );
            Orn.crescent(c, 0, 34, 11, const Color(0xFFEFE7D0));
          }),
        );

      case SeasonalEvent.eidFitr:
        // Fourteen confetti pieces fall and are recycled — nothing builds up.
        const colors = [
          Color(0xFFF0B429),
          Color(0xFFFF8F7A),
          Color(0xFFB6A6F2),
          Color(0xFF2DD4BF),
        ];
        final r = Orn.rng(3);
        final paint = Paint()..isAntiAlias = true;
        for (var i = 0; i < 14; i++) {
          final x = r() * 390;
          final off = r();
          final fall = ((t + off) % 1) * 104 + 8;
          final tilt = tau * (t * 2 + off);
          canvas
            ..save()
            ..translate(x + math.sin(tau * t + i) * 5, fall)
            ..rotate(tilt)
            ..drawRRect(
              RRect.fromRectAndRadius(
                const Rect.fromLTWH(-2.5, -1.2, 5, 2.4),
                const Radius.circular(1),
              ),
              paint..color = colors[i % 4].withValues(alpha: 0.85),
            )
            ..restore();
        }

      case SeasonalEvent.dhulHijjah:
        // One sparkle breathes (4 s per beat; the loop holds three).
        final beat = 0.5 + 0.5 * math.sin(tau * t * 3);
        Orn.sparkle(
          canvas,
          92,
          36,
          5 + beat * 1.6,
          const Color(0xFFE8B64C),
          0.55 + beat * 0.4,
        );

      case SeasonalEvent.eidAdha:
      case SeasonalEvent.none:
        break;
    }
    canvas.restore();
  }

  static void _swing(
    Canvas canvas,
    double x,
    double y,
    double angle,
    ui.Picture picture,
  ) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(angle)
      ..translate(-60, 0)
      ..drawPicture(picture)
      ..restore();
  }

  @override
  bool shouldRepaint(SeasonalDecorPainter old) =>
      old.event != event || old.dark != dark;
}
