import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/share/share_options_sheet.dart';
import '../../../../core/share/share_studio.dart';
import '../../../../core/share/share_style.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../shared/providers/share_style_provider.dart';
import '../widgets/imsakiya_poster.dart';

/// What the studio opens on.
enum ImsakiyaShareMode { month, days, today }

/// Share the Ramadan timetable as a picture: the whole month on one poster,
/// three ten-day cards that read well on a phone, or just today.
class ImsakiyaSharePage extends ConsumerStatefulWidget {
  const ImsakiyaSharePage({
    super.key,
    required this.entries,
    required this.hijriYear,
    required this.hijriMonth,
    required this.locationLabel,
    this.today,
    this.startOn = ImsakiyaShareMode.month,
  });

  /// Every day of the month, times already formatted (Arabic-Indic digits).
  final List<ImsakiyaEntry> entries;
  final int hijriYear;
  final int hijriMonth;
  final String locationLabel;

  /// The Hijri day of the month that is today, when it is in this month.
  final int? today;

  final ImsakiyaShareMode startOn;

  /// Labels in Arabic: the picture is always Arabic, like the other cards.
  static ImsakiyaPosterLabels arabicLabels() {
    String t(String key) => AppLocalizations.translate('ar', key);
    return ImsakiyaPosterLabels(
      title: t('imsakiya'),
      dayNumber: t('ramadan_month'),
      date: t('gregorian'),
      weekday: t('weekday'),
      imsak: t('imsak'),
      fajr: t('fajr'),
      iftar: t('iftar'),
      footer: t('imsakiya_footer'),
      appName: t('app_title'),
    );
  }

  @override
  ConsumerState<ImsakiyaSharePage> createState() => _ImsakiyaSharePageState();
}

class _ImsakiyaSharePageState extends ConsumerState<ImsakiyaSharePage> {
  late ImsakiyaShareMode _mode = widget.startOn;

  ShareSurface get _surface => switch (_mode) {
    ImsakiyaShareMode.month => ShareSurface.imsakiyaMonth,
    ImsakiyaShareMode.days => ShareSurface.imsakiyaDays,
    ImsakiyaShareMode.today => ShareSurface.imsakiyaToday,
  };

  ImsakiyaEntry? get _todayEntry {
    final day = widget.today;
    if (day == null) {
      return null;
    }
    for (final entry in widget.entries) {
      if (entry.hijriDay == day) {
        return entry;
      }
    }
    return null;
  }

  /// Day ranges of the three ten-day cards.
  List<(int, int)> get _tens {
    final last = widget.entries.length;
    return [(1, 10), (11, 20), (21, last)];
  }

  String _tenSubtitle(int index, int from, int to) {
    final days = 'الأيام ${toArabicDigits('$from')}–${toArabicDigits('$to')}';
    if (widget.hijriMonth != 9) {
      return days;
    }
    const names = ['العشر الأول', 'العشر الأوسط', 'العشر الأواخر'];
    return '$days · ${names[index]}';
  }

