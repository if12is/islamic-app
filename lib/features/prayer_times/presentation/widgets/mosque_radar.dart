import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../domain/nearby_mosque.dart';

/// The mosques around you as a plan, when there is no map to put them on.
///
/// You are the dot in the middle, north is up, each ring is a third of the
/// search radius and every mosque sits at its true bearing and distance. It
/// is drawn from the same list as the rows underneath, so it needs no key, no
/// network and no WebView — it works on the web and with the map switched
/// off — and it answers the one thing a list cannot: which way to walk.
class MosqueRadar extends StatelessWidget {
  const MosqueRadar({
    super.key,
    required this.mosques,
    required this.radiusMetres,
  });

  final List<NearbyMosque> mosques;
  final int radiusMetres;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final nearest =
        mosques.isEmpty
            ? null
            : mosques.reduce(
              (a, b) => a.distanceMetres <= b.distanceMetres ? a : b,
            );

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320, maxHeight: 320),
          child: AspectRatio(
            aspectRatio: 1,
            child: TweenAnimationBuilder<double>(
              key: ValueKey('${mosques.length}-$radiusMetres'),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder:
                  (context, t, _) => CustomPaint(
                    painter: _RadarPainter(
                      t: t,
                      mosques: mosques,
                      nearest: nearest,
                      radiusMetres: radiusMetres,
                      ring: tokens.line,
                      wash: tokens.brand,
                      dot: tokens.brand,
                      musalla: tokens.inkMuted,
                      accent: tokens.gold,
                      you: tokens.ink,
                      label: tokens.inkMuted,
                      north: tokens.danger,
                      fontFamily: AppTextStyles.bodyFamily,
                      ringLabels: [
                        for (var i = 1; i <= 3; i++)
                          localizeDigits(
                            context,
                            _distance(context, radiusMetres * i / 3),
                          ),
                      ],
                      northLabel: context.tr('prayer_radar_north'),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }

  static String _distance(BuildContext context, double metres) {
    if (metres < 1000) {
      return '${(metres / 10).round() * 10} ${context.tr('unit_metre')}';
    }
    final km = metres / 1000;
    final text =
        km == km.roundToDouble() ? '${km.round()}' : km.toStringAsFixed(1);
    return '$text ${context.tr('unit_km')}';
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({
    required this.t,
    required this.mosques,
    required this.nearest,
    required this.radiusMetres,
    required this.ring,
    required this.wash,
    required this.dot,
    required this.musalla,
    required this.accent,
    required this.you,
    required this.label,
    required this.north,
    required this.fontFamily,
    required this.ringLabels,
    required this.northLabel,
  });

  final double t;
  final List<NearbyMosque> mosques;
  final NearbyMosque? nearest;
  final int radiusMetres;
  final Color ring;
  final Color wash;
  final Color dot;
  final Color musalla;
  final Color accent;
  final Color you;
  final Color label;
  final Color north;
  final String fontFamily;
  final List<String> ringLabels;
  final String northLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 14;

    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [wash.withValues(alpha: 0.16), wash.withValues(alpha: 0.02)],
        ).createShader(Rect.fromCircle(center: centre, radius: radius)),
    );

    for (var i = 1; i <= 3; i++) {
      final r = radius * i / 3;
      canvas.drawCircle(
        centre,
        r,
        Paint()
          ..color = ring.withValues(alpha: i == 3 ? 0.95 : 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == 3 ? 1.4 : 1,
      );
      final painter = TextPainter(
        text: TextSpan(
          text: ringLabels[i - 1],
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 10.5,
            color: label,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // Along the 45 degree line, clear of the dots' favourite directions.
      final at =
          centre + Offset(math.cos(math.pi / 4), -math.sin(math.pi / 4)) * r;
      painter.paint(canvas, at - Offset(painter.width / 2, painter.height + 2));
    }

    // Cross hairs.
    final cross =
        Paint()
          ..color = ring.withValues(alpha: 0.5)
          ..strokeWidth = 1;
    canvas
      ..drawLine(centre - Offset(radius, 0), centre + Offset(radius, 0), cross)
      ..drawLine(centre - Offset(0, radius), centre + Offset(0, radius), cross);

    final north0 = TextPainter(
      text: TextSpan(
        text: northLabel,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: 11,
          color: north,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    north0.paint(
      canvas,
      Offset(
        centre.dx - north0.width / 2,
        centre.dy - radius - north0.height - 1,
      ),
    );

    final scale = radiusMetres <= 0 ? 0.0 : radius / radiusMetres;
    for (final m in mosques) {
      final d = math.min(m.distanceMetres, radiusMetres.toDouble());
      final angle = (m.bearing - 90) * math.pi / 180;
      final at =
          centre + Offset(math.cos(angle), math.sin(angle)) * (d * scale * t);
      final isNearest = identical(m, nearest);
      final colour = m.isMusalla ? musalla : dot;

      if (isNearest) {
        canvas.drawCircle(
          at,
          12,
          Paint()
            ..color = accent.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawCircle(
          at,
          8.5,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      canvas.drawCircle(at, isNearest ? 5.5 : 4.5, Paint()..color = colour);
    }

    // You.
    canvas
      ..drawCircle(centre, 12, Paint()..color = you.withValues(alpha: 0.12))
      ..drawCircle(centre, 6, Paint()..color = you)
      ..drawCircle(
        centre,
        6,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.t != t ||
      old.mosques != mosques ||
      old.radiusMetres != radiusMetres ||
      old.dot != dot ||
      old.ring != ring;
}
