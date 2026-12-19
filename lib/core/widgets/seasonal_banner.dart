import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../services/seasonal_content.dart';
import '../services/seasonal_theme.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../utils/arabic_numerals.dart';
import 'photo_card_background.dart';
import 'seasonal_banner_art.dart';
import 'seasonal_ornaments.dart';

/// The card that dresses the top of Home during a season.
///
/// A **hybrid**: the season's real photograph, a tint in the season's colours
/// over it, and ornaments drawn on top (see [SeasonalBannerArt]) — lanterns and
/// fairy lights for Ramadan, the star of Qadr for the last ten, bunting and
/// balloons for Fitr, a dawn sun for the first ten of Dhul-Hijjah (and a white
/// noon sun for Arafah), tents, a palm and earth-toned bunting for Adha.
/// Reusing one composition and swapping the palette is what makes seasonal
/// theming feel like a checkbox rather than an occasion; so each season has its
/// own picture and its own drawing.
///
/// Worn off its own days (a theme pinned in July) the banner shows the greeting
/// only — no "day 12 of 30" and no odd-night stars, because they would be
/// untrue.
class SeasonalBanner extends StatelessWidget {
  const SeasonalBanner({
    super.key,
    required this.event,
    this.phase = SeasonalPhase.none,
    this.offSeason = false,
  });

  final SeasonalEvent event;
  final SeasonalPhase phase;

  /// True when the theme is not the calendar's season.
  final bool offSeason;

  /// The design height of the banner, before text scaling.
  static const double baseHeight = 176;

  /// The photograph each season lies on.
  static CardPhoto photoFor(SeasonalEvent event) {
    switch (event) {
      case SeasonalEvent.ramadan:
        return CardPhoto.ramadan;
      case SeasonalEvent.lastTenNights:
        return CardPhoto.night;
      case SeasonalEvent.eidFitr:
        return CardPhoto.eid;
      case SeasonalEvent.dhulHijjah:
      case SeasonalEvent.eidAdha:
        return CardPhoto.dunes;
      case SeasonalEvent.none:
        return CardPhoto.ramadan;
    }
  }

  bool get _arafah =>
      event == SeasonalEvent.dhulHijjah && phase.isArafah && !offSeason;

  bool get _counters => !offSeason && phase.hasDate;

  @override
  Widget build(BuildContext context) {
    final palette = SeasonalTheme.paletteFor(event);
    if (palette == null) {
      return const SizedBox.shrink();
    }

    final tokens = context.tokens;
    final mode = palette.of(dark: tokens.isDark);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final lang = Localizations.localeOf(context).languageCode;

    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.lgAll,
          boxShadow: AppShadows.lift(tokens.ink),
        ),
        child: PhotoCardBackground(
          photo: photoFor(event),
          fallback: [mode.bannerA, mode.bannerB],
          withScrim: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: baseHeight),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: SeasonalBannerPainter(
                          event: event,
                          arafah: _arafah,
                          dark: tokens.isDark,
                          rtl: rtl,
                        ),
                      ),
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, box) {
                    final column = math.min(214.0, box.maxWidth * 0.62);
                    return Align(
                      alignment: AlignmentDirectional.topStart,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: column),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            20,
                            18,
                            6,
                            14,
                          ),
                          child: _text(context, lang, column - 26),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const Color _pillInk = Color(0xFFFFE3A1);

  Widget _text(BuildContext context, String lang, double width) {
    final title = context.tr(
      SeasonalTheme.greetingKey(event, arafah: _arafah),
    );
    final subtitle = context.tr(
      SeasonalTheme.subtitleKey(event, arafah: _arafah),
    );
    final pill = _pillText(context, lang);
    final titleSize = event == SeasonalEvent.ramadan ? 26.0 : 24.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            title,
            maxLines: 1,
            style: AppTextStyles.display(
              context,
              fontSize: titleSize,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: PhotoCardBackground.ink,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption(
            context,
            fontSize: 12,
            height: 1.55,
            color: PhotoCardBackground.ink.withValues(alpha: 0.92),
          ).copyWith(fontWeight: FontWeight.w500),
        ),
        if (pill != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.30),
              borderRadius: AppRadii.pillAll,
            ),
            child: Text(
              pill,
              style: AppTextStyles.caption(
                context,
                fontSize: 12,
                height: 1.5,
                color: _pillInk,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        ..._extra(context, lang, width),
      ],
    );
  }

  String? _pillText(BuildContext context, String lang) {
    if (!_counters) {
      return null;
    }
    String n(int v) => localizeDigits(context, '$v');
    final year = n(phase.hijriYear);
    switch (event) {
      case SeasonalEvent.ramadan:
        return '${n(phase.hijriDay)} ${context.tr('season_month_ramadan')} $year';
      case SeasonalEvent.lastTenNights:
        return phase.oddNight ? context.tr('season_odd_night_pill') : null;
      case SeasonalEvent.eidFitr:
        return '${n(phase.hijriDay)} ${context.tr('season_month_shawwal')} $year';
      case SeasonalEvent.dhulHijjah:
        return _arafah
            ? context.tr('season_arafah_pill').replaceAll(
              '{day}',
              n(phase.hijriDay),
            )
            : context
                .tr('season_ten_day_pill')
                .replaceAll('{day}', n(phase.hijriDay));
      case SeasonalEvent.eidAdha:
        return '${n(phase.hijriDay)} ${context.tr('season_month_dhul_hijjah')} $year';
      case SeasonalEvent.none:
        return null;
    }
  }

  List<Widget> _extra(BuildContext context, String lang, double width) {
    switch (event) {
      case SeasonalEvent.ramadan:
        if (!_counters) {
          return const [];
        }
        return [
          const SizedBox(height: 8),
          SizedBox(
            width: math.min(174, width),
            child: _Segments(
              count: 30,
              lit: phase.hijriDay,
              on: const Color(0xFFF2B33D),
            ),
          ),
        ];
      case SeasonalEvent.dhulHijjah:
        if (!_counters) {
          return const [];
        }
        return [
          const SizedBox(height: 8),
          SizedBox(
            width: math.min(170, width),
            child: _Segments(
              count: 10,
              lit: phase.hijriDay,
              on: _pillInk,
              ring: 8,
            ),
          ),
        ];
      case SeasonalEvent.lastTenNights:
        if (!_counters) {
          return const [];
        }
        return [
          SizedBox(
            width: math.min(170, width),
            height: 44,
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _OddNightsPainter(
                  tonight: phase.oddNight ? phase.hijriDay : 0,
                  today: phase.hijriDay,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                  digits:
                      (n) => localizeDigits(context, '$n'),
                  textStyle: AppTextStyles.caption(context, fontSize: 9.5),
                ),
              ),
            ),
          ),
        ];
      case SeasonalEvent.eidFitr:
        return [
          const SizedBox(height: 8),
          Text(
            SeasonalTexts.get('ef_takbir_ibnmasud').ar,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(
              context,
              fontSize: 11.5,
              height: 1.6,
              color: const Color(0xFFFFE9B0),
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ];
      case SeasonalEvent.eidAdha:
      case SeasonalEvent.none:
        return const [];
    }
  }
}

