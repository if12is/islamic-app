import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/hijri_service.dart';
import '../../../../core/services/notification_scheduler.dart';
import '../../../../core/services/seasonal_content.dart';
import '../../../../core/services/seasonal_settings.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_seasons.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/seasonal_ornaments.dart';
import '../../../../shared/providers/app_providers.dart';
import 'ramadan_card.dart';

/// The cards a season puts on Home, chosen by one function.
///
/// Every card here is optional furniture for an occasion: it appears with the
/// season and goes with it. Date-bound cards (the odd nights, Arafah, the
/// Tashreeq tracker) hide when a theme is pinned outside its own days, because
/// they would be untrue. Every dua, hadith and ruling printed comes from
/// `SeasonalTexts` — the verified list — and a verse is read from the Qur'an
/// data by number, never retyped.
class SeasonalCardsSection extends ConsumerWidget {
  const SeasonalCardsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(seasonalStateProvider);
    final settings = ref.watch(seasonalSettingsProvider);
    final hijri = ref.watch(seasonalHijriDateProvider);
    final now = ref.watch(seasonalMomentProvider);

    final cards = <Widget>[];

    if (state.active) {
      cards.addAll(_forSeason(state, settings));
    }
    if (settings.mode != SeasonalMode.off) {
      cards.addAll(_optional(settings, hijri, now, state));
    }

    return Column(
      children: [
        for (final card in cards)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: card,
          ),
      ],
    );
  }

  List<Widget> _forSeason(SeasonalState state, SeasonalSettings settings) {
    final phase = state.phase;
    final live = state.counters;

    switch (state.event) {
      case SeasonalEvent.none:
        return const [];

      case SeasonalEvent.ramadan:
        return [
          RamadanCard(phase: phase, offSeason: !live),
          if (live) const _IftarDuaCard(),
          if (live) _KhatmaCard(day: phase.hijriDay),
          if (live) _DailyHadithCard(day: phase.hijriDay),
        ];

      case SeasonalEvent.lastTenNights:
        return [
          RamadanCard(phase: phase, offSeason: !live),
          if (live) _OddNightsCard(phase: phase),
          const _QadrDuaCard(),
          const _QiyamCard(),
          if (live && phase.hijriDay >= 27) const _ZakatFitrCard(),
        ];

      case SeasonalEvent.eidFitr:
        return [
          const _TakbirCard(),
          _EidSunnahCard(phase: phase, adha: false),
          const _EidPrayerCard(),
          const _GreetingCard(),
        ];

      case SeasonalEvent.dhulHijjah:
        return [
          if (live && phase.isArafah) const _ArafahCard(),
          _TakbirCounterCard(phase: phase),
          if (live) _TenDaysCard(day: phase.hijriDay),
          _UdhiyahCard(enabled: settings.udhiyah),
        ];

      case SeasonalEvent.eidAdha:
        return [
          const _AdhaScheduleCard(),
          _TashreeqTrackerCard(phase: phase),
          const _NoFastCard(),
          _EidSunnahCard(phase: phase, adha: true),
          const _GreetingCard(),
        ];
    }
  }

  List<Widget> _optional(
    SeasonalSettings settings,
    ({int year, int month, int day}) hijri,
    DateTime now,
    SeasonalState state,
  ) {
    final cards = <Widget>[];
    // Sha'ban: the last ten days, counting down to Ramadan.
    if (settings.chipOn(SeasonalChip.shaban) &&
        hijri.month == 8 &&
        hijri.day >= 20) {
      cards.add(_ShabanCard(day: hijri.day));
    }
    // Ashura: the 9th and 10th of Muharram.
    if (settings.chipOn(SeasonalChip.ashura) &&
        hijri.month == 1 &&
        (hijri.day == 9 || hijri.day == 10)) {
      cards.add(const _AshuraCard());
    }
    // White days: the 13th–15th, but not in Ramadan (every day is fasted).
    if (settings.chipOn(SeasonalChip.whiteDays) &&
        hijri.month != 9 &&
        HijriService.isWhiteDay(hijri.day)) {
      cards.add(const _WhiteDaysCard());
    }
    // Six of Shawwal: from the 4th (after the three days of Eid) to month end.
    if (settings.chipOn(SeasonalChip.sixShawwal) &&
        hijri.month == 10 &&
        hijri.day >= 4) {
      cards.add(_SixShawwalCard(year: hijri.year));
    }
    if (settings.chipOn(SeasonalChip.friday) &&
        now.weekday == DateTime.friday) {
      cards.add(const _FridayCard());
    }
    return cards;
  }
}

// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------

/// The season's palette for the mode on screen.
SeasonalModePalette _mode(BuildContext context, SeasonalEvent event) {
  final palette = SeasonalTheme.paletteFor(event) ?? SeasonalPalette.ramadan;
  return palette.of(dark: context.tokens.isDark);
}

enum _Band { khayamiya, geometric, bunting, none }

/// A season card: a surface, an optional ornamental band across its top, a
/// title row and whatever the card says.
class _SeasonCard extends StatelessWidget {
  const _SeasonCard({
    required this.title,
    required this.child,
    this.trailing,
    this.band = _Band.none,
    this.event = SeasonalEvent.ramadan,
    this.accent,
    this.onTap,
  });

  final String title;
  final Widget? trailing;
  final Widget child;
  final _Band band;
  final SeasonalEvent event;
  final Color? accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final mode = _mode(context, event);
    final hasBand = band != _Band.none;

    return Stack(
      children: [
        AppCard(
          accent: accent,
          onTap: onTap,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            hasBand ? 26 : AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: AppTextStyles.display(
                        context,
                        fontSize: 17,
                        color: tokens.ink,
                      ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              child,
            ],
          ),
        ),
        if (hasBand)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 14,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.lg),
                  ),
                  child: CustomPaint(
                    painter: _BandPainter(
                      band,
                      mode.goldInk,
                      mode.accent2,
                      mode.accent3,
                      mode.goldBright,
                      mode.accent4,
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

class _BandPainter extends CustomPainter {
  _BandPainter(
    this.band,
    this.gold,
    this.accent,
    this.accent3,
    this.bright,
    this.accent4,
  );

  final _Band band;
  final Color gold;
  final Color accent;
  final Color accent3;
  final Color bright;
  final Color accent4;

  @override
  void paint(Canvas canvas, Size size) {
    switch (band) {
      case _Band.none:
        return;
      case _Band.khayamiya:
        Orn.khayamiya(canvas, size.width, 12);
      case _Band.geometric:
        Orn.geoBorder(canvas, size.width, gold, op: 0.7, h: 12);
      case _Band.bunting:
        Orn.bunting(
          canvas,
          size.width,
          1,
          6,
          [accent, bright, accent3, accent4],
          n: (size.width / 18).round(),
          fw: 14,
          fh: 9,
          wire: null,
        );
    }
  }

  @override
  bool shouldRepaint(_BandPainter old) =>
      old.band != band || old.gold != gold || old.accent != accent;
}

/// A small tinted label, the "chip" of the mock-ups.
class _Pill extends StatelessWidget {
  const _Pill(this.label, {this.strong = false});

  final String label;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color:
            strong
                ? tokens.gold.withValues(alpha: 0.26)
                : tokens.brandSoft.withValues(alpha: 0.8),
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        label,
        style: AppTextStyles.caption(
          context,
          fontSize: 12,
          height: 1.4,
          color: strong ? tokens.goldInk : tokens.ink,
        ).copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// One verified text: the Arabic, a translation in the English interface, and
/// its source and grading when it is a hadith or du'a.
class _Verified extends StatelessWidget {
  const _Verified(this.id, {this.size = 21, this.center = true, this.copy});

  final String id;
  final double size;
  final bool center;

  /// Shows a copy button.
  final bool? copy;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = SeasonalTexts.get(id);
    final lang = Localizations.localeOf(context).languageCode;
    final align = center ? TextAlign.center : TextAlign.start;

    return Column(
      crossAxisAlignment:
          center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          text.ar,
          textAlign: align,
          textDirection: TextDirection.rtl,
          style: AppTextStyles.quran(
            context,
            fontSize: size,
            height: 1.9,
            color: tokens.ink,
          ),
        ),
        if (lang != 'ar') ...[
          const SizedBox(height: 2),
          Text(
            text.en,
            textAlign: align,
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ],
        if (text.gradeLabel(lang) != null || text.plainLabel(lang) != null) ...[
          const SizedBox(height: 4),
          Text(
            text.gradeLabel(lang) ?? text.plainLabel(lang)!,
            textAlign: align,
            style: AppTextStyles.caption(
              context,
              fontSize: 12,
              height: 1.5,
              color: tokens.goldInk,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ],
        if (text.attribution != null) ...[
          Text(
            text.attribution!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
            textDirection: TextDirection.ltr,
            style: AppTextStyles.caption(
              context,
              fontSize: 11,
              height: 1.5,
              color: tokens.inkFaint,
            ),
          ),
        ],
        if (copy ?? false)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppGlassButton(
              style: AppButtonStyle.quiet,
              icon: Icons.copy_rounded,
              label: context.tr('copy'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text.ar));
                if (context.mounted) {
                  AppToast.show(context, context.tr('seasoncard_copied'));
                }
              },
            ),
          ),
      ],
    );
  }
}

