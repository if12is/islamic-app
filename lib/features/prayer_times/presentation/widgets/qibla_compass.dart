import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/utils/qibla_math.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/glass_container.dart';

/// A compass that tells you when you are facing the Kaaba without being
/// looked at.
///
/// The dial sits in a glass bezel and turns with the phone, on a spring, so it
/// settles the way a real needle does instead of snapping to each reading. It
/// stays muted until you are close, warms through gold, and turns green with a
/// ripple when you are on it. Haptics tighten as the angle closes — far away
/// a slow tap, near the qibla a quick pulse, and landing on it a single firm
/// confirmation — so the phone can be held at chest height, in a dark room,
/// and still guide you. The sentence underneath is the part that makes it
/// usable: a number is not an instruction.
class QiblaCompass extends StatefulWidget {
  const QiblaCompass({
    super.key,
    required this.qiblaBearing,
    required this.alignedText,
    this.size = 288,
    this.headingStream,
  });

  final double qiblaBearing;
  final String alignedText;

  final double size;

  /// Where the heading comes from instead of the device compass.
  ///
  /// For tests and previews, and for any platform that has no sensor of its
  /// own. Degrees clockwise from north.
  final Stream<double>? headingStream;

  /// Within this many degrees counts as facing the qibla.
  static const double alignedThreshold = QiblaMath.alignedThreshold;

  @override
  State<QiblaCompass> createState() => _QiblaCompassState();
}

