import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/app_glass_scope.dart';

/// The recitation control: a round glass button ringed by a live level meter.
///
/// While [listening], a halo of small bars around the button swells with the
/// voice ([levelDb] is the engine's `TilawaLevel.db`, about -60 near silence
/// and -10 for loud speech) and a soft ring breathes behind them. At rest it is
/// just the button. The meter is a single `CustomPainter` driven by one ticker,
/// which stands down under reduce-motion and in tests.
class TilawaMicButton extends StatefulWidget {
  const TilawaMicButton({
    super.key,
    required this.listening,
    required this.levelDb,
    required this.onPressed,
    required this.label,
    this.enabled = true,
  });

  final bool listening;
  final double levelDb;
  final VoidCallback onPressed;

  /// Spoken label and the caption under the button.
  final String label;
  final bool enabled;

  static const double size = 76;

  @override
  State<TilawaMicButton> createState() => _TilawaMicButtonState();
}

class _TilawaMicButtonState extends State<TilawaMicButton>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<_Meter> _meter = ValueNotifier(const _Meter(0, 0));
  double _level = 0;
  Duration _last = Duration.zero;

  /// The engine's dB mapped to 0..1.
  double get _target =>
      widget.listening ? ((widget.levelDb + 58) / 46).clamp(0.0, 1.0) : 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant TilawaMicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  bool get _animates =>
      widget.listening &&
      !isRunningFlutterTest &&
      !MediaQuery.disableAnimationsOf(context);

  void _syncTicker() {
    if (_animates && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!_animates) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      // A still frame: the level as last reported, no breathing.
      _level = _target;
      _meter.value = _Meter(_level, 0);
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    // Quick to rise, slow to fall — the way a level meter should feel.
    final rate = _target > _level ? 14.0 : 4.5;
    _level += (_target - _level) * (1 - math.exp(-rate * dt));
    _meter.value = _Meter(_level, elapsed.inMilliseconds / 1000);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _meter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = AppGlass.of(context).isSolid;
    final listening = widget.listening;
    final tint = listening ? tokens.danger : tokens.brand;
    final iconColor = tokens.isDark ? tokens.ground : tokens.surfaceRaised;
    const size = TilawaMicButton.size;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size + 24,
          height: size + 24,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // The meter spills past the button's box without taking hits.
              Positioned(
                left: -34,
                right: -34,
                top: -34,
                bottom: -34,
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _MeterPainter(
                        meter: _meter,
                        color: tint,
                        active: listening,
                        radius: size / 2 + 5,
                      ),
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: widget.label,
                child: GlassIconButton(
                  icon: Icon(
                    listening ? Icons.stop_rounded : Icons.mic_rounded,
                    color: iconColor,
                  ),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    widget.onPressed();
                  },
                  size: size,
                  iconSize: 32,
                  style: GlassButtonStyle.prominent,
                  tintColor: tint,
                  surfaceStyle: solid ? GlassSurfaceStyle.solid : null,
                  color: solid ? tint : null,
                  semanticLabel: widget.label,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // A readable plate: the label sits on the page backdrop, not on glass.
        DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surface.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: tokens.glassEdge.withValues(alpha: 0.5),
              width: 0.8,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            child: Text(
              widget.label,
              style: TextStyle(
                fontFamily: AppTextStyles.bodyFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Meter {
  const _Meter(this.level, this.time);

  final double level;
  final double time;

  @override
  bool operator ==(Object other) =>
      other is _Meter && other.level == level && other.time == time;

  @override
  int get hashCode => Object.hash(level, time);
}

class _MeterPainter extends CustomPainter {
  _MeterPainter({
    required this.meter,
    required this.color,
    required this.active,
    required this.radius,
  }) : super(repaint: meter);

  final ValueNotifier<_Meter> meter;
  final Color color;
  final bool active;
  final double radius;

  static const int _bars = 44;

  @override
  void paint(Canvas canvas, Size size) {
    if (!active) {
      return;
    }
    final centre = size.center(Offset.zero);
    final level = meter.value.level;
    final time = meter.value.time;

    // A breathing halo behind the bars.
    final halo =
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.0),
              color.withValues(alpha: 0.10 + 0.22 * level),
              color.withValues(alpha: 0.0),
            ],
            stops: const [0.52, 0.66, 1],
          ).createShader(Rect.fromCircle(center: centre, radius: radius + 34));
    canvas.drawCircle(centre, radius + 34, halo);

    final paint =
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3;
    for (var i = 0; i < _bars; i++) {
      final angle = (i / _bars) * math.pi * 2 - math.pi / 2;
      // Each bar wobbles on its own phase so the ring reads as a voice, not a
      // pulse; the wobble grows with the level so silence is a calm circle.
      final wobble =
          0.5 +
          0.5 * math.sin(time * 5.2 + i * 1.7) * math.cos(time * 2.3 - i * 0.9);
      final length = 3 + level * 22 * (0.35 + 0.65 * wobble.abs());
      final from = centre + Offset(math.cos(angle), math.sin(angle)) * radius;
      final to =
          centre + Offset(math.cos(angle), math.sin(angle)) * (radius + length);
      paint.color = color.withValues(alpha: 0.35 + 0.5 * level);
      canvas.drawLine(from, to, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MeterPainter old) =>
      old.color != color || old.active != active || old.radius != radius;
}