String _n(BuildContext context, num value) =>
    localizeDigits(context, value.toString());

String _clock(BuildContext context, DateTime time) =>
    NotificationPlanner.formatClock(
      time,
      Localizations.localeOf(context).languageCode,
    );

Widget _note(BuildContext context, String text) => Text(
  text,
  style: AppTextStyles.caption(context, color: context.tokens.inkMuted),
);

// ---------------------------------------------------------------------------
// Ramadan
// ---------------------------------------------------------------------------

/// Iftar du'a: shown from half an hour after the maghrib, when it is said.
class _IftarDuaCard extends ConsumerWidget {
  const _IftarDuaCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final times = ref.watch(seasonalDayTimesProvider);
    final now = ref.watch(seasonalMomentProvider);
    // Said after breaking the fast: from maghrib + 30 minutes until fajr.
    final due =
        times != null &&
        (now.isAfter(times.maghrib.add(const Duration(minutes: 30))) ||
            now.isBefore(times.fajr));
    if (!due) {
      return const SizedBox.shrink();
    }
    return _SeasonCard(
      title: context.tr('seasoncard_iftar_dua'),
      event: SeasonalEvent.ramadan,
      trailing: Icon(
        Icons.notifications_none_rounded,
        size: 19,
        color: context.tokens.goldInk,
      ),
      child: const _Verified('ram_iftar_dua', size: 22, copy: true),
    );
  }
}

/// A khatma in Ramadan is about twenty pages a day on a 604-page mushaf: a
/// computed pace, not a ruling.
class _KhatmaCard extends StatelessWidget {
  const _KhatmaCard({required this.day});