/// The thirty (or ten) day segments under the Ramadan and Dhul-Hijjah banners.
/// Decorative: the day is also written in the pill.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.count,
    required this.lit,
    required this.on,
    this.ring,
  });

  final int count;
  final int lit;
  final Color on;

  /// Zero-based index drawn with a ring (the day of Arafah).
  final int? ring;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 7,
        child: Row(
          children: [
            for (var i = 0; i < count; i++)
              Expanded(
                child: Container(
                  margin: EdgeInsetsDirectional.only(
                    end: i == count - 1 ? 0 : 1.4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        i < lit
                            ? on
                            : PhotoCardBackground.ink.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(2),
                    border:
                        ring == i
                            ? Border.all(
                              color: PhotoCardBackground.ink,
                              width: 1.2,
                            )
                            : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Five odd-night stars on a shallow arc: nights past are solid gold, tonight
/// glows with a bold number, the nights to come are dim outlines. The night
/// numbers are written too, so the picture carries no meaning on its own.
class _OddNightsPainter extends CustomPainter {
  _OddNightsPainter({
    required this.tonight,
    required this.today,
    required this.rtl,
    required this.digits,
    required this.textStyle,
  });

  /// The odd night being lived, or 0 on an even night.
  final int tonight;
  final int today;
  final bool rtl;
  final String Function(int) digits;
  final TextStyle textStyle;

  @override
  void paint(Canvas canvas, Size size) {
    const nights = [21, 23, 25, 27, 29];
    final w = size.width;
    for (var i = 0; i < nights.length; i++) {
      final n = nights[i];
      final step = (w - 24) / 4;
      final x = rtl ? w - 12 - i * step : 12 + i * step;
      final y = 10 + (i - 2).abs() * 4.5;
      final now = n == tonight;
      final past = n < today && !now;
      if (now) {
        Orn.glow(canvas, Offset(x, y), 13, const Color(0xFFFFE29E), from: 0.8);
        Orn.star8(canvas, x, y, 8, const Color(0xFFFFE29E));
      } else if (past) {
        Orn.star8(canvas, x, y, 5.5, const Color(0xFFF2B33D), opacity: 0.95);
      } else {
        Orn.star8(
          canvas,
          x,
          y,
          5.5,
          const Color(0x2EFFFFFF),
          stroke: const Color(0x73FFFFFF),
          strokeWidth: 0.8,
        );
      }
      final painter = TextPainter(
        text: TextSpan(
          text: digits(n),
          style: textStyle.copyWith(
            color: Colors.white.withValues(alpha: now ? 1 : 0.7),
            fontWeight: now ? FontWeight.w800 : FontWeight.w500,
            height: 1,
          ),
        ),
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(x - painter.width / 2, y + 14));
    }
  }

  @override
  bool shouldRepaint(_OddNightsPainter old) =>
      old.tonight != tonight || old.today != today || old.rtl != rtl;
}
