import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassDatePicker, GlassDatePickerMode;

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/models/adhan_sound.dart';
import '../../../../core/models/notification_preferences.dart';
import '../../../../core/services/adhan_preview_player.dart';
import '../../../../core/services/adhan_sound_service.dart';
import '../../../../core/services/delivery_check.dart';
import '../../../../core/services/friday_progress.dart';
import '../../../../core/services/notification_scheduler.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/prayer_alarms.dart';
import '../../../../core/services/prayer_calculation_service.dart';
import '../../../../shared/providers/app_providers.dart';
import '../widgets/staggered_entrance.dart';
import 'adhan_library_page.dart';

/// Per-brand how-to keys shown under the delivery card.
const List<String> deliveryBrandStepKeys = [
  'delivery_steps_xiaomi',
  'delivery_steps_huawei',
  'delivery_steps_honor',
  'delivery_steps_oppo',
  'delivery_steps_vivo',
  'delivery_steps_samsung',
  'delivery_steps_oneplus',
  'delivery_steps_tecno',
  'delivery_steps_motorola',
  'delivery_steps_nothing',
  'delivery_steps_asus',
  'delivery_steps_meizu',
  'delivery_steps_generic',
];

/// Which how-to to show for a phone maker, from [AlarmHealth.manufacturer].
String deliveryStepsKeyFor(String manufacturer) {
  final brand = manufacturer.toLowerCase();
  bool has(List<String> names) => names.any((name) => brand.contains(name));

  if (has(const ['xiaomi', 'redmi', 'poco'])) {
    return 'delivery_steps_xiaomi';
  }
  if (has(const ['huawei'])) {
    return 'delivery_steps_huawei';
  }
  if (has(const ['honor', 'hihonor'])) {
    return 'delivery_steps_honor';
  }
  if (has(const ['oppo', 'realme'])) {
    return 'delivery_steps_oppo';
  }
  if (has(const ['vivo', 'iqoo'])) {
    return 'delivery_steps_vivo';
  }
  if (has(const ['samsung'])) {
    return 'delivery_steps_samsung';
  }
  if (has(const ['oneplus'])) {
    return 'delivery_steps_oneplus';
  }
  if (has(const ['tecno', 'infinix', 'itel'])) {
    return 'delivery_steps_tecno';
  }
  if (has(const ['motorola'])) {
    return 'delivery_steps_motorola';
  }
  if (has(const ['nothing'])) {
    return 'delivery_steps_nothing';
  }
  if (has(const ['asus'])) {
    return 'delivery_steps_asus';
  }
  if (has(const ['meizu'])) {
    return 'delivery_steps_meizu';
  }
  return 'delivery_steps_generic';
}

/// One screen that owns every reminder the app can send.
///
/// It shows what is actually queued (not just what is switched on), so the
/// user can tell at a glance whether the next adhan will really arrive.
class NotificationCenterPage extends ConsumerStatefulWidget {
  const NotificationCenterPage({super.key});

  @override
  ConsumerState<NotificationCenterPage> createState() =>
      _NotificationCenterPageState();
}