  final int day;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final progress = (day / 30).clamp(0.0, 1.0);
    return _SeasonCard(
      title: context.tr('seasoncard_khatma'),
      child: Row(
        children: [
          SizedBox(
            width: 68,
            height: 68,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 68,
                  height: 68,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    color: tokens.gold,
                    backgroundColor: tokens.groundAlt,
                  ),
                ),
                Text(
                  _n(context, day),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 21,
                    color: tokens.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _note(context, context.tr('seasoncard_khatma_hint')),
                const SizedBox(height: AppSpacing.sm),
                _Pill(context.tr('seasoncard_khatma_pace'), strong: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One verified Ramadan hadith a day, rotating.
class _DailyHadithCard extends StatelessWidget {
  const _DailyHadithCard({required this.day});

  final int day;

  @override
  Widget build(BuildContext context) {
    final ids = SeasonalTexts.ramadanDaily;
    final id = ids[(day - 1).clamp(0, 29) % ids.length];
    return _SeasonCard(
      title: context.tr('seasoncard_hadith_today'),
      event: SeasonalEvent.ramadan,
      child: _Verified(id, size: 19),
    );
  }
}

// ---------------------------------------------------------------------------
// The last ten nights
// ---------------------------------------------------------------------------

class _OddNightsCard extends StatelessWidget {
  const _OddNightsCard({required this.phase});

  final SeasonalPhase phase;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    const nights = [21, 23, 25, 27, 29];
    return _SeasonCard(
      title: context.tr('seasoncard_odd_nights'),
      event: SeasonalEvent.lastTenNights,
      band: _Band.geometric,
      trailing:
          phase.oddNight
              ? _Pill(
                context
                    .tr('seasoncard_tonight')
                    .replaceAll('{n}', _n(context, phase.hijriDay)),
                strong: true,
              )
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final n in nights)
                Column(
                  children: [
                    Icon(
                      n < phase.hijriDay
                          ? Icons.star_rounded
                          : (n == phase.hijriDay
                              ? Icons.auto_awesome_rounded
                              : Icons.star_outline_rounded),
                      color:
                          n <= phase.hijriDay
                              ? tokens.goldInk
                              : tokens.inkFaint,
                      size: n == phase.hijriDay ? 30 : 24,
                    ),
                    Text(
                      _n(context, n),
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 11,
                        color:
                            n == phase.hijriDay ? tokens.ink : tokens.inkMuted,
                      ).copyWith(
                        fontWeight:
                            n == phase.hijriDay
                                ? FontWeight.w800
                                : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // Both halves of the wording: seek it in the odd nights — and the
          // 27th is only the likeliest, never certain.
          const _Verified('lt_odd', size: 18),
          const SizedBox(height: AppSpacing.sm),
          const _Verified('lt_27', size: 17),
        ],
      ),
    );
  }
}

class _QadrDuaCard extends StatelessWidget {
  const _QadrDuaCard();

  @override
  Widget build(BuildContext context) {
    return _SeasonCard(
      title: context.tr('seasoncard_qadr_dua'),
      event: SeasonalEvent.lastTenNights,
      band: _Band.geometric,
      trailing: Icon(
        Icons.star_rounded,
        size: 19,
        color: context.tokens.goldInk,
      ),
      child: const _Verified('lt_qadr_dua', size: 24, copy: true),
    );
  }
}

/// The last third of tonight, computed from the maghrib to the next fajr.
class _QiyamCard extends ConsumerWidget {
  const _QiyamCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final times = ref.watch(seasonalDayTimesProvider);
    final now = ref.watch(seasonalMomentProvider);
    final start = times?.lastThirdStart(now);

    return _SeasonCard(
      title: context.tr('seasoncard_qiyam'),
      event: SeasonalEvent.lastTenNights,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.nightlight_round, color: tokens.goldInk, size: 30),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  start == null
                      ? context.tr('seasoncard_qiyam_unknown')
                      : context
                          .tr('seasoncard_qiyam_starts')
                          .replaceAll('{time}', _clock(context, start)),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 17,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          _note(context, context.tr('seasoncard_qiyam_hint')),
          const SizedBox(height: AppSpacing.sm),
          const _Verified('lt_last_third', size: 16, center: false),
        ],
      ),
    );
  }
}

class _ZakatFitrCard extends StatelessWidget {
  const _ZakatFitrCard();