  List<Widget Function(BuildContext, ShareStyle, ValueChanged<ShareStyle>)>
  get _extras => [
    (context, style, change) {
      final tokens = context.tokens;
      final current = ImsakiyaTableStyle.values.firstWhere(
        (s) => s.name == style.extra('table', 'paper'),
        orElse: () => ImsakiyaTableStyle.paper,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.xs,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              context.tr('imsakiya_table'),
              style: AppTextStyles.caption(
                context,
                color: tokens.inkMuted,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          PillSelector<ImsakiyaTableStyle>(
            value: current,
            onChanged: (v) => change(style.withExtra('table', v.name)),
            options: [
              for (final s in ImsakiyaTableStyle.values)
                PillOption(value: s, label: context.tr(s.labelKey)),
            ],
          ),
        ],
      );
    },
    if (widget.hijriMonth == 9)
      (context, style, change) => AppSwitchTileCompat(
        title: context.tr('imsakiya_odd_nights'),
        value: style.extra('odd', 'on') == 'on',
        onChanged: (v) => change(style.withExtra('odd', v ? 'on' : 'off')),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(shareStyleProvider(_surface));
    final labels = ImsakiyaSharePage.arabicLabels();
    final notifier = ref.read(shareStyleProvider(_surface).notifier);
    final today = _todayEntry;
    final entries = widget.entries;

    final options = ShareOptions(
      ratios:
          _mode == ImsakiyaShareMode.month
              ? const [ShareRatio.story]
              : ShareRatio.stills,
      layouts: const [ShareLayout.centred],
      fonts: false,
      fontSize: false,
      westernDigits: true,
      extra: _extras,
    );

    final cards = switch (_mode) {
      ImsakiyaShareMode.month => [
        ShareStudioCard(
          fileName: 'imsakiya_${widget.hijriYear}.png',
          build:
              (context, s) => ImsakiyaPoster(
                entries: entries,
                hijriYear: widget.hijriYear,
                hijriMonth: widget.hijriMonth,
                locationLabel: widget.locationLabel,
                labels: labels,
                style: s,
              ),
        ),
      ],
      ImsakiyaShareMode.days => [
        for (var i = 0; i < _tens.length; i++)
          ShareStudioCard(
            fileName: 'imsakiya_${widget.hijriYear}_${i + 1}.png',
            size: style.ratio.size,
            label:
                '${localizeDigits(context, '${_tens[i].$1}')}–${localizeDigits(context, '${_tens[i].$2}')}',
            build:
                (context, s) => ImsakiyaSlide(
                  entries: [
                    for (final e in entries)
                      if (e.hijriDay >= _tens[i].$1 &&
                          e.hijriDay <= _tens[i].$2)
                        e,
                  ],
                  hijriYear: widget.hijriYear,
                  hijriMonth: widget.hijriMonth,
                  locationLabel: widget.locationLabel,
                  labels: labels,
                  style: s,
                  subtitle: _tenSubtitle(i, _tens[i].$1, _tens[i].$2),
                  note:
                      i == 2 && widget.hijriMonth == 9
                          ? '✦ ${labels.oddNights}: ${[21, 23, 25, 27, 29].map((d) => toArabicDigits('$d')).join(' · ')}'
                          : null,
                ),
          ),
      ],
      ImsakiyaShareMode.today => [
        ShareStudioCard(
          fileName: 'imsakiya_today.png',
          size: style.ratio.size,
          build:
              (context, s) => ImsakiyaTodayCard(
                entry: today ?? entries.first,
                hijriYear: widget.hijriYear,
                hijriMonth: widget.hijriMonth,
                locationLabel: widget.locationLabel,
                labels: labels,
                style: s,
              ),
        ),
      ],
    };

    return ShareStudio(
      key: ValueKey(_mode),
      titleKey: 'imsakiya',
      style: style,
      onStyleChanged: notifier.set,
      options: options,
      cards: cards,
      allowClassic: _mode == ImsakiyaShareMode.month,
      layoutMatters: false,
      header: PillSelector<ImsakiyaShareMode>(
        compact: true,
        value: _mode,
        onChanged: (v) => setState(() => _mode = v),
        options: [
          PillOption(
            value: ImsakiyaShareMode.month,
            label: context.tr('imsakiya_mode_month'),
          ),
          PillOption(
            value: ImsakiyaShareMode.days,
            label: context.tr('imsakiya_mode_days'),
          ),
          if (today != null)
            PillOption(
              value: ImsakiyaShareMode.today,
              label: context.tr('imsakiya_mode_today'),
            ),
        ],
      ),
    );
  }
}

/// A switch row that fits in the options panel's column.
class AppSwitchTileCompat extends StatelessWidget {
  const AppSwitchTileCompat({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppSettingsSection(
      children: [
        AppSwitchTile(title: title, value: value, onChanged: onChanged),
      ],
    );
  }
}