class _NotificationCenterPageState
    extends ConsumerState<NotificationCenterPage> {
  List<ScheduledNotification> _upcoming = const [];
  bool _permissionGranted = true;
  bool _exactAlarms = true;
  int _pending = 0;
  bool _busy = false;
  bool _ownSoundOpen = false;

  /// What the platform says about background delivery, once asked.
  DeliveryReport? _delivery;
  AlarmHealth? _health;
  bool _checking = false;
  DateTime? _testDueAt;
  Timer? _testTimer;

  static const List<int> _minuteChoices = [0, 5, 10, 15, 20, 30];
  static const List<int> _azkarOffsets = [0, 15, 30, 45, 60];
  static const List<int> _logDelays = [15, 30, 45, 60];

  @override
  void initState() {
    super.initState();
    AdhanPreviewPlayer.playing.addListener(_onPreviewChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshStatus());
  }

  void _onPreviewChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    AdhanPreviewPlayer.playing.removeListener(_onPreviewChanged);
    unawaited(AdhanPreviewPlayer.stop());
    _testTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    final exact = await NotificationService.canScheduleExactAlarms();
    final pending = await NotificationService.pendingCount();
    final plan = await NotificationScheduler.preview(
      overrides: ref.read(notificationPreferencesProvider),
      maxItems: 40,
    );

    if (!mounted) {
      return;
    }
    setState(() {
      _exactAlarms = exact;
      _pending = pending;
      _upcoming = plan;
    });
  }

  Future<void> _apply(Future<ScheduleResult> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await action();
      await _refreshStatus();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _enableMaster(bool enabled) async {
    if (enabled) {
      final granted = await NotificationService.requestPermissions();
      if (!mounted) {
        return;
      }
      setState(() => _permissionGranted = granted);
      if (!granted) {
        _toast(context.tr('notifications_permission_denied'));
        return;
      }
    }

    await _apply(
      () => ref
          .read(notificationPreferencesProvider.notifier)
          .setMasterEnabled(enabled),
    );

    if (!mounted) {
      return;
    }
    _toast(
      enabled
          ? context.tr('notifications_enabled_body')
          : context.tr('notifications_disabled'),
    );
  }

  void _toast(String message) {
    AppToast.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(notificationPreferencesProvider);

    final cards = <Widget>[
      _statusCard(prefs),
      _deliveryCard(),
      _prayerModesCard(prefs),
      _adhanSoundCard(prefs),
      _timingCard(prefs),
      _followUpCard(prefs),
      _azkarCard(prefs),
      _dailyCard(prefs),
      _occasionsCard(prefs),
      _quietHoursCard(prefs),
      _upcomingCard(),
    ];

    return AppScaffold(
      showBack: true,
      title: 'notification_center',
      body: Builder(
        builder:
            (context) => ListView(
              padding: AppScaffold.scrollPaddingOf(context),
              children: [
                for (var i = 0; i < cards.length; i++)
                  StaggeredEntrance(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      child: cards[i],
                    ),
                  ),
              ],
            ),
      ),
    );
  }

  Widget _card({
    required String title,
    IconData? icon,
    String? subtitle,
    required List<Widget> children,
  }) {
    final tokens = context.tokens;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                AppIconTile(icon, role: AppIconRole.row),
                const SizedBox(width: AppSpacing.md),
              ],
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
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              subtitle,
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }

  /// Does an alert actually arrive when the app is closed?
  ///
  /// Everything above this card describes intent; this one reports fact. The
  /// settings can all be correct and the adhan still never sound, because the
  /// system decides separately whether a sleeping app keeps its alarms.
  Widget _deliveryCard() {
    final report = _delivery;
    final health = _health;

    return _card(
      title: context.tr('delivery_title'),
      icon: Icons.verified_user_outlined,
      subtitle: context.tr('delivery_subtitle'),
      children: [
        if (report == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppGlassButton(
              onPressed: _checking ? null : _runDeliveryCheck,
              loading: _checking,
              icon: Icons.play_circle_outline_rounded,
              label: context.tr('delivery_run'),
            ),
          )
        else ...[
          if (health != null && health.available) ..._healthReport(health),
          for (final condition in report.conditions) _deliveryRow(condition),
          if (report.vendorRestricts) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.tokens.gold.withValues(alpha: 0.13),
                borderRadius: AppRadii.mdAll,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.translate(
                      Localizations.localeOf(context).languageCode,
                      'delivery_vendor_warning',
                      replacements: {'brand': report.manufacturer},
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppGlassButton(
                      label: context.tr('delivery_open_autostart'),
                      icon: Icons.launch,
                      style: AppButtonStyle.glass,
                      onPressed: () async {
                        final opened =
                            await DeliveryCheck.openAutostartSettings();
                        if (!opened && mounted) {
                          _say(context.tr('delivery_screen_missing'));
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppGlassButton(
                  label:
                      _testDueAt == null
                          ? context.tr('delivery_test')
                          : context.tr('delivery_test_waiting'),
                  icon: Icons.timer_outlined,
                  style: AppButtonStyle.primary,
                  onPressed: _testDueAt != null ? null : _startBackgroundTest,
                ),
              ),
              const SizedBox(width: 8),
              AppIconButton(
                icon: Icons.refresh_rounded,
                tooltip: context.tr('delivery_run'),
                flat: true,
                onPressed: _checking ? null : _runDeliveryCheck,
              ),
            ],
          ),
          if (_testDueAt != null) ...[
            const SizedBox(height: 8),
            Text(
              context.tr('delivery_test_hint'),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.tokens.inkMuted),
            ),
          ],
          if (health != null && health.available) ...[
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppGlassButton(
                label: context.tr('delivery_copy_log'),
                icon: Icons.copy_all_outlined,
                style: AppButtonStyle.quiet,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: health.logText));
                  if (mounted) {
                    _say(context.tr('delivery_log_copied'));
                  }
                },
              ),
            ),
          ],
        ],
      ],
    );
  }

  /// Honest state from the native alarm engine. Hidden on iOS and desktop.
  List<Widget> _healthReport(AlarmHealth health) {
    final language = Localizations.localeOf(context).languageCode;
    final missed = health.missedRecently;
    final hasMisses = missed.isNotEmpty;
    final latestMiss =
        hasMisses
            ? missed.reduce((a, b) => a.due.isAfter(b.due) ? a : b)
            : null;

    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: (hasMisses ? context.tokens.danger : context.tokens.brand)
              .withValues(alpha: 0.14),
          borderRadius: AppRadii.mdAll,
        ),
        child: Text(
          hasMisses
              ? context.tr('delivery_headline_missed')
              : context.tr('delivery_headline_ok'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      if (hasMisses) ...[
        const SizedBox(height: 12),
        Text(
          AppLocalizations.translate(
            language,
            'delivery_missed_week',
            replacements: {
              'count': localizeDigits(context, '${missed.length}'),
            },
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (latestMiss != null) ...[
          const SizedBox(height: 6),
          Text(
            AppLocalizations.translate(
              language,
              'delivery_missed_latest',
              replacements: {'when': _formatStamp(latestMiss.due)},
            ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
      if (health.lastFiredAt != null) ...[
        const SizedBox(height: 8),
        Text(
          AppLocalizations.translate(
            language,
            'delivery_last_fired',
            replacements: {'when': _formatStamp(health.lastFiredAt!)},
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
      const SizedBox(height: 8),
      Text(
        AppLocalizations.translate(
          language,
          'delivery_plan_size',
          replacements: {
            'count': localizeDigits(context, '${health.planSize}'),
          },
        ),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      if (health.planEndsAt != null) ...[
        const SizedBox(height: 6),
        Text(
          AppLocalizations.translate(
            language,
            'delivery_plan_until',
            replacements: {'date': _formatDay(health.planEndsAt!)},
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
      ..._healthBlockers(health),
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.tokens.gold.withValues(alpha: 0.13),
          borderRadius: AppRadii.mdAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('delivery_how_to'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            for (final line in _brandStepsText(health.manufacturer).split('\n'))
              if (line.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        localizeDigits(context, line.trim()),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _healthBlockers(AlarmHealth health) {
    final rows = <Widget>[];

    void add(bool show, String message, Future<bool> Function() open) {
      if (!show) {
        return;
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.cancel, size: 18, color: context.tokens.danger),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppGlassButton(
                  label: context.tr('delivery_fix'),
                  style: AppButtonStyle.quiet,
                  onPressed: () => _openHealthFix(open),
                ),
              ),
            ],
          ),
        ),
      );
    }

    add(
      health.canScheduleExact == false,
      context.tr('delivery_blocker_exact'),
      DeliveryCheck.openNotificationSettings,
    );
    add(
      health.backgroundRestricted == true,
      context.tr('delivery_blocker_background'),
      DeliveryCheck.requestBatteryExemption,
    );
    add(
      health.throttled,
      context.tr('delivery_blocker_throttled'),
      DeliveryCheck.requestBatteryExemption,
    );
    add(
      health.forceStopped == true,
      context.tr('delivery_blocker_force_stopped'),
      DeliveryCheck.openAutostartSettings,
    );
    add(
      health.powerSaveMode == true,
      context.tr('delivery_blocker_power_save'),
      DeliveryCheck.requestBatteryExemption,
    );
    return rows;
  }

  Widget _deliveryRow(DeliveryCondition condition) {
    final ok = condition.ok;
    final colour =
        ok == true
            ? context.tokens.brand
            : ok == false
            ? context.tokens.danger
            : context.tokens.inkMuted;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(
            ok == true
                ? Icons.check_circle
                : ok == false
                ? Icons.cancel
                : Icons.help_outline,
            size: 18,
            color: colour,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('delivery_${condition.id}'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Text(
                  condition.detail != null
                      ? AppLocalizations.translate(
                        Localizations.localeOf(context).languageCode,
                        'delivery_${condition.id}_detail',
                        replacements: {'count': condition.detail!},
                      )
                      : context.tr(
                        ok == true
                            ? 'delivery_ok'
                            : ok == false
                            ? 'delivery_blocked'
                            : 'delivery_unknown',
                      ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.tokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (condition.fixable)
            AppGlassButton(
              label: context.tr('delivery_fix'),
              style: AppButtonStyle.quiet,
              onPressed: () => _fixCondition(condition.id),
            ),
        ],
      ),
    );
  }

  Future<void> _runDeliveryCheck() async {
    setState(() => _checking = true);
    final reportFuture = DeliveryCheck.run();
    final healthFuture = PrayerAlarms.health();
    final report = await reportFuture;
    final health = await healthFuture;
    if (mounted) {
      setState(() {
        _delivery = report;
        _health = health;
        _checking = false;
      });
    }
  }

  Future<void> _openHealthFix(Future<bool> Function() open) async {
    final opened = await open();
    if (!opened && mounted) {
      _say(context.tr('delivery_screen_missing'));
    }
    await _runDeliveryCheck();
  }

  String _brandStepsText(String manufacturer) {
    switch (deliveryStepsKeyFor(manufacturer)) {
      case 'delivery_steps_xiaomi':
        return context.tr('delivery_steps_xiaomi');
      case 'delivery_steps_huawei':
        return context.tr('delivery_steps_huawei');
      case 'delivery_steps_honor':
        return context.tr('delivery_steps_honor');
      case 'delivery_steps_oppo':
        return context.tr('delivery_steps_oppo');
      case 'delivery_steps_vivo':
        return context.tr('delivery_steps_vivo');
      case 'delivery_steps_samsung':
        return context.tr('delivery_steps_samsung');
      case 'delivery_steps_oneplus':
        return context.tr('delivery_steps_oneplus');
      case 'delivery_steps_tecno':
        return context.tr('delivery_steps_tecno');
      case 'delivery_steps_motorola':
        return context.tr('delivery_steps_motorola');
      case 'delivery_steps_nothing':
        return context.tr('delivery_steps_nothing');
      case 'delivery_steps_asus':
        return context.tr('delivery_steps_asus');
      case 'delivery_steps_meizu':
        return context.tr('delivery_steps_meizu');
      default:
        return context.tr('delivery_steps_generic');
    }
  }

  Future<void> _fixCondition(String id) async {
    switch (id) {
      case 'permission':
        await NotificationService.requestPermissions();
        await DeliveryCheck.openNotificationSettings();
      case 'exact_alarms':
        await NotificationService.requestExactAlarmPermission();
      case 'battery':
        await DeliveryCheck.requestBatteryExemption();
    }
    // The user is coming back from a system screen, so re-read rather than
    // assume the change was made.
    await _runDeliveryCheck();
  }

  /// Schedule a real alert twenty seconds out and ask the user to lock the
  /// phone, which is the only way to observe what actually happens.
  Future<void> _startBackgroundTest() async {
    const delay = Duration(seconds: 20);
    final ok = await DeliveryCheck.scheduleBackgroundTest(delay: delay);
    if (!mounted) {
      return;
    }
    if (!ok) {
      _say(context.tr('delivery_test_failed'));
      return;
    }

    setState(() => _testDueAt = DateTime.now().add(delay));
    _testTimer?.cancel();
    _testTimer = Timer(delay + const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _testDueAt = null);
      }
    });
  }

  void _say(String message) {
    AppToast.show(context, message, type: AppToastType.warning);
  }

  Future<void> _pickSurahHour(NotificationPreferences prefs) async {
    await _pickTime(
      hour: prefs.surahReminderHour,
      minute: 0,
      onPicked:
          (hour, _) => _apply(
            () => ref
                .read(notificationPreferencesProvider.notifier)
                .update(prefs.copyWith(surahReminderHour: hour)),
          ),
    );
  }

  Widget _statusCard(NotificationPreferences prefs) {
    final next = _upcoming.isEmpty ? null : _upcoming.first;

    return _card(
      title: context.tr('notification_center'),
      icon: Icons.notifications_active,
      subtitle: context.tr('notification_center_desc'),
      children: [
        _SwitchRow(
          value: prefs.masterEnabled,
          onChanged: _busy ? null : _enableMaster,
          title: context.tr('notif_master'),
          subtitle: context.tr('notif_master_desc'),
        ),
        // Android only: the status-bar countdown is the engine's service, and
        // what keeps a battery manager from force-stopping the app.
        if (PrayerAlarms.available && prefs.masterEnabled)
          _SwitchRow(
            value: prefs.ongoingNextPrayer,
            onChanged:
                _busy
                    ? null
                    : (value) => _apply(
                      () => ref
                          .read(notificationPreferencesProvider.notifier)
                          .update(prefs.copyWith(ongoingNextPrayer: value)),
                    ),
            title: context.tr('next_prayer_ongoing_toggle'),
            subtitle: context.tr('next_prayer_ongoing_toggle_desc'),
          ),
        const Divider(height: 24),
        _statusRow(
          icon:
              prefs.masterEnabled && _pending > 0
                  ? Icons.check_circle
                  : Icons.schedule,
          color:
              prefs.masterEnabled && _pending > 0
                  ? context.tokens.brand
                  : context.tokens.inkMuted,
          text: AppLocalizations.translate(
            Localizations.localeOf(context).languageCode,
            'notif_scheduled_count',
            replacements: {'count': _pending.toString()},
          ),
        ),
        _statusRow(
          icon: next != null ? Icons.notifications : Icons.notifications_off,
          color: context.tokens.inkMuted,
          text:
              next == null
                  ? context.tr('notif_none_scheduled')
                  : '${next.title} · ${_formatWhen(next.time)}',
        ),
        if (!_exactAlarms)
          _statusRow(
            icon: Icons.warning_amber_rounded,
            color: context.tokens.danger,
            text: context.tr('notif_exact_alarms_missing'),
          ),
        if (!_permissionGranted)
          _statusRow(
            icon: Icons.block,
            color: context.tokens.danger,
            text: context.tr('notifications_permission_denied'),
          ),
        const SizedBox(height: 12),
        Column(
          spacing: AppSpacing.sm,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppGlassButton(
              expand: true,
              label: context.tr('notif_reschedule'),
              icon: Icons.refresh,
              style: AppButtonStyle.glass,
              onPressed:
                  _busy
                      ? null
                      : () => _apply(
                        () =>
                            ref
                                .read(notificationPreferencesProvider.notifier)
                                .reschedule(),
                      ),
            ),
            if (!_exactAlarms)
              AppGlassButton(
                expand: true,
                label: context.tr('notif_allow_exact_alarms'),
                icon: Icons.alarm_on,
                style: AppButtonStyle.glass,
                onPressed:
                    _busy
                        ? null
                        : () async {
                          await NotificationService.requestExactAlarmPermission();
                          await _refreshStatus();
                        },
              ),
            AppGlassButton(
              expand: true,
              label: context.tr('send_test'),
              icon: Icons.send,
              style: AppButtonStyle.glass,
              onPressed:
                  _busy
                      ? null
                      : () async {
                        await NotificationService.showNow(
                          title: context.tr('adhan_notifications'),
                          body: context.tr('test_notification_sent'),
                        );
                        if (mounted) {
                          _toast(context.tr('test_notification_sent'));
                        }
                      },
            ),
          ],
        ),
      ],
    );
  }

  Widget _statusRow({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  Widget _prayerModesCard(NotificationPreferences prefs) {
    return _card(
      title: context.tr('prayer_alerts'),
      icon: Icons.mosque,
      subtitle: context.tr('prayer_alerts_desc'),
      children: [
        for (final prayerId in PrayerIds.obligatory)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  _prayerIcon(prayerId),
                  size: 20,
                  color: context.tokens.brand,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(context.tr(prayerId))),
                _modeMenu(prefs, prayerId),
              ],
            ),
          ),
        const SizedBox(height: 12),
        // One switch, not two buttons. It was a pair of outlined buttons
        // reading "all prayers: adhan" and "all prayers: off" — two controls
        // for one two-state decision, sitting at different widths because
        // their labels are different lengths, and neither showing which state
        // was current. A switch is the shape of the question being asked.
        _SwitchRow(
          value: _allPrayersOn(prefs),
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .setAllPrayers(
                          value ? PrayerAlertMode.adhan : PrayerAlertMode.off,
                        ),
                  ),
          title: context.tr('all_prayers_adhan'),
          subtitle: context.tr('all_prayers_adhan_desc'),
        ),
        // Android only: the native adhan player is what listens for the turn.
        if (PrayerAlarms.available)
          _SwitchRow(
            value: prefs.flipToStopAdhan,
            onChanged:
                _busy
                    ? null
                    : (value) => _apply(
                      () => ref
                          .read(notificationPreferencesProvider.notifier)
                          .update(prefs.copyWith(flipToStopAdhan: value)),
                    ),
            title: context.tr('adhan_flip_stop'),
            subtitle: context.tr('adhan_flip_stop_desc'),
          ),
      ],
    );
  }

  /// True when every prayer is on the adhan mode, which is what the switch
  /// reports. A mixed set reads as off, because the switch's job is to say
  /// "all of them" and a half-on switch would be a lie either way.
  bool _allPrayersOn(NotificationPreferences prefs) => PrayerIds.obligatory
      .every((id) => prefs.modeFor(id) == PrayerAlertMode.adhan);

  Widget _modeMenu(NotificationPreferences prefs, String prayerId) {
    final current = prefs.modeFor(prayerId);
    return AppMenuButton(
      icon: _modeIcon(current),
      label: _modeLabel(current),
      tooltip: _modeLabel(current),
      width: 220,
      items: [
        for (final mode in PrayerAlertMode.values)
          AppMenuItem(
            label: _modeLabel(mode),
            icon: _modeIcon(mode),
            selected: mode == current,
            onTap:
                () => _apply(
                  () => ref
                      .read(notificationPreferencesProvider.notifier)
                      .setPrayerMode(prayerId, mode),
                ),
          ),
      ],
    );
  }

  /// Which adhan plays: one of the bundled recordings, a file the user
  /// imports, or a sound already on the device. Fajr can differ from the rest.
  Widget _adhanSoundCard(NotificationPreferences prefs) {
    return _card(
      title: context.tr('adhan_sound'),
      icon: Icons.campaign,
      subtitle: context.tr('adhan_sound_desc'),
      children: [
        _soundPicker(
          selection: prefs.adhanSound,
          onSelected:
              (selection) => _apply(
                () => ref
                    .read(notificationPreferencesProvider.notifier)
                    .update(prefs.copyWith(adhanSound: selection)),
              ),
        ),
        const Divider(height: 28),
        _SwitchRow(
          value: prefs.fajrAdhanSound != null,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(
                          value
                              ? prefs.copyWith(fajrAdhanSound: prefs.adhanSound)
                              : prefs.copyWith(clearFajrAdhanSound: true),
                        ),
                  ),
          title: context.tr('fajr_adhan_sound'),
          subtitle: context.tr('fajr_adhan_sound_desc'),
        ),
        if (prefs.fajrAdhanSound != null)
          _soundPicker(
            selection: prefs.fajrAdhanSound!,
            forFajr: true,
            onSelected:
                (selection) => _apply(
                  () => ref
                      .read(notificationPreferencesProvider.notifier)
                      .update(prefs.copyWith(fajrAdhanSound: selection)),
                ),
          ),
      ],
    );
  }

  Widget _soundPicker({
    required AdhanSoundSelection selection,
    required void Function(AdhanSoundSelection selection) onSelected,
    bool forFajr = false,
  }) {
    final tokens = context.tokens;

    Widget previewButton(AdhanSoundSelection target) {
      final playing = AdhanPreviewPlayer.playingId == target.id;
      return AppIconButton(
        icon:
            playing
                ? Icons.stop_circle_outlined
                : Icons.play_circle_outline_rounded,
        tooltip: context.tr('preview_sound'),
        flat: true,
        color: playing ? tokens.brand : tokens.inkMuted,
        onPressed: () => _previewSound(target),
      );
    }

    return Column(
      children: [
        for (final sound in NotificationService.adhanSounds)
          _ChoiceRow(
            title: context.tr(sound.nameKey),
            subtitle: sound.credit,
            selected: selection.id == sound.id,
            trailing:
                sound.rawResource == null
                    ? null
                    : previewButton(AdhanSoundSelection(id: sound.id)),
            onTap: () => onSelected(AdhanSoundSelection(id: sound.id)),
          ),
        if (selection.isCustom)
          _ChoiceRow(
            title:
                selection.title?.isNotEmpty == true
                    ? selection.title!
                    : context.tr('adhan_sound_custom'),
            subtitle: context.tr('adhan_sound_custom_desc'),
            selected: true,
            trailing: previewButton(selection),
            onTap: null,
          ),
        // Next to the bundled sounds, not folded away: this is how most people
        // find an adhan they grew up with. It gets the scope of the picker it
        // sits in, so Fajr's copy saves to Fajr and the other to all prayers.
        const SizedBox(height: AppSpacing.sm),
        _LinkRow(
          icon: Icons.public_rounded,
          title: context.tr('adhan_library_entry'),
          subtitle: context.tr('adhan_library_entry_desc'),
          onTap:
              _busy
                  ? null
                  : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder:
                          (_) => AdhanLibraryPage(
                            current: selection,
                            forFajr: forFajr,
                            // Same steps as an imported file: make the channel
                            // for the sound, then save and reschedule.
                            onSelected: (choice) async {
                              await NotificationService.ensureAdhanChannel(
                                choice,
                              );
                              onSelected(choice);
                            },
                          ),
                    ),
                  ),
        ),
        // Folded away, because bringing your own adhan is the rare case and it
        // was taking the loudest two controls on the screen. Behind one line it
        // is still one tap from being found.
        _LinkRow(
          icon: Icons.library_music_outlined,
          title: context.tr('adhan_own_sound'),
          subtitle: context.tr('adhan_own_sound_desc'),
          expanded: _ownSoundOpen,
          onTap: () => setState(() => _ownSoundOpen = !_ownSoundOpen),
        ),
        AnimatedSize(
          duration: AppMotion.base,
          curve: AppMotion.enter,
          alignment: Alignment.topCenter,
          child:
              _ownSoundOpen
                  ? Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Both actions are the same weight: they do the same
                        // kind of thing — point at a file.
                        AppGlassButton(
                          label: context.tr('import_adhan'),
                          icon: Icons.upload_file_rounded,
                          expand: true,
                          onPressed:
                              _busy
                                  ? null
                                  : () => _chooseCustomSound(
                                    onSelected,
                                    AdhanSoundService.importFile,
                                  ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppGlassButton(
                          label: context.tr('pick_device_sound'),
                          icon: Icons.library_music_outlined,
                          expand: true,
                          onPressed:
                              _busy
                                  ? null
                                  : () => _chooseCustomSound(
                                    onSelected,
                                    AdhanSoundService.pickSystemSound,
                                  ),
                        ),
                      ],
                    ),
                  )
                  : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  /// Run a picker and store whatever the user chose.
  Future<void> _chooseCustomSound(
    void Function(AdhanSoundSelection selection) onSelected,
    Future<AdhanSoundSelection?> Function() picker,
  ) async {
    try {
      final choice = await picker();
      if (choice == null) {
        return;
      }
      await NotificationService.ensureAdhanChannel(choice);
      onSelected(choice);
      if (mounted) {
        _toast(context.tr('adhan_sound_saved'));
      }
    } on AdhanImportException catch (error) {
      if (!mounted) {
        return;
      }
      _toast(
        error.isUnsupported
            ? context.tr('adhan_import_unsupported')
            : context.tr('adhan_import_failed'),
      );
    }
  }

  /// Fire a one-off notification on that sound's channel — the only honest
  /// preview, because it is exactly what the adhan will sound like.
  /// Play it out loud, here and now.
  ///
  /// This used to post a notification and rely on the channel's sound. That
  /// silently does nothing in the foreground, and nothing at all for a sound
  /// the OS owns — so the file is played directly instead.
  Future<void> _previewSound(AdhanSoundSelection selection) async {
    final result = await AdhanPreviewPlayer.toggle(selection);
    if (!mounted) {
      return;
    }

    final message = switch (result) {
      AdhanPreviewResult.unavailable => context.tr('preview_unavailable'),
      AdhanPreviewResult.failed => context.tr('preview_failed'),
      AdhanPreviewResult.started || AdhanPreviewResult.stopped => null,
    };
    if (message != null) {
      AppToast.show(context, message, type: AppToastType.warning);
    }
  }

  Widget _timingCard(NotificationPreferences prefs) {
    return _card(
      title: context.tr('pre_adhan_reminder'),
      icon: Icons.timer,
      subtitle: context.tr('pre_adhan_desc'),
      children: [
        _minuteChips(
          value: prefs.preAdhanMinutes,
          choices: _minuteChoices,
          onSelected:
              (value) => _apply(
                () => ref
                    .read(notificationPreferencesProvider.notifier)
                    .update(prefs.copyWith(preAdhanMinutes: value)),
              ),
        ),
        const Divider(height: 28),
        Text(
          context.tr('iqama_reminder'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('iqama_desc'),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: context.tokens.inkMuted),
        ),
        const SizedBox(height: 12),
        _minuteChips(
          value: prefs.iqamaMinutes,
          choices: _minuteChoices,
          onSelected:
              (value) => _apply(
                () => ref
                    .read(notificationPreferencesProvider.notifier)
                    .update(prefs.copyWith(iqamaMinutes: value)),
              ),
        ),
      ],
    );
  }

  /// The reminders that keep asking until something is done: the prayer log
  /// after each prayer, and Al-Kahf and salawat through Friday.
  Widget _followUpCard(NotificationPreferences prefs) {
    final language = Localizations.localeOf(context).languageCode;

    return _card(
      title: context.tr('follow_up_reminders'),
      icon: Icons.repeat_on_outlined,
      subtitle: context.tr('follow_up_reminders_desc'),
      children: [
        _SwitchRow(
          value: prefs.prayerLogRemindersEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(
                          prefs.copyWith(prayerLogRemindersEnabled: value),
                        ),
                  ),
          title: context.tr('prayer_log_reminder'),
          subtitle: context.tr('prayer_log_reminder_desc'),
        ),
        if (prefs.prayerLogRemindersEnabled) ...[
          Text(
            context.tr('prayer_log_reminder_delay'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          _minuteChips(
            value: prefs.prayerLogDelayMinutes,
            choices: _logDelays,
            onSelected:
                (value) => _apply(
                  () => ref
                      .read(notificationPreferencesProvider.notifier)
                      .update(prefs.copyWith(prayerLogDelayMinutes: value)),
                ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr('prayer_log_reminder_repeat'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final count in const [0, 1, 2, 3])
                AppChip(
                  selected: prefs.prayerLogFollowUps == count,
                  onChanged:
                      _busy
                          ? null
                          : (_) => _apply(
                            () => ref
                                .read(notificationPreferencesProvider.notifier)
                                .update(
                                  prefs.copyWith(prayerLogFollowUps: count),
                                ),
                          ),
                  // One key per count: Arabic says one time, twice, three
                  // times, and no single template with a number in it says
                  // all three.
                  label: context.tr('prayer_log_repeat_$count'),
                ),
            ],
          ),
        ],
        const Divider(height: 28),
        _SwitchRow(
          value: prefs.kahfRemindersEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(kahfRemindersEnabled: value)),
                  ),
          title: context.tr('kahf_reminder'),
          subtitle: context.tr('kahf_reminder_desc'),
        ),
        _SwitchRow(
          value: prefs.fridaySalawatEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(fridaySalawatEnabled: value)),
                  ),
          title: context.tr('friday_salawat_reminder'),
          subtitle: AppLocalizations.translate(
            language,
            'friday_salawat_reminder_desc',
            replacements: {
              'goal': localizeDigitsFor(
                language,
                '${FridayProgress.salawatGoal}',
              ),
            },
          ),
        ),
      ],
    );
  }

  Widget _azkarCard(NotificationPreferences prefs) {
    return _card(
      title: context.tr('azkar_reminders'),
      icon: Icons.wb_twilight,
      subtitle: context.tr('azkar_reminders_desc'),
      children: [
        _SwitchRow(
          value: prefs.morningAzkarEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(morningAzkarEnabled: value)),
                  ),
          title: context.tr('morning_azkar_reminder'),
          subtitle: context.tr('offset_after_fajr'),
        ),
        if (prefs.morningAzkarEnabled)
          _minuteChips(
            value: prefs.morningAzkarOffsetMinutes,
            choices: _azkarOffsets,
            onSelected:
                (value) => _apply(
                  () => ref
                      .read(notificationPreferencesProvider.notifier)
                      .update(prefs.copyWith(morningAzkarOffsetMinutes: value)),
                ),
          ),
        const Divider(height: 24),
        _SwitchRow(
          value: prefs.eveningAzkarEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(eveningAzkarEnabled: value)),
                  ),
          title: context.tr('evening_azkar_reminder'),
          subtitle: context.tr('offset_after_asr'),
        ),
        if (prefs.eveningAzkarEnabled)
          _minuteChips(
            value: prefs.eveningAzkarOffsetMinutes,
            choices: _azkarOffsets,
            onSelected:
                (value) => _apply(
                  () => ref
                      .read(notificationPreferencesProvider.notifier)
                      .update(prefs.copyWith(eveningAzkarOffsetMinutes: value)),
                ),
          ),
        const Divider(height: 24),
        _SwitchRow(
          value: prefs.rizqDuasEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(rizqDuasEnabled: value)),
                  ),
          title: context.tr('rizq_duas_reminder'),
          subtitle: context.tr('rizq_duas_reminder_desc'),
        ),
        if (prefs.rizqDuasEnabled)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppGlassButton(
              label:
                  '${context.tr('change_time')} · ${_formatHourMinute(prefs.rizqDuasHour, 0)}',
              icon: Icons.schedule,
              style: AppButtonStyle.quiet,
              onPressed:
                  _busy
                      ? null
                      : () => _pickTime(
                        hour: prefs.rizqDuasHour,
                        minute: 0,
                        onPicked:
                            (hour, minute) => _apply(
                              () => ref
                                  .read(
                                    notificationPreferencesProvider.notifier,
                                  )
                                  .update(prefs.copyWith(rizqDuasHour: hour)),
                            ),
                      ),
            ),
          ),
      ],
    );
  }

  Widget _dailyCard(NotificationPreferences prefs) {
    return _card(
      title: context.tr('daily_reminders'),
      icon: Icons.auto_stories,
      children: [
        _SwitchRow(
          value: prefs.dailyAyahEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(dailyAyahEnabled: value)),
                  ),
          title: context.tr('daily_ayah_reminder'),
          subtitle: _formatHourMinute(
            prefs.dailyAyahHour,
            prefs.dailyAyahMinute,
          ),
        ),
        if (prefs.dailyAyahEnabled)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppGlassButton(
              label: context.tr('change_time'),
              icon: Icons.schedule,
              style: AppButtonStyle.quiet,
              onPressed:
                  _busy
                      ? null
                      : () => _pickTime(
                        hour: prefs.dailyAyahHour,
                        minute: prefs.dailyAyahMinute,
                        onPicked:
                            (hour, minute) => _apply(
                              () => ref
                                  .read(
                                    notificationPreferencesProvider.notifier,
                                  )
                                  .update(
                                    prefs.copyWith(
                                      dailyAyahHour: hour,
                                      dailyAyahMinute: minute,
                                    ),
                                  ),
                            ),
                      ),
            ),
          ),
        const Divider(height: 24),
        _SwitchRow(
          value: prefs.wirdEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(wirdEnabled: value)),
                  ),
          title: context.tr('wird_reminder'),
          subtitle: _formatHourMinute(prefs.wirdHour, prefs.wirdMinute),
        ),
        if (prefs.wirdEnabled) ...[
          if (!prefs.wirdAdaptive)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppGlassButton(
                label: context.tr('change_time'),
                icon: Icons.schedule,
                style: AppButtonStyle.quiet,
                onPressed:
                    _busy
                        ? null
                        : () => _pickTime(
                          hour: prefs.wirdHour,
                          minute: prefs.wirdMinute,
                          onPicked:
                              (hour, minute) => _apply(
                                () => ref
                                    .read(
                                      notificationPreferencesProvider.notifier,
                                    )
                                    .update(
                                      prefs.copyWith(
                                        wirdHour: hour,
                                        wirdMinute: minute,
                                      ),
                                    ),
                              ),
                        ),
              ),
            ),
          _SwitchRow(
            value: prefs.wirdAdaptive,
            onChanged:
                _busy
                    ? null
                    : (value) => _apply(
                      () => ref
                          .read(notificationPreferencesProvider.notifier)
                          .update(prefs.copyWith(wirdAdaptive: value)),
                    ),
            title: context.tr('wird_adaptive'),
            subtitle: context.tr('wird_adaptive_desc'),
          ),
        ],
      ],
    );
  }

  /// Friday, fasting days, and the Hijri occasions.
  Widget _occasionsCard(NotificationPreferences prefs) {
    return _card(
      title: context.tr('occasion_reminders'),
      icon: Icons.event_available,
      subtitle: context.tr('occasion_reminders_desc'),
      children: [
        _SwitchRow(
          value: prefs.surahRemindersEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(surahRemindersEnabled: value)),
                  ),
          title: context.tr('surah_reminders'),
          subtitle: context.tr('surah_reminders_desc'),
        ),
        if (prefs.surahRemindersEnabled)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(child: Text(context.tr('reminder_time'))),
                AppGlassButton(
                  label: '${prefs.surahReminderHour}:00',
                  style: AppButtonStyle.quiet,
                  onPressed: _busy ? null : () => _pickSurahHour(prefs),
                ),
              ],
            ),
          ),
        _SwitchRow(
          value: prefs.fastingRemindersEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(fastingRemindersEnabled: value)),
                  ),
          title: context.tr('fasting_reminder'),
          subtitle: context.tr('fasting_reminder_desc'),
        ),
        _SwitchRow(
          value: prefs.islamicEventsEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(islamicEventsEnabled: value)),
                  ),
          title: context.tr('islamic_events'),
          subtitle: context.tr('islamic_events_desc'),
        ),
      ],
    );
  }

  Widget _quietHoursCard(NotificationPreferences prefs) {
    return _card(
      title: context.tr('quiet_hours'),
      icon: Icons.bedtime,
      subtitle: context.tr('quiet_hours_desc'),
      children: [
        _SwitchRow(
          value: prefs.quietHoursEnabled,
          onChanged:
              _busy
                  ? null
                  : (value) => _apply(
                    () => ref
                        .read(notificationPreferencesProvider.notifier)
                        .update(prefs.copyWith(quietHoursEnabled: value)),
                  ),
          title: context.tr('quiet_hours'),
          subtitle:
              '${_formatHourMinute(prefs.quietStartHour, 0)}'
              ' — ${_formatHourMinute(prefs.quietEndHour, 0)}',
        ),
        if (prefs.quietHoursEnabled)
          Row(
            children: [
              Expanded(
                child: AppGlassButton(
                  label: context.tr('quiet_from'),
                  icon: Icons.nights_stay,
                  style: AppButtonStyle.quiet,
                  onPressed:
                      () => _pickTime(
                        hour: prefs.quietStartHour,
                        minute: 0,
                        onPicked:
                            (hour, _) => _apply(
                              () => ref
                                  .read(
                                    notificationPreferencesProvider.notifier,
                                  )
                                  .update(prefs.copyWith(quietStartHour: hour)),
                            ),
                      ),
                ),
              ),
              Expanded(
                child: AppGlassButton(
                  label: context.tr('quiet_to'),
                  icon: Icons.wb_sunny,
                  style: AppButtonStyle.quiet,
                  onPressed:
                      () => _pickTime(
                        hour: prefs.quietEndHour,
                        minute: 0,
                        onPicked:
                            (hour, _) => _apply(
                              () => ref
                                  .read(
                                    notificationPreferencesProvider.notifier,
                                  )
                                  .update(prefs.copyWith(quietEndHour: hour)),
                            ),
                      ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _upcomingCard() {
    final tokens = context.tokens;
    final items = _upcoming.take(8).toList();
    return _card(
      title: context.tr('upcoming_alerts'),
      icon: Icons.list_alt_rounded,
      children: [
        if (items.isEmpty)
          Text(
            context.tr('notif_none_scheduled'),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          )
        else
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: [
                  Icon(_kindIcon(item.kind), size: 20, color: tokens.brand),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: AppTextStyles.body(
                            context,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: tokens.ink,
                          ),
                        ),
                        Text(
                          _formatWhen(item.time),
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    _kindLabel(item.kind),
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 11.5,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _minuteChips({
    required int value,
    required List<int> choices,
    required void Function(int value) onSelected,
  }) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final choice in choices)
          AppChip(
            selected: value == choice,
            onChanged: _busy ? null : (_) => onSelected(choice),
            label:
                choice == 0
                    ? context.tr('minutes_off')
                    : AppLocalizations.translate(
                      Localizations.localeOf(context).languageCode,
                      'minutes_value',
                      replacements: {'minutes': choice.toString()},
                    ),
          ),
      ],
    );
  }

  /// A time wheel in a sheet — the glass counterpart of the system dialog.
  Future<void> _pickTime({
    required int hour,
    required int minute,
    required void Function(int hour, int minute) onPicked,
  }) async {
    var chosen = DateTime(2000, 1, 1, hour, minute);
    final use24h = Localizations.localeOf(context).languageCode == 'ar';
    final picked = await AppSheet.show<DateTime>(
      context: context,
      title: context.tr('reminder_time'),
      builder:
          (sheetContext) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassDatePicker.wheel(
                initialDateTime: chosen,
                mode: GlassDatePickerMode.time,
                use24hFormat: use24h,
                tintColor: sheetContext.tokens.brand,
                onDateTimeChanged: (value) => chosen = value,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppGlassButton(
                label: sheetContext.tr('save'),
                icon: Icons.check_rounded,
                style: AppButtonStyle.primary,
                expand: true,
                onPressed: () => Navigator.of(sheetContext).pop(chosen),
              ),
            ],
          ),
    );
    if (picked != null) {
      onPicked(picked.hour, picked.minute);
    }
  }

  String _formatHourMinute(int hour, int minute) {
    final time = DateTime(2000, 1, 1, hour, minute);
    return NotificationPlanner.formatClock(
      time,
      Localizations.localeOf(context).languageCode,
    );
  }

  String _formatStamp(DateTime time) =>
      localizeDigits(context, _formatWhen(time));

  String _formatDay(DateTime time) =>
      localizeDigits(context, '${time.day}/${time.month}');

  String _formatWhen(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final difference = day.difference(today).inDays;

    final clock = NotificationPlanner.formatClock(
      time,
      Localizations.localeOf(context).languageCode,
    );

    if (difference == 0) {
      return '${context.tr('today')} · $clock';
    }
    if (difference == 1) {
      return '${context.tr('tomorrow')} · $clock';
    }
    return '${time.day}/${time.month} · $clock';
  }

  String _modeLabel(PrayerAlertMode mode) {
    switch (mode) {
      case PrayerAlertMode.off:
        return context.tr('mode_off');
      case PrayerAlertMode.silent:
        return context.tr('mode_silent');
      case PrayerAlertMode.vibrate:
        return context.tr('mode_vibrate');
      case PrayerAlertMode.notification:
        return context.tr('mode_notification');
      case PrayerAlertMode.adhan:
        return context.tr('mode_adhan');
    }
  }

  IconData _modeIcon(PrayerAlertMode mode) {
    switch (mode) {
      case PrayerAlertMode.off:
        return Icons.notifications_off;
      case PrayerAlertMode.silent:
        return Icons.notifications_none;
      case PrayerAlertMode.vibrate:
        return Icons.vibration;
      case PrayerAlertMode.notification:
        return Icons.notifications_active;
      case PrayerAlertMode.adhan:
        return Icons.campaign;
    }
  }

  IconData _prayerIcon(String prayerId) {
    switch (prayerId) {
      case PrayerIds.fajr:
        return Icons.wb_twilight;
      case PrayerIds.dhuhr:
        return Icons.wb_sunny;
      case PrayerIds.asr:
        return Icons.wb_cloudy;
      case PrayerIds.maghrib:
        return Icons.nights_stay;
      default:
        return Icons.bedtime;
    }
  }

  IconData _kindIcon(NotificationKind kind) {
    switch (kind) {
      case NotificationKind.prayer:
        return Icons.mosque;
      case NotificationKind.preAdhan:
        return Icons.timer;
      case NotificationKind.iqama:
        return Icons.groups;
      case NotificationKind.azkar:
        return Icons.spa;
      case NotificationKind.dailyAyah:
        return Icons.auto_stories;
      case NotificationKind.wird:
        return Icons.menu_book;
      case NotificationKind.event:
        return Icons.event;
      case NotificationKind.prayerLog:
        return Icons.fact_check_outlined;
      case NotificationKind.friday:
        return Icons.auto_stories_outlined;
      case NotificationKind.test:
        return Icons.science;
    }
  }

  String _kindLabel(NotificationKind kind) {
    switch (kind) {
      case NotificationKind.prayer:
        return context.tr('notif_kind_prayer');
      case NotificationKind.preAdhan:
        return context.tr('notif_kind_pre');
      case NotificationKind.iqama:
        return context.tr('notif_kind_iqama');
      case NotificationKind.azkar:
        return context.tr('notif_kind_azkar');
      case NotificationKind.dailyAyah:
        return context.tr('notif_kind_ayah');
      case NotificationKind.wird:
        return context.tr('notif_kind_wird');
      case NotificationKind.event:
        return context.tr('notif_kind_event');
      case NotificationKind.prayerLog:
        return context.tr('notif_kind_log');
      case NotificationKind.friday:
        return context.tr('notif_kind_friday');
      case NotificationKind.test:
        return context.tr('send_test');
    }
  }
}

/// A titled row with a switch at the end, for use inside a card whose own
/// padding already frames it.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.body(
                          context,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                          color: tokens.ink,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.inkFaint,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                AppSwitch(
                  value: value,
                  onChanged: onChanged,
                  semanticLabel: title,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One option in a pick-one list: a check, a name, an optional note and an
/// optional trailing control (a preview button).
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey(selected),
                  size: 22,
                  color: selected ? tokens.brand : tokens.inkFaint,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.body(
                          context,
                          fontSize: 15,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: tokens.ink,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.inkFaint,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable row that leads somewhere (or unfolds something) from inside a
/// card.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.expanded,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  /// Non-null for a row that unfolds; it then shows a turning chevron.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: [
              AppIconTile(icon, role: AppIconRole.row),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: tokens.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (expanded != null)
                AnimatedRotation(
                  turns: expanded! ? 0.5 : 0,
                  duration: AppMotion.base,
                  child: Icon(
                    Icons.expand_more_rounded,
                    size: 24,
                    color: tokens.inkFaint,
                  ),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: tokens.inkFaint,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