  @override
  Widget build(BuildContext context) {
    return _SeasonCard(
      title: context.tr('seasoncard_zakat'),
      event: SeasonalEvent.lastTenNights,
      child: const Column(
        children: [
          _Verified('zf_before_prayer', size: 17),
          SizedBox(height: AppSpacing.sm),
          _Verified('zf_early', size: 17),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Eid
// ---------------------------------------------------------------------------

class _TakbirCard extends StatelessWidget {
  const _TakbirCard();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _SeasonCard(
      title: context.tr('seasoncard_takbir'),
      event: SeasonalEvent.eidFitr,
      band: _Band.bunting,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Verified('ef_takbir_ibnmasud', size: 21, copy: true),
          const SizedBox(height: AppSpacing.sm),
          Text(
            SeasonalTexts.get('ef_takbir_timing').ar,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

/// The sunnah checklist of the day of Eid, ticked by tapping. Each tick is
/// remembered for that Hijri year and Eid; the details sheet shows every
/// verified text behind the list.
class _EidSunnahCard extends StatefulWidget {
  const _EidSunnahCard({required this.phase, required this.adha});

  final SeasonalPhase phase;
  final bool adha;

  @override
  State<_EidSunnahCard> createState() => _EidSunnahCardState();
}

class _EidSunnahCardState extends State<_EidSunnahCard> {
  static const _fitr = [
    ('ghusl', 'ef_ghusl_athar'),
    ('clothes', 'ef_clothes'),
    ('dates', 'ef_dates'),
    ('zakat', 'zf_before_prayer'),
    ('route', 'ef_route'),
    ('greet', 'ef_greeting'),
  ];
  static const _adha = [
    ('ghusl', 'ef_ghusl_athar'),
    ('clothes', 'ef_clothes'),
    ('eat', 'ef_eat_before_pray'),
    ('route', 'ef_route'),
    ('greet', 'ef_greeting'),
  ];

  String _key(String id) =>
      'seasonal_sunnah_${widget.adha ? 'adha' : 'fitr'}_${widget.phase.hijriYear}_$id';

  bool _done(String id) => appPreferences.getBool(_key(id)) ?? false;

  Future<void> _toggle(String id) async {
    await appPreferences.setBool(_key(id), !_done(id));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final items = widget.adha ? _adha : _fitr;
    final done = items.where((i) => _done(i.$1)).length;
    final event = widget.adha ? SeasonalEvent.eidAdha : SeasonalEvent.eidFitr;

    return _SeasonCard(
      title: context.tr('seasoncard_sunnah'),
      event: event,
      trailing: _Pill(
        context
            .tr('seasoncard_of')
            .replaceAll('{a}', _n(context, done))
            .replaceAll('{b}', _n(context, items.length)),
      ),
      child: Column(
        children: [
          for (final (id, textId) in items)
            InkWell(
              borderRadius: AppRadii.smAll,
              onTap: () => _toggle(id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: AppMotion.fast,
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _done(id) ? tokens.brand : Colors.transparent,
                        border: Border.all(
                          color: _done(id) ? tokens.brand : tokens.inkFaint,
                          width: 1.8,
                        ),
                      ),
                      child:
                          _done(id)
                              ? Icon(
                                Icons.check_rounded,
                                size: 14,
                                color:
                                    tokens.isDark
                                        ? tokens.ground
                                        : tokens.surfaceRaised,
                              )
                              : null,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        context.tr('seasoncard_sunnah_$id'),
                        style: AppTextStyles.body(
                          context,
                          fontSize: 14,
                          color: tokens.ink,
                        ).copyWith(
                          decoration:
                              _done(id) ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: context.tr('seasoncard_details'),
                      icon: Icon(
                        Icons.info_outline_rounded,
                        size: 19,
                        color: tokens.inkFaint,
                      ),
                      onPressed:
                          () => AppSheet.show<void>(
                            context: context,
                            title: context.tr('seasoncard_sunnah_$id'),
                            builder:
                                (_) => _Verified(textId, size: 20, copy: true),
                          ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The Eid prayer: about fifteen minutes after sunrise — labelled as an
/// approximation, because mosques differ.
class _EidPrayerCard extends ConsumerWidget {
  const _EidPrayerCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final times = ref.watch(seasonalDayTimesProvider);
    final prayer = times?.sunrise.add(const Duration(minutes: 15));

    return _SeasonCard(
      title: context.tr('seasoncard_eid_prayer'),
      event: SeasonalEvent.eidFitr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.mosque_rounded, color: tokens.brand, size: 34),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  prayer == null
                      ? context.tr('seasoncard_eid_prayer_unknown')
                      : context
                          .tr('seasoncard_eid_prayer_at')
                          .replaceAll('{time}', _clock(context, prayer)),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 20,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          _note(context, context.tr('seasoncard_eid_prayer_hint')),
          const SizedBox(height: AppSpacing.sm),
          const _Verified('ef_prayer_time', size: 16, center: false),
        ],
      ),
    );
  }
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _SeasonCard(
      title: context.tr('seasoncard_greeting'),
      event: SeasonalEvent.eidFitr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Verified('ef_greeting', size: 24),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppGlassButton(
              style: AppButtonStyle.quiet,
              icon: Icons.copy_rounded,
              label: context.tr('copy'),
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: SeasonalTexts.get('ef_greeting').ar),
                );
                if (context.mounted) {
                  AppToast.show(context, context.tr('seasoncard_copied'));
                }
              },
            ),
          ),
          Text(
            context.tr('seasoncard_greeting_hint'),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dhul-Hijjah
// ---------------------------------------------------------------------------

/// A tap-to-count takbir ring for the ten days, remembered per day.
class _TakbirCounterCard extends StatefulWidget {
  const _TakbirCounterCard({required this.phase});

  final SeasonalPhase phase;

  @override
  State<_TakbirCounterCard> createState() => _TakbirCounterCardState();
}

class _TakbirCounterCardState extends State<_TakbirCounterCard> {
  static const int goal = 100;

  String get _key =>
      'seasonal_takbir_${widget.phase.hijriYear}_${widget.phase.hijriMonth}_${widget.phase.hijriDay}';

  int get _count => appPreferences.getInt(_key) ?? 0;

  Future<void> _tap() async {
    HapticFeedback.selectionClick();
    await appPreferences.setInt(_key, _count + 1);
    setState(() {});
  }

  Future<void> _reset() async {
    await appPreferences.setInt(_key, 0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final progress = (_count / goal).clamp(0.0, 1.0);
    return _SeasonCard(
      title: context.tr('seasoncard_takbir_counter'),
      event: SeasonalEvent.dhulHijjah,
      trailing:
          _count == 0
              ? null
              : AppIconButton(
                icon: Icons.restart_alt_rounded,
                tooltip: context.tr('reset'),
                size: 40,
                flat: true,
                onPressed: _reset,
              ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: context.tr('seasoncard_takbir_counter'),
            child: GestureDetector(
              onTap: _tap,
              child: SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 92,
                      height: 92,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 9,
                        strokeCap: StrokeCap.round,
                        color: tokens.gold,
                        backgroundColor: tokens.groundAlt,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _n(context, _count),
                          style: AppTextStyles.display(
                            context,
                            fontSize: 28,
                            height: 1.1,
                            color: tokens.ink,
                          ),
                        ),
                        Text(
                          context
                              .tr('seasoncard_of_goal')
                              .replaceAll('{n}', _n(context, goal)),
                          style: AppTextStyles.caption(
                            context,
                            fontSize: 10,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  SeasonalTexts.get('ef_takbir_ibnmasud').ar,
                  textDirection: TextDirection.rtl,
                  style: AppTextStyles.quran(
                    context,
                    fontSize: 16,
                    height: 1.9,
                    color: tokens.ink,
                  ),
                ),
                _note(context, context.tr('seasoncard_takbir_counter_hint')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TenDaysCard extends StatelessWidget {
  const _TenDaysCard({required this.day});

  final int day;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _SeasonCard(
      title: context.tr('seasoncard_ten_days'),
      event: SeasonalEvent.dhulHijjah,
      trailing: Text(
        context.tr('seasoncard_day_n').replaceAll('{n}', _n(context, day)),
        style: AppTextStyles.caption(context, color: tokens.inkMuted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var d = 1; d <= 10; d++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      children: [
                        Container(
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color:
                                d < day
                                    ? tokens.gold.withValues(alpha: 0.35)
                                    : d == day
                                    ? tokens.gold
                                    : d == 10
                                    ? tokens.brandSoft
                                    : tokens.groundAlt,
                            border:
                                d == 9 && d != day
                                    ? Border.all(color: tokens.gold, width: 1.6)
                                    : null,
                          ),
                          child: Text(
                            _n(context, d),
                            style: AppTextStyles.caption(
                              context,
                              fontSize: 13,
                              height: 1.2,
                              color:
                                  d == day
                                      ? tokens.onGold
                                      : (d < day
                                          ? tokens.goldInk
                                          : tokens.inkMuted),
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        SizedBox(
                          height: 14,
                          child: Text(
                            d == 9
                                ? context.tr('seasoncard_arafah_short')
                                : d == 10
                                ? context.tr('seasoncard_eid_short')
                                : '',
                            style: AppTextStyles.caption(
                              context,
                              fontSize: 9,
                              height: 1.4,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const _Verified('dh_best_days', size: 16, center: false),
          const SizedBox(height: AppSpacing.sm),
          const _Verified('dh_aisha_no_ten', size: 16, center: false),
        ],
      ),
    );
  }
}

/// The udhiyah note, opt-in and off by default, stating the scholarly
/// difference instead of ruling on it.
class _UdhiyahCard extends ConsumerWidget {
  const _UdhiyahCard({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final text = SeasonalTexts.get('dh_udhiyah_hair');
    return _SeasonCard(
      title: context.tr('seasoncard_udhiyah'),
      event: SeasonalEvent.dhulHijjah,
      trailing: AppSwitch(
        value: enabled,
        semanticLabel: context.tr('seasoncard_udhiyah_intend'),
        onChanged:
            (v) => ref.read(seasonalSettingsProvider.notifier).setUdhiyah(v),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 44,
                height: 36,
                child: CustomPaint(painter: _SheepPainter(tokens.inkMuted)),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  context.tr('seasoncard_udhiyah_intend'),
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: AppSpacing.sm),
            const _Verified('dh_udhiyah_hair', size: 17),
            if (text.grading.length > 1) ...[
              const SizedBox(height: AppSpacing.xs),
              _note(context, context.tr('seasoncard_udhiyah_differ')),
            ],
          ] else
            _note(context, context.tr('seasoncard_udhiyah_off')),
        ],
      ),
    );
  }
}

class _SheepPainter extends CustomPainter {
  _SheepPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width * 0.6, size.height * 0.4);
    Orn.sheep(
      canvas,
      0,
      0,
      size.height * 0.34,
      wool: color.withValues(alpha: 0.35),
      head: color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheepPainter old) => old.color != color;
}

class _ArafahCard extends StatelessWidget {
  const _ArafahCard();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _SeasonCard(
      title: context.tr('seasoncard_arafah'),
      event: SeasonalEvent.dhulHijjah,
      band: _Band.geometric,
      trailing: const _Pill('٩', strong: true),
      child: Column(
        children: [
          const _Verified('dh_arafah_dua', size: 19, copy: true),
          const SizedBox(height: AppSpacing.sm),
          const _Verified('dh_arafah_fast', size: 17),
          const SizedBox(height: AppSpacing.sm),
          Text(
            SeasonalTexts.get('dh_arafah_date').ar,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Eid al-Adha
// ---------------------------------------------------------------------------

class _AdhaScheduleCard extends ConsumerWidget {
  const _AdhaScheduleCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final times = ref.watch(seasonalDayTimesProvider);
    final prayer = times?.sunrise.add(const Duration(minutes: 15));
    final lang = Localizations.localeOf(context).languageCode;
    final ref22 = SeasonalTexts.quran('dh_quran_22_28');

    Widget row(IconData icon, String title, Widget detail) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tokens.gold.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: tokens.goldInk),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14,
                    color: tokens.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                detail,
              ],
            ),
          ),
        ],
      ),
    );

    return _SeasonCard(
      title: context.tr('seasoncard_adha_schedule'),
      event: SeasonalEvent.eidAdha,
      band: _Band.bunting,
      child: Column(
        children: [
          row(
            Icons.mosque_rounded,
            context.tr('seasoncard_eid_prayer'),
            _note(
              context,
              prayer == null
                  ? context.tr('seasoncard_eid_prayer_hint')
                  : '${context.tr('seasoncard_eid_prayer_at').replaceAll('{time}', _clock(context, prayer))} — ${context.tr('seasoncard_eid_prayer_hint')}',
            ),
          ),
          row(
            Icons.cut_rounded,
            context.tr('seasoncard_sacrifice'),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Verified('ea_sacrifice_after', size: 15, center: false),
                const SizedBox(height: 4),
                Text(
                  SeasonalTexts.get('ea_tashreeq_sacrifice').ar,
                  textDirection: TextDirection.rtl,
                  style: AppTextStyles.caption(context, color: tokens.inkMuted),
                ),
              ],
            ),
          ),
          row(
            Icons.volunteer_activism_rounded,
            context.tr('seasoncard_feed'),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ref22.text,
                  textDirection: TextDirection.rtl,
                  style: AppTextStyles.quran(
                    context,
                    fontSize: 16,
                    height: 1.9,
                    color: tokens.ink,
                  ),
                ),
                Text(
                  ref22.label(lang),
                  style: AppTextStyles.caption(context, color: tokens.inkFaint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Takbir after the five prayers, ticked per prayer per day.
class _TashreeqTrackerCard extends StatefulWidget {
  const _TashreeqTrackerCard({required this.phase});

  final SeasonalPhase phase;

  @override
  State<_TashreeqTrackerCard> createState() => _TashreeqTrackerCardState();
}

class _TashreeqTrackerCardState extends State<_TashreeqTrackerCard> {
  static const _prayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

  String _key(String prayer) =>
      'seasonal_tashreeq_${widget.phase.hijriYear}_${widget.phase.hijriDay}_$prayer';

  bool _done(String prayer) => appPreferences.getBool(_key(prayer)) ?? false;

  Future<void> _toggle(String prayer) async {
    await appPreferences.setBool(_key(prayer), !_done(prayer));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final done = _prayers.where(_done).length;
    return _SeasonCard(
      title: context.tr('seasoncard_tashreeq'),
      event: SeasonalEvent.eidAdha,
      trailing: _Pill(
        context
            .tr('seasoncard_of')
            .replaceAll('{a}', _n(context, done))
            .replaceAll('{b}', _n(context, 5)),
        strong: done == 5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final prayer in _prayers)
                AppChip(
                  label: context.tr(prayer),
                  selected: _done(prayer),
                  icon:
                      _done(prayer)
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                  onChanged: (_) => _toggle(prayer),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            SeasonalTexts.get('dh_takbir_muqayyad').ar,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _NoFastCard extends StatelessWidget {
  const _NoFastCard();

  @override
  Widget build(BuildContext context) {
    return _SeasonCard(
      title: context.tr('seasoncard_no_fast'),
      event: SeasonalEvent.eidAdha,
      child: const Column(
        children: [
          _Verified('ea_tashreeq_dhikr', size: 18),
          SizedBox(height: AppSpacing.sm),
          _Verified('ea_no_fast_tashreeq', size: 16),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Optional cards — all off until the user turns them on
// ---------------------------------------------------------------------------

class _ShabanCard extends ConsumerWidget {
  const _ShabanCard({required this.day});

  final int day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(seasonalMomentProvider);
    final offset = ref.watch(
      prayerCalculationSettingsProvider.select((s) => s.hijriOffsetDays),
    );
    final days = HijriService.daysUntil(now, 9, 1, offsetDays: offset);
    return _SeasonCard(
      title: context.tr('seasoncard_shaban'),
      event: SeasonalEvent.ramadan,
      trailing: _Pill(
        context
            .tr('seasoncard_days_to_ramadan')
            .replaceAll('{n}', _n(context, days)),
        strong: true,
      ),
      child: const _Verified('opt_shaban_aisha', size: 16),
    );
  }
}

class _AshuraCard extends StatelessWidget {
  const _AshuraCard();

  @override
  Widget build(BuildContext context) => _SeasonCard(
    title: context.tr('seasoncard_ashura'),
    event: SeasonalEvent.ramadan,
    child: const Column(
      children: [
        _Verified('opt_ashura', size: 17),
        SizedBox(height: AppSpacing.sm),
        _Verified('opt_ashura_ninth', size: 17),
      ],
    ),
  );
}

class _WhiteDaysCard extends StatelessWidget {
  const _WhiteDaysCard();

  @override
  Widget build(BuildContext context) => _SeasonCard(
    title: context.tr('seasoncard_white_days'),
    event: SeasonalEvent.lastTenNights,
    child: const _Verified('opt_whitedays', size: 17),
  );
}

class _SixShawwalCard extends StatefulWidget {
  const _SixShawwalCard({required this.year});

  final int year;

  @override
  State<_SixShawwalCard> createState() => _SixShawwalCardState();
}

class _SixShawwalCardState extends State<_SixShawwalCard> {
  String get _key => 'seasonal_six_shawwal_${widget.year}';

  int get _count => (appPreferences.getInt(_key) ?? 0).clamp(0, 6);

  Future<void> _set(int value) async {
    await appPreferences.setInt(_key, value.clamp(0, 6));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _SeasonCard(
      title: context.tr('seasoncard_six_shawwal'),
      event: SeasonalEvent.eidFitr,
      trailing: _Pill(
        context
            .tr('seasoncard_of')
            .replaceAll('{a}', _n(context, _count))
            .replaceAll('{b}', _n(context, 6)),
        strong: _count == 6,
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 1; i <= 6; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => _set(_count == i ? i - 1 : i),
                    child: Container(
                      height: 34,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i <= _count ? tokens.brand : tokens.groundAlt,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child:
                          i <= _count
                              ? Icon(
                                Icons.check_rounded,
                                size: 18,
                                color:
                                    tokens.isDark
                                        ? tokens.ground
                                        : tokens.surfaceRaised,
                              )
                              : Text(
                                _n(context, i),
                                style: AppTextStyles.caption(
                                  context,
                                  color: tokens.inkMuted,
                                ),
                              ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const _Verified('ef_six_shawwal', size: 16),
        ],
      ),
    );
  }
}

class _FridayCard extends StatelessWidget {
  const _FridayCard();

  @override
  Widget build(BuildContext context) => _SeasonCard(
    title: context.tr('seasoncard_friday'),
    event: SeasonalEvent.dhulHijjah,
    child: const Column(
      children: [
        _Verified('opt_friday_best', size: 16),
        SizedBox(height: AppSpacing.sm),
        _Verified('opt_friday_salawat', size: 16),
        SizedBox(height: AppSpacing.sm),
        _Verified('opt_friday_kahf', size: 16),
      ],
    ),
  );
}
