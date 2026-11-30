import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_section.dart';
import '../../data/prayer_log_store.dart';
import 'prayer_log_sheet.dart';

/// Today's five, tapped once each to record how they were prayed.
///
/// It keeps no score and shows no red. A prayer made up late still reads as
/// prayed, because it was — an app that marked it as a failure would be both
/// wrong and the sort of thing that makes people stop opening it.
class PrayerLogCard extends StatefulWidget {
  const PrayerLogCard({super.key});

  @override
  State<PrayerLogCard> createState() => _PrayerLogCardState();
}

class _PrayerLogCardState extends State<PrayerLogCard> {
  SharedPreferences? _prefs;
  PrayerDay? _today;
  PrayerLogSummary _summary = PrayerLogSummary.empty;

  @override
  void initState() {
    super.initState();
    // A prayer logged from its reminder has to show here too, and this card
    // lives on in the tab stack long after it first read the log.
    PrayerLogStore.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    PrayerLogStore.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _prefs = prefs;
      _today = PrayerLogStore.read(prefs, DateTime.now());
      _summary = PrayerLogStore.summarise(prefs, days: 30);
    });
  }

  Future<void> _cycle(String prayerId) async {
    final prefs = _prefs;
    final day = _today;
    if (prefs == null || day == null) {
      return;
    }

    HapticFeedback.selectionClick();
    final next = PrayerLogStore.next(day.recordFor(prayerId));
    // Through the sheet's writer, so logging here also stops the reminders
    // that would otherwise go on asking about this prayer.
    await PrayerLogSheet.record(
      prefs,
      prayerId: prayerId,
      date: DateTime.now(),
      record: next,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final day = _today;
    if (day == null) {
      return const SizedBox.shrink();
    }

    final language = Localizations.localeOf(context).languageCode;
    final done =
        PrayerLogStore.prayerIds
            .where((id) => day.recordFor(id).isPrayed)
            .length;
    final total = PrayerLogStore.prayerIds.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: context.tr('prayer_log'),
          subtitle: context.tr('prayer_log_desc'),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      localizeDigits(
                        context,
                        AppLocalizations.translate(
                          language,
                          'prayer_log_today_count',
                          replacements: {'done': '$done', 'total': '$total'},
                        ),
                      ),
                      style: AppTextStyles.body(
                        context,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                        color: tokens.ink,
                      ),
                    ),
                  ),
                  if (_summary.streak > 0)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: tokens.gold.withValues(alpha: 0.16),
                        borderRadius: AppRadii.pillAll,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              size: 16,
                              color: tokens.goldInk,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              localizeDigits(context, '${_summary.streak}'),
                              style: AppTextStyles.caption(
                                context,
                                color: tokens.goldInk,
                                height: 1.4,
                              ).copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: done / total),
                duration: AppMotion.slow,
                curve: AppMotion.enter,
                builder:
                    (context, value, _) => AppProgress.linear(
                      value: value,
                      height: 6,
                      minWidth: 100,
                    ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final id in PrayerLogStore.prayerIds)
                    Expanded(child: _prayerButton(context, tokens, id, day)),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Divider(height: 1, color: tokens.line.withValues(alpha: 0.6)),
              const SizedBox(height: AppSpacing.md),
              _summaryRow(context, tokens),
            ],
          ),
        ),
      ],
    );
  }

  Widget _prayerButton(
    BuildContext context,
    AppTokens tokens,
    String prayerId,
    PrayerDay day,
  ) {
    final record = day.recordFor(prayerId);

    return Semantics(
      button: true,
      label: '${context.tr(prayerId)} — ${context.tr(_labelKey(record))}',
      child: _LogTile(
        label: context.tr(prayerId),
        record: record,
        onTap: () => _cycle(prayerId),
        // Every answer at once, named, for anyone who would rather choose
        // than step through them.
        onLongPress: () => PrayerLogSheet.show(context, prayerId: prayerId),
      ),
    );
  }

  Widget _summaryRow(BuildContext context, AppTokens tokens) {
    final language = Localizations.localeOf(context).languageCode;

    return Text(
      localizeDigits(
        context,
        AppLocalizations.translate(
          language,
          'prayer_log_summary',
          replacements: {
            'percent': '${(_summary.onTimeShare * 100).round()}',
            'days': '${_summary.days}',
          },
        ),
      ),
      style: AppTextStyles.caption(context, color: tokens.inkMuted),
    );
  }

  static String _labelKey(PrayerRecord record) =>
      PrayerLogSheet.labelKey(record);

  static Color _colourFor(PrayerRecord record, AppTokens tokens) =>
      switch (record) {
        PrayerRecord.none => tokens.inkFaint,
        PrayerRecord.mosque => tokens.brand,
        PrayerRecord.congregation => tokens.brand,
        PrayerRecord.alone => tokens.gold,
        // Amber, not red: it was prayed, only late.
        PrayerRecord.missed => tokens.inkMuted,
      };
}

/// One prayer's tile: an outline until it is logged, then a tinted square whose
/// glyph pops in and whose corner carries a tick.
class _LogTile extends StatefulWidget {
  const _LogTile({
    required this.label,
    required this.record,
    required this.onTap,
    required this.onLongPress,
  });

  final String label;
  final PrayerRecord record;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  State<_LogTile> createState() => _LogTileState();
}

class _LogTileState extends State<_LogTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final record = widget.record;
    final colour = _PrayerLogCardState._colourFor(record, tokens);
    final logged = record != PrayerRecord.none;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1,
        duration: AppMotion.fast,
        curve: Curves.easeOut,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: AppMotion.base,
                    curve: AppMotion.enter,
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.sm + 2),
                      color: colour.withValues(alpha: logged ? 0.16 : 0.05),
                      border: Border.all(
                        color:
                            logged
                                ? colour.withValues(alpha: 0.6)
                                : tokens.line,
                        width: 1.4,
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: AppMotion.base,
                      transitionBuilder:
                          (child, animation) => ScaleTransition(
                            scale: CurvedAnimation(
                              parent: animation,
                              curve: Curves.easeOutBack,
                            ),
                            child: FadeTransition(
                              opacity: animation,
                              child: child,
                            ),
                          ),
                      child: Icon(
                        PrayerLogSheet.iconFor(record),
                        key: ValueKey(record),
                        size: 24,
                        color: colour,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: -4,
                    top: -4,
                    child: AnimatedScale(
                      scale: record.isPrayed ? 1 : 0,
                      duration: AppMotion.base,
                      curve: Curves.easeOutBack,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.brand,
                          border: Border.all(color: tokens.surface, width: 2),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: tokens.surface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12,
                  color: logged ? tokens.ink : tokens.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
