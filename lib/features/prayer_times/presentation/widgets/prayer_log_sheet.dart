import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/follow_up_reminders.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../data/prayer_log_store.dart';

/// "How did you pray Fajr?" — the four answers, one tap each.
///
/// Opened by the reminder that comes after each prayer, and by a long press
/// on the log card. The card's single tap steps through the options, which is
/// quick for someone who knows the order and a riddle for someone who does
/// not; this names them all at once.
class PrayerLogSheet extends StatelessWidget {
  const PrayerLogSheet({
    super.key,
    required this.prayerId,
    required this.date,
    required this.current,
  });

  final String prayerId;
  final DateTime date;
  final PrayerRecord current;

  static const List<PrayerRecord> choices = [
    PrayerRecord.mosque,
    PrayerRecord.congregation,
    PrayerRecord.alone,
    PrayerRecord.missed,
  ];

  static Future<void> show(
    BuildContext context, {
    required String prayerId,
    DateTime? date,
  }) async {
    final day = date ?? DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    if (!context.mounted) {
      return;
    }
    final current = PrayerLogStore.read(prefs, day).recordFor(prayerId);

    final language = Localizations.localeOf(context).languageCode;
    final chosen = await AppSheet.show<PrayerRecord>(
      context: context,
      title: AppLocalizations.translate(
        language,
        'notif_log_title',
        replacements: {
          'prayer': AppLocalizations.translate(language, prayerId),
        },
      ),
      builder:
          (sheetContext) =>
              PrayerLogSheet(prayerId: prayerId, date: day, current: current),
    );
    if (chosen == null) {
      return;
    }
    await record(prefs, prayerId: prayerId, date: day, record: chosen);
    if (context.mounted && chosen.isPrayed) {
      confirm(context, prayerId: prayerId, record: chosen);
    }
  }

  /// Write the answer and stop the reminders asking for it.
  static Future<void> record(
    SharedPreferences prefs, {
    required String prayerId,
    required DateTime date,
    required PrayerRecord record,
  }) async {
    await PrayerLogStore.set(prefs, date, prayerId, record);
    await FollowUpReminders.prayerLogged(date, prayerId, record);
  }

  /// "Fajr logged: at the mosque."
  static void confirm(
    BuildContext context, {
    required String prayerId,
    required PrayerRecord record,
  }) {
    final language = Localizations.localeOf(context).languageCode;
    AppToast.show(
      context,
      AppLocalizations.translate(
        language,
        'prayer_log_saved',
        replacements: {
          'prayer': AppLocalizations.translate(language, prayerId),
          'how': AppLocalizations.translate(language, labelKey(record)),
        },
      ),
      type: AppToastType.success,
      icon: iconFor(record),
    );
  }

  static String labelKey(PrayerRecord record) => switch (record) {
    PrayerRecord.none => 'prayer_log_none',
    PrayerRecord.mosque => 'prayer_log_mosque',
    PrayerRecord.congregation => 'prayer_log_congregation',
    PrayerRecord.alone => 'prayer_log_alone',
    PrayerRecord.missed => 'prayer_log_missed',
  };

  static IconData iconFor(PrayerRecord record) => switch (record) {
    PrayerRecord.none => Icons.circle_outlined,
    PrayerRecord.mosque => Icons.mosque,
    PrayerRecord.congregation => Icons.groups,
    PrayerRecord.alone => Icons.person,
    PrayerRecord.missed => Icons.history,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isToday)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              PrayerLogStore.dayKey(date),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
        AppSettingsSection(
          children: [
            for (final choice in choices)
              AppListTile(
                leading: AppIconTile(
                  iconFor(choice),
                  role: AppIconRole.row,
                  tone:
                      choice == current
                          ? AppIconTone.brand
                          : AppIconTone.neutral,
                  selected: choice == current,
                ),
                title: context.tr(labelKey(choice)),
                trailing:
                    choice == current
                        ? Icon(Icons.check_rounded, color: tokens.brand)
                        : null,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).pop(choice);
                },
              ),
          ],
        ),
        Align(
          child:
              current.isPrayed
                  ? AppGlassButton(
                    label: context.tr('prayer_log_clear'),
                    style: AppButtonStyle.quiet,
                    onPressed:
                        () => Navigator.of(context).pop(PrayerRecord.none),
                  )
                  : AppGlassButton(
                    label: context.tr('prayer_log_not_yet'),
                    style: AppButtonStyle.quiet,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
        ),
      ],
    );
  }
}