class _QiblaCompassState extends State<QiblaCompass>
    with TickerProviderStateMixin {
  StreamSubscription<dynamic>? _subscription;
  Timer? _hapticTimer;

  /// Smoothed heading in 0..360, for the number and the haptics.
  double _heading = 0;
  double? _accuracy;
  bool _hasSensor = true;
  bool _wasAligned = false;

  /// The dial's heading as a continuous angle that never wraps, so the spring
  /// always takes the short way round.
  late final AnimationController _spring = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  static final SpringDescription _description =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 150, ratio: 0.62);

  bool _calm = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(QiblaCompass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.headingStream != widget.headingStream) {
      _subscription?.cancel();
      _subscription = null;
      _hasSensor = true;
      _listen();
    }
  }

  void _listen() {
    final injected = widget.headingStream;
    if (injected != null) {
      _subscription = injected.listen((heading) => _onHeading(heading, null));
      return;
    }
    if (kIsWeb) {
      _hasSensor = false;
      return;
    }

    final events = FlutterCompass.events;
    if (events == null) {
      _hasSensor = false;
      return;
    }

    _subscription = events.listen((event) {
      final heading = event.heading;
      if (heading == null) {
        return;
      }
      _onHeading(heading, event.accuracy);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = MediaQuery.disableAnimationsOf(context) || isRunningFlutterTest;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _hapticTimer?.cancel();
    _spring.dispose();
    _ripple.dispose();
    super.dispose();
  }

  void _onHeading(double heading, double? accuracy) {
    if (!mounted) {
      return;
    }

    setState(() {
      // Low-pass filter: raw compass data jitters by several degrees and a
      // needle that shivers is unusable.
      _heading = QiblaMath.smooth(_heading, heading);
      _accuracy = accuracy ?? _accuracy;
    });
    _aimDial(_heading);
    _updateHaptics(_difference(_heading));
  }

  /// Send the spring to [heading], by the shortest way round.
  void _aimDial(double heading) {
    final current = _spring.value;
    var delta = (heading - current) % 360;
    if (delta > 180) {
      delta -= 360;
    }
    final target = current + delta;
    if (_calm) {
      _spring.value = target;
      return;
    }
    _spring.animateWith(
      SpringSimulation(_description, current, target, _spring.velocity),
    );
  }

  double _difference(double heading) =>
      QiblaMath.difference(heading, widget.qiblaBearing);

  /// Which way is shorter, and by how much.
  double get _signedOffset {
    final raw = (widget.qiblaBearing - _heading) % 360;
    return raw > 180 ? raw - 360 : raw;
  }

  /// Pulse faster the closer the phone gets, and confirm once on arrival.
  void _updateHaptics(double difference) {
    if (QiblaMath.isAligned(difference)) {
      _hapticTimer?.cancel();
      _hapticTimer = null;
      if (!_wasAligned) {
        _wasAligned = true;
        HapticFeedback.heavyImpact();
        if (!_calm) {
          _ripple.forward(from: 0);
        }
      }
      return;
    }

    _wasAligned = false;
    final interval = QiblaMath.hapticInterval(difference);
    if (interval == null) {
      // Pointing away from the qibla: stay quiet rather than buzz constantly.
      _hapticTimer?.cancel();
      _hapticTimer = null;
      return;
    }

    if (_hapticTimer?.isActive ?? false) {
      return;
    }
    _hapticTimer = Timer(interval, () {
      if (!mounted) {
        return;
      }
      if (difference < 20) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    });
  }

  /// "Turn 135° to the left" — the sentence that makes the dial actionable.
  String _instruction(BuildContext context) {
    if (!_hasSensor) {
      return context.tr('qibla_no_sensor');
    }
    final offset = _signedOffset;
    if (QiblaMath.isAligned(offset.abs())) {
      return widget.alignedText;
    }

    final degrees = offset.abs().round();
    final key = offset > 0 ? 'qibla_turn_right' : 'qibla_turn_left';
    return localizeDigits(
      context,
      AppLocalizations.translate(
        Localizations.localeOf(context).languageCode,
        key,
        replacements: {'degrees': '$degrees'},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final difference = _difference(_heading);
    final isAligned = QiblaMath.isAligned(difference);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final size = widget.size;
    const bezel = 16.0;

    // Muted when off, warming through gold as it closes, green on target.
    final closeness = (1 - (difference / 90)).clamp(0.0, 1.0);
    final dialColor =
        isAligned
            ? tokens.brand
            : Color.lerp(tokens.inkFaint, tokens.goldBright, closeness)!;

    final letters =
        isArabic ? const ['ش', 'ق', 'ج', 'غ'] : const ['N', 'E', 'S', 'W'];

    return Column(
      children: [
        Semantics(
          container: true,
          label: _instruction(context),
          child: ExcludeSemantics(
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // The bezel: the one glass surface of the screen.
                  Positioned.fill(
                    child: GlassContainer(
                      borderRadius: size / 2,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  // The face, a little inside the bezel.
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(bezel),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              tokens.surface.withValues(alpha: 0.82),
                              tokens.surfaceRaised.withValues(
                                alpha: tokens.isDark ? 0.45 : 0.62,
                              ),
                            ],
                          ),
                          border: Border.all(
                            color: dialColor.withValues(
                              alpha: 0.25 + 0.5 * closeness,
                            ),
                            width: isAligned ? 2.4 : 1.4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: dialColor.withValues(
                                alpha: 0.10 + 0.30 * closeness,
                              ),
                              blurRadius: 22 + 10 * closeness,
                              spreadRadius: -2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // The dial turns with the phone, so north stays north.
                  AnimatedBuilder(
                    animation: _spring,
                    builder:
                        (context, child) => Transform.rotate(
                          angle: -_spring.value * math.pi / 180,
                          child: child,
                        ),
                    child: CustomPaint(
                      size: Size.square(size),
                      painter: _DialPainter(
                        bezel: bezel,
                        tick: tokens.inkFaint.withValues(alpha: 0.55),
                        tickStrong: tokens.inkMuted,
                        label: tokens.inkMuted,
                        north: tokens.danger,
                        letters: letters,
                        marker: dialColor,
                        markerFace: tokens.surface,
                        qiblaBearing: widget.qiblaBearing,
                        isAligned: isAligned,
                        fontFamily: AppTextStyles.bodyFamily,
                        zone: tokens.brand.withValues(alpha: 0.20),
                      ),
                    ),
                  ),
                  // The needle points at the qibla relative to the phone.
                  AnimatedBuilder(
                    animation: _spring,
                    builder:
                        (context, child) => Transform.rotate(
                          angle:
                              (widget.qiblaBearing - _spring.value) *
                              math.pi /
                              180,
                          child: child,
                        ),
                    child: CustomPaint(
                      size: Size.square(size * 0.62),
                      painter: _NeedlePainter(
                        color: dialColor,
                        light:
                            Color.lerp(dialColor, tokens.surfaceRaised, 0.5)!,
                        tail: tokens.inkFaint.withValues(alpha: 0.35),
                        hub: tokens.surface,
                        hubRing: tokens.line,
                        glow: dialColor.withValues(
                          alpha: 0.12 + 0.35 * closeness,
                        ),
                      ),
                    ),
                  ),
                  // A ring that opens out when the phone lands on the qibla.
                  AnimatedBuilder(
                    animation: _ripple,
                    builder:
                        (context, _) => IgnorePointer(
                          child: CustomPaint(
                            size: Size.square(size),
                            painter: _RipplePainter(
                              t: _ripple.value,
                              color: tokens.brand,
                              inner: size / 2 * 0.36,
                              outer: size / 2 - bezel * 0.5,
                            ),
                          ),
                        ),
                  ),
                  // A fixed pointer at the top: line the needle up with this.
                  PositionedDirectional(
                    top: 0,
                    child: CustomPaint(
                      size: const Size(22, 18),
                      painter: _PointerPainter(
                        color: dialColor,
                        edge: tokens.surface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AnimatedDefaultTextStyle(
          duration: AppMotion.base,
          style: AppTextStyles.display(
            context,
            fontSize: 44,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: isAligned ? tokens.brand : tokens.ink,
          ),
          child: Text(localizeDigits(context, '${difference.round()}°')),
        ),
        Text(
          context.tr('qibla_angle_caption'),
          style: AppTextStyles.caption(context, color: tokens.inkMuted),
        ),
        const SizedBox(height: AppSpacing.md),
        AnimatedSwitcher(
          duration: AppMotion.base,
          switchInCurve: AppMotion.enter,
          child: HintPill(
            key: ValueKey('${isAligned}_${_signedOffset > 0}_$_hasSensor'),
            text: _instruction(context),
            icon:
                !_hasSensor
                    ? Icons.explore_off_outlined
                    : isAligned
                    ? Icons.check_circle
                    : (_signedOffset > 0
                        ? Icons.rotate_right
                        : Icons.rotate_left),
            tone: isAligned ? HintTone.success : HintTone.neutral,
          ),
        ),
        if (_hasSensor && (_accuracy ?? 0) > 15) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.tr('qibla_calibrate'),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(context, color: tokens.danger),
          ),
        ],
      ],
    );
  }
}

/// The dial: tick marks, cardinal letters, the target zone, and a Kaaba
/// marker sitting on the ring at the qibla bearing.
class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.bezel,
    required this.tick,
    required this.tickStrong,
    required this.label,
    required this.north,
    required this.letters,
    required this.marker,
    required this.markerFace,
    required this.qiblaBearing,
    required this.isAligned,
    required this.fontFamily,
    required this.zone,
  });

  final double bezel;
  final Color tick;
  final Color tickStrong;
  final Color label;
  final Color north;
  final List<String> letters;
  final Color marker;
  final Color markerFace;
  final double qiblaBearing;
  final bool isAligned;
  final String fontFamily;
  final Color zone;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final outer = size.width / 2 - bezel - 6;

    // The target zone: a wedge on the ring the width of "aligned".
    final qiblaAngle = (qiblaBearing - 90) * math.pi / 180;
    const half = QiblaMath.alignedThreshold * math.pi / 180;
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: outer - 14),
      qiblaAngle - half,
      half * 2,
      false,
      Paint()
        ..color = zone
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28,
    );

    // Ticks every 5 degrees; longer every 30; left out where a letter sits.
    for (var deg = 0; deg < 360; deg += 5) {
      if (deg % 90 == 0) {
        continue;
      }
      final major = deg % 30 == 0;
      final angle = (deg - 90) * math.pi / 180;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        centre + dir * outer,
        centre + dir * (outer - (major ? 11 : 6)),
        Paint()
          ..color = major ? tickStrong : tick
          ..strokeWidth = major ? 1.8 : 1.1
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var i = 0; i < letters.length; i++) {
      final angle = -math.pi / 2 + i * math.pi / 2;
      final painter = TextPainter(
        text: TextSpan(
          text: letters[i],
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: i == 0 ? 17 : 14,
            fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600,
            color: i == 0 ? north : label,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final position =
          centre +
          Offset(math.cos(angle), math.sin(angle)) * (outer - 17) -
          Offset(painter.width / 2, painter.height / 2);
      // Keep the letters upright against the dial's own turn? They turn with
      // the dial, like the engraving on a real one.
      painter.paint(canvas, position);
    }

    // The Kaaba sits just inside the ring where the qibla is.
    final markerCentre =
        centre +
        Offset(math.cos(qiblaAngle), math.sin(qiblaAngle)) * (outer - 38);

    if (isAligned) {
      canvas.drawCircle(
        markerCentre,
        24,
        Paint()
          ..color = marker.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    canvas.drawCircle(markerCentre, 15, Paint()..color = marker);

    // A tiny cube with its gold band — the Kaaba, not a dot.
    final cube = Rect.fromCenter(center: markerCentre, width: 14, height: 14);
    canvas
      ..save()
      ..translate(markerCentre.dx, markerCentre.dy)
      ..rotate(qiblaAngle + math.pi / 2)
      ..translate(-markerCentre.dx, -markerCentre.dy)
      ..drawRRect(
        RRect.fromRectAndRadius(cube, const Radius.circular(2.5)),
        Paint()..color = markerFace,
      )
      ..drawRect(
        Rect.fromLTWH(cube.left, cube.top + 3.2, cube.width, 2.4),
        Paint()..color = marker,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(covariant _DialPainter old) =>
      old.qiblaBearing != qiblaBearing ||
      old.marker != marker ||
      old.isAligned != isAligned ||
      old.tick != tick ||
      old.label != label ||
      old.zone != zone ||
      old.letters != letters;
}

/// The needle: a slim blade towards the qibla, a faint tail behind, and a
/// round hub that hides where the two meet.
class _NeedlePainter extends CustomPainter {
  const _NeedlePainter({
    required this.color,
    required this.light,
    required this.tail,
    required this.hub,
    required this.hubRing,
    required this.glow,
  });

  final Color color;
  final Color light;
  final Color tail;
  final Color hub;
  final Color hubRing;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final length = size.height / 2;

    final blade =
        Path()
          ..moveTo(centre.dx, centre.dy - length)
          ..lineTo(centre.dx - 8, centre.dy + 4)
          ..lineTo(centre.dx, centre.dy + 1)
          ..lineTo(centre.dx + 8, centre.dy + 4)
          ..close();
    canvas.drawPath(
      blade,
      Paint()
        ..color = glow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawPath(
      blade,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(centre.dx, centre.dy - length),
          Offset(centre.dx, centre.dy + 4),
          [light, color],
        ),
    );
    // A highlight along one edge: the needle is a lit object, not a sticker.
    canvas.drawLine(
      Offset(centre.dx, centre.dy - length + 6),
      Offset(centre.dx, centre.dy - 2),
      Paint()
        ..color = hub.withValues(alpha: 0.55)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );

    final back =
        Path()
          ..moveTo(centre.dx, centre.dy + length * 0.5)
          ..lineTo(centre.dx - 5.5, centre.dy - 2)
          ..lineTo(centre.dx + 5.5, centre.dy - 2)
          ..close();
    canvas.drawPath(back, Paint()..color = tail);

    canvas
      ..drawCircle(centre, 13, Paint()..color = hub)
      ..drawCircle(
        centre,
        13,
        Paint()
          ..color = hubRing
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..drawCircle(centre, 5.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _NeedlePainter old) =>
      old.color != color || old.glow != glow || old.hub != hub;
}

/// The little notch at the top that the needle is lined up with.
class _PointerPainter extends CustomPainter {
  const _PointerPainter({required this.color, required this.edge});

  final Color color;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final path =
        Path()
          ..moveTo(0, 2)
          ..quadraticBezierTo(size.width / 2, 0, size.width, 2)
          ..lineTo(size.width / 2 + 2, size.height - 3)
          ..quadraticBezierTo(
            size.width / 2,
            size.height,
            size.width / 2 - 2,
            size.height - 3,
          )
          ..close();
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PointerPainter old) =>
      old.color != color || old.edge != edge;
}

class _RipplePainter extends CustomPainter {
  const _RipplePainter({
    required this.t,
    required this.color,
    required this.inner,
    required this.outer,
  });

  final double t;
  final Color color;
  final double inner;
  final double outer;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) {
      return;
    }
    final eased = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      size.center(Offset.zero),
      inner + (outer - inner) * eased,
      Paint()
        ..color = color.withValues(alpha: 0.5 * (1 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5 * (1 - t) + 0.5,
    );
  }

  @override
  bool shouldRepaint(covariant _RipplePainter old) => old.t != t;
}
