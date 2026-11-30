import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/notification_scheduler.dart';
import '../../../../core/services/prayer_calculation_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../shared/providers/app_providers.dart';

/// Fine-tuning for the prayer timetable: method, madhab, high-latitude rule,
/// per-prayer minute offsets, and the Hijri correction.
///
/// Every control previews against today's calculated times, so the user can
/// match the timetable to their own mosque and see the result immediately.
class PrayerSettingsPage extends ConsumerWidget {
  const PrayerSettingsPage({super.key});

  /// How far a single prayer may be moved either way, in minutes.
  static const int maxOffset = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(prayerCalculationSettingsProvider);
    final notifier = ref.read(prayerCalculationSettingsProvider.notifier);
    final method = ref.watch(prayerMethodProvider);
    final location = ref.watch(currentLocationCoordinatesProvider);

    return AppScaffold(
      showBack: true,
      title: 'prayer_calculation_settings',
      body: Builder(
        builder:
            (context) => ListView(
              padding: AppScaffold.scrollPaddingOf(context),
              children: [
                location.when(
                  loading:
                      () => const Padding(
                        padding: EdgeInsets.all(AppSpacing.xl),
                        child: Center(child: AppProgress.circular(size: 26)),
                      ),
                  error: (_, _) => const SizedBox.shrink(),
                  data:
                      (coordinates) => _Preview(coordinates, method, settings),
                ),
                const SizedBox(height: AppSpacing.lg),

                AppSettingsSection(
                  header: context.tr('calculation_method'),
                  footer: context.tr('calc_method_desc'),
                  children: [
                    for (final entry
                        in AppConstants.prayerCalculationMethods.entries)
                      _ChoiceTile(
                        title: context.tr(entry.value),
                        // Which one is yours is a question about where you
                        // live, not about which body issued the table.
                        subtitle: context.tr(
                          AppConstants.prayerCalculationRegions[entry.key] ??
                              '',
                        ),
                        selected: method == entry.key,
                        onTap:
                            () => ref
                                .read(prayerMethodProvider.notifier)
                                .setMethod(entry.key),
                      ),
                  ],
                ),

                AppSettingsSection(
                  header: context.tr('asr_madhab'),
                  footer: context.tr('asr_madhab_desc'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: PillSelector<bool>(
                        value: settings.hanafiAsr,
                        scrollable: false,
                        onChanged: notifier.setHanafiAsr,
                        options: [
                          PillOption(
                            value: false,
                            label: context.tr('madhab_shafi'),
                          ),
                          PillOption(
                            value: true,
                            label: context.tr('madhab_hanafi'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                AppSettingsSection(
                  header: context.tr('high_latitude_rule'),
                  footer: context.tr('high_latitude_desc'),
                  children: [
                    for (final rule in HighLatitudeRule.values)
                      _ChoiceTile(
                        title: context.tr('high_lat_${rule.name}'),
                        selected: settings.highLatitudeRule == rule,
                        onTap: () => notifier.setHighLatitudeRule(rule),
                      ),
                  ],
                ),

                AppSettingsSection(
                  header: context.tr('manual_offsets'),
                  footer: context.tr('manual_offsets_desc'),
                  children: [
                    for (final prayerId in PrayerIds.all)
                      _OffsetRow(
                        title: context.tr(prayerId),
                        minutes: settings.minuteAdjustments[prayerId] ?? 0,
                        onChanged:
                            (value) => notifier.setOffset(prayerId, value),
                      ),
                    AppListTile(
                      icon: Icons.restart_alt_rounded,
                      title: context.tr('reset_offsets'),
                      onTap: notifier.resetOffsets,
                    ),
                  ],
                ),

                AppSettingsSection(
                  header: context.tr('hijri_adjustment'),
                  footer: context.tr('hijri_adjustment_desc'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: PillSelector<int>(
                        value: settings.hijriOffsetDays,
                        scrollable: false,
                        onChanged: notifier.setHijriOffset,
                        options: [
                          for (final offset in [-2, -1, 0, 1, 2])
                            PillOption(
                              value: offset,
                              label: localizeDigits(
                                context,
                                offset > 0 ? '+$offset' : '$offset',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

                Center(
                  child: AppGlassButton(
                    label: context.tr('notif_reschedule'),
                    icon: Icons.notifications_active_rounded,
                    onPressed: () async {
                      final result = await NotificationScheduler.refresh();
                      if (!context.mounted) {
                        return;
                      }
                      AppToast.show(
                        context,
                        AppLocalizations.translate(
                          Localizations.localeOf(context).languageCode,
                          'notif_scheduled_count',
                          replacements: {'count': result.scheduled.toString()},
                        ),
                        type: AppToastType.success,
                      );
                    },
                  ),
                ),
              ],
            ),
      ),
    );
  }
}

/// A row that is one of several exclusive answers: a check on the chosen one.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      child: AppListTile(
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        trailing: AnimatedSwitcher(
          duration: AppMotion.base,
          transitionBuilder:
              (child, animation) => ScaleTransition(
                scale: CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutBack,
                ),
                child: child,
              ),
          child:
              selected
                  ? Icon(
                    Icons.check_circle_rounded,
                    key: const ValueKey('on'),
                    color: tokens.brand,
                    size: 24,
                  )
                  : Icon(
                    Icons.circle_outlined,
                    key: const ValueKey('off'),
                    color: tokens.inkFaint.withValues(alpha: 0.6),
                    size: 24,
                  ),
        ),
      ),
    );
  }
}

/// One prayer's minute offset, as a stepper.
class _OffsetRow extends StatelessWidget {
  const _OffsetRow({
    required this.title,
    required this.minutes,
    required this.onChanged,
  });

  final String title;
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final max = PrayerSettingsPage.maxOffset;
    final text = localizeDigits(
      context,
      minutes > 0 ? '+$minutes' : '$minutes',
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
              child: Text(
                title,
                style: AppTextStyles.body(
                  context,
                  fontSize: 15.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: tokens.ink,
                ),
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.remove_rounded,
            tooltip: '−',
            flat: true,
            onPressed:
                minutes <= -max
                    ? null
                    : () {
                      HapticFeedback.selectionClick();
                      onChanged(minutes - 1);
                    },
          ),
          SizedBox(
            width: 64,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Tap the number to put it back to zero.
              onTap: minutes == 0 ? null : () => onChanged(0),
              child: AnimatedContainer(
                duration: AppMotion.base,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color:
                      minutes == 0
                          ? Colors.transparent
                          : tokens.brand.withValues(alpha: 0.14),
                  borderRadius: AppRadii.pillAll,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.display(
                        context,
                        fontSize: 16,
                        height: 1.2,
                        color: minutes == 0 ? tokens.inkMuted : tokens.brand,
                      ),
                    ),
                    Text(
                      context.tr('minute_short'),
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 10.5,
                        height: 1.1,
                        color: tokens.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.add_rounded,
            tooltip: '+',
            flat: true,
            onPressed:
                minutes >= max
                    ? null
                    : () {
                      HapticFeedback.selectionClick();
                      onChanged(minutes + 1);
                    },
          ),
        ],
      ),
    );
  }
}

/// Today's timetable as the current settings produce it.
class _Preview extends StatelessWidget {
  const _Preview(this.coordinates, this.method, this.settings);

  final UserCoordinates coordinates;
  final int method;
  final PrayerCalculationSettings settings;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final day = PrayerCalculationService.computeDay(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
      method: method,
      settings: settings,
    );
    final languageCode = Localizations.localeOf(context).languageCode;
    final hijriMonth = context.tr('prayer_hijri_month_${day.hijri.month}');

    return AppCard(
      corners: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('today_preview'),
            style: AppTextStyles.display(context, fontSize: 19),
          ),
          Text(
            localizeDigits(
              context,
              '${day.hijri.day} $hijriMonth ${day.hijri.year} '
              '${context.tr('prayer_year_suffix')}',
            ),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, c) {
              const gap = AppSpacing.sm;
              final width = (c.maxWidth - gap * 2) / 3;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final prayer in day.prayers)
                    SizedBox(
                      width: width,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tokens.groundAlt.withValues(
                            alpha: tokens.isDark ? 0.7 : 0.9,
                          ),
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm + 2,
                            horizontal: 4,
                          ),
                          child: Column(
                            children: [
                              Text(
                                context.tr(prayer.id),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption(
                                  context,
                                  fontSize: 12,
                                  height: 1.3,
                                  color: tokens.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              AnimatedSwitcher(
                                duration: AppMotion.base,
                                child: FittedBox(
                                  key: ValueKey(prayer.time),
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    NotificationPlanner.formatClock(
                                      prayer.time,
                                      languageCode,
                                    ),
                                    style: AppTextStyles.display(
                                      context,
                                      fontSize: 16,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
