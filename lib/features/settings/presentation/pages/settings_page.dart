import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassLargeTitleController;
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/distribution.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/models/notification_preferences.dart';
import '../../../../core/services/backup_service.dart';
import '../../../../core/services/code_push.dart';
import '../../../../core/services/crash_reporting.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/play_update_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/glass_style_settings_section.dart';
import '../../../../core/widgets/photo_credits.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/providers/app_update_provider.dart';
import '../../../broadcasts/presentation/pages/broadcasts_page.dart';
import '../../../prayer_times/presentation/pages/hijri_calendar_page.dart';
import '../../../prayer_times/presentation/pages/prayer_settings_page.dart';
import '../../../quran/domain/entities/riwaya.dart';
import '../../../quran/presentation/pages/playlists_page.dart';
import '../../../quran/presentation/providers/bookmarks_provider.dart';
import '../../../quran/presentation/providers/reader_settings_provider.dart';
import '../../../quran/presentation/providers/reading_history_provider.dart';
import '../widgets/app_text_scale_card.dart';
import '../widgets/display_font_card.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/profile_header.dart';
import '../widgets/staggered_entrance.dart';
import 'design_gallery_page.dart';
import 'notification_center_page.dart';
import '../../../../core/services/seasonal_settings.dart';
import '../../../../core/services/seasonal_theme.dart';
import 'seasonal_settings_page.dart';
import 'storage_page.dart';
import 'zakat_page.dart';

/// Settings, as an inset-grouped list under a collapsing large title.
///
/// Each group is one flat [AppSettingsSection] (a card of hairline-separated
/// rows), so the whole page costs no glass layers beyond the header; the one
/// glass-looking thing on it is the live preview inside the "Glass" section.
class SettingsPage extends ConsumerStatefulWidget {
  final VoidCallback? onBackHome;

  const SettingsPage({super.key, this.onBackHome});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final GlassLargeTitleController _largeTitle = GlassLargeTitleController();

  /// The code push patch running, shown beside the version when there is one.
  int _patch = 0;

  /// "1.9.0", read only when there is a patch to name.
  String _version = '';

  @override
  void initState() {
    super.initState();
    CrashReporting.instance.configured.addListener(_refresh);
    CrashReporting.instance.enabled.addListener(_refresh);
    _readPatch();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _readPatch() async {
    final patch = await CodePush.currentPatch() ?? 0;
    if (patch <= 0) return;
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _patch = patch;
      _version = info.version;
    });
  }

  @override
  void dispose() {
    CrashReporting.instance.configured.removeListener(_refresh);
    CrashReporting.instance.enabled.removeListener(_refresh);
    _largeTitle.dispose();
    super.dispose();
  }

  void _handleBack() {
    final onBackHome = widget.onBackHome;
    if (onBackHome != null) {
      onBackHome();
      return;
    }

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final sections = _sections(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          return;
        }
        _handleBack();
      },
      child: AppScaffold(
        title: 'settings',
        showBack: true,
        onBack: _handleBack,
        largeTitleController: _largeTitle,
        scrollUnderBar: true,
        body: Builder(
          builder: (context) {
            final pad = AppScaffold.scrollPaddingOf(context);
            return CustomScrollView(
              controller: _largeTitle.scrollController,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(top: pad.top),
                  sliver: AppLargeTitle(
                    text: context.tr('settings'),
                    controller: _largeTitle,
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    pad.left,
                    0,
                    pad.right,
                    pad.bottom,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      for (var i = 0; i < sections.length; i++)
                        StaggeredEntrance(index: i, child: sections[i]),
                    ]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final notificationPrefs = ref.watch(notificationPreferencesProvider);
    final prayerMethod = ref.watch(prayerMethodProvider);
    final seasonalIntroEnabled = ref.watch(seasonalIntroEnabledProvider);
    final seasonalState = ref.watch(seasonalStateProvider);
    final seasonalMode = ref.watch(
      seasonalSettingsProvider.select((s) => s.mode),
    );
    final edition = ref.watch(
      readerSettingsProvider.select((settings) => settings.edition),
    );
    final isDark = themeMode == ThemeMode.dark;

    return [
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: ProfileHeader(onEdit: _editProfile),
      ),

      // First among the controls, because someone who cannot read the page
      // cannot use the rest of it. It shows its own effect: each choice is
      // drawn at the size it sets.
      const Padding(
        padding: EdgeInsets.only(bottom: AppSpacing.lg),
        child: AppTextScaleCard(),
      ),
      const Padding(
        padding: EdgeInsets.only(bottom: AppSpacing.lg),
        child: DisplayFontCard(),
      ),

      AppSettingsSection(
        header: context.tr('settings_section_notifications'),
        footer: context.tr('settings_prayer_alerts_hint'),
        children: [
          AppSwitchTile(
            icon: Icons.notifications_active_rounded,
            title: context.tr('adhan_notifications'),
            subtitle: context.tr(
              notificationPrefs.masterEnabled
                  ? 'settings_notifications_on'
                  : 'settings_notifications_off',
            ),
            value: notificationPrefs.masterEnabled,
            onChanged: _setNotificationsEnabled,
          ),
          _PrayerAlertRow(
            prefs: notificationPrefs,
            onToggle: _togglePrayerAlert,
          ),
          AppListTile(
            icon: Icons.tune_rounded,
            title: context.tr('notification_center'),
            subtitle: context.tr('notification_center_desc'),
            chevron: true,
            onTap: () => _push(const NotificationCenterPage()),
          ),
        ],
      ),

      AppSettingsSection(
        header: context.tr('settings_section_prayer'),
        children: [
          AppListTile(
            icon: Icons.calculate_rounded,
            title: context.tr('calculation_method'),
            subtitle: context.tr(
              AppConstants.prayerCalculationMethods[prayerMethod] ??
                  'calc_method_egypt',
            ),
            chevron: true,
            onTap: () => _openMethodSheet(prayerMethod),
          ),
          AppListTile(
            icon: Icons.more_time_rounded,
            title: context.tr('prayer_calculation_settings'),
            subtitle: context.tr('manual_offsets_desc'),
            chevron: true,
            onTap: () => _push(const PrayerSettingsPage()),
          ),
          AppListTile(
            icon: Icons.calendar_month_rounded,
            title: context.tr('hijri_calendar'),
            subtitle: context.tr('hijri_calendar_desc'),
            chevron: true,
            onTap: () => _push(const HijriCalendarPage()),
          ),
        ],
      ),

      AppSettingsSection(
        header: context.tr('settings_section_appearance'),
        children: [
          _SegmentRow(
            icon: Icons.language_rounded,
            title: context.tr('language'),
            child: PillSelector<String>(
              scrollable: false,
              compact: true,
              value: locale.languageCode == 'ar' ? 'ar' : 'en',
              options: [
                PillOption(value: 'ar', label: context.tr('language_arabic')),
                PillOption(value: 'en', label: context.tr('language_english')),
              ],
              onChanged:
                  (code) => ref.read(localeProvider.notifier).setLocale(code),
            ),
          ),
          _SegmentRow(
            icon: isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
            title: context.tr('appearance'),
            child: PillSelector<ThemeMode>(
              scrollable: false,
              compact: true,
              value: isDark ? ThemeMode.dark : ThemeMode.light,
              options: [
                PillOption(
                  value: ThemeMode.light,
                  label: context.tr('light_mode'),
                ),
                PillOption(
                  value: ThemeMode.dark,
                  label: context.tr('dark_mode_on'),
                ),
              ],
              onChanged:
                  (mode) => ref.read(themeModeProvider.notifier).setTheme(mode),
            ),
          ),
          AppListTile(
            icon: Icons.menu_book_rounded,
            title: context.tr('riwaya'),
            subtitle: edition.nameAr,
            chevron: true,
            onTap: _openRiwayaSheet,
          ),
          AppListTile(
            icon: Icons.palette_rounded,
            title: context.tr('seasonal_look_title'),
            subtitle: switch (seasonalMode) {
              SeasonalMode.auto => context.tr('seasonal_mode_auto'),
              SeasonalMode.off => context.tr('seasonal_mode_off'),
              SeasonalMode.pinned => context
                  .tr('seasonal_status_pinned')
                  .replaceAll(
                    '{name}',
                    context.tr(SeasonalTheme.nameKey(seasonalState.event)),
                  ),
            },
            chevron: true,
            onTap: () => _push(const SeasonalSettingsPage()),
          ),
          AppSwitchTile(
            icon: Icons.movie_filter_rounded,
            title: context.tr('seasonal_intro'),
            subtitle: context.tr('seasonal_intro_desc'),
            value: seasonalIntroEnabled,
            onChanged:
                (value) => ref
                    .read(seasonalIntroEnabledProvider.notifier)
                    .setEnabled(value),
          ),
        ],
      ),

      // The "Glass" group: quality, style, intensity, reduce transparency,
      // with its own live preview.
      const GlassStyleSettingsSection(),

      AppSettingsSection(
        header: context.tr('settings_section_tools'),
        children: [
          AppListTile(
            icon: Icons.balance_rounded,
            title: context.tr('zakat'),
            subtitle: context.tr('zakat_tool_desc'),
            chevron: true,
            onTap: () => _push(const ZakatPage()),
          ),
          AppListTile(
            icon: Icons.radio_rounded,
            title: context.tr('broadcasts'),
            subtitle: context.tr('broadcasts_desc'),
            chevron: true,
            onTap: () => BroadcastsPage.open(context),
          ),
          AppListTile(
            icon: Icons.playlist_play_rounded,
            title: context.tr('playlists'),
            subtitle: context.tr('playlists_desc'),
            chevron: true,
            onTap: () => PlaylistsPage.open(context),
          ),
        ],
      ),

      AppSettingsSection(
        header: context.tr('settings_section_data'),
        children: [
          AppListTile(
            icon: Icons.storage_rounded,
            title: context.tr('storage'),
            subtitle: context.tr('storage_desc'),
            chevron: true,
            onTap: () => StoragePage.open(context),
          ),
          AppListTile(
            icon: Icons.cloud_sync_rounded,
            title: context.tr('backup'),
            subtitle: context.tr('backup_desc'),
            chevron: true,
            onTap: _openBackupSheet,
          ),
          AppListTile(
            icon: Icons.system_update_alt_rounded,
            title: context.tr('app_update'),
            subtitle:
                AppDistribution.isPlayStore
                    ? _playUpdateSubtitle(context)
                    : _updateSubtitle(context),
            chevron: true,
            onTap:
                AppDistribution.isPlayStore
                    ? _checkPlayUpdate
                    : () =>
                        AppUpdateDialog.present(context, ref, forceCheck: true),
          ),
          if (CrashReporting.instance.configured.value)
            AppSwitchTile(
              icon: Icons.bug_report_rounded,
              title: context.tr('crash_reports'),
              subtitle: context.tr('crash_reports_desc'),
              value: CrashReporting.instance.enabled.value,
              onChanged: CrashReporting.instance.setEnabled,
            ),
          AppListTile(
            icon: Icons.photo_library_rounded,
            title: context.tr('photo_credits'),
            subtitle: context.tr('photo_credits_desc'),
            chevron: true,
            onTap: () => PhotoCreditsSheet.show(context),
          ),
        ],
      ),

      AppSettingsSection(
        header: context.tr('settings_section_labs'),
        children: [
          AppListTile(
            icon: Icons.widgets_rounded,
            title: context.tr('design_gallery'),
            subtitle: context.tr('design_gallery_desc'),
            chevron: true,
            onTap: () => _push(const DesignGalleryPage()),
          ),
        ],
      ),

      // The one gold thing on the page.
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: HeroCard(
          label: context.tr('settings_section_support'),
          title: context.tr('contact_us'),
          subtitle: context.tr('contact_us_desc'),
          actionLabel: context.tr('send_message'),
          ornament: HeroOrnament.crescent,
          height: 168,
          onTap: _sendMessage,
        ),
      ),

      AppSettingsSection(
        children: [
          AppListTile(
            icon: Icons.logout_rounded,
            title: context.tr('logout'),
            destructive: true,
            onTap: _logout,
          ),
        ],
      ),
    ];
  }

  // ---------------------------------------------------------------- profile

  Future<void> _editProfile() async {
    final profile = ref.read(userProfileProvider);
    final nameController = TextEditingController(text: profile.name);
    final locationController = TextEditingController(text: profile.location);

    final saved = await AppSheet.show<bool>(
      context: context,
      title: context.tr('edit_profile'),
      builder:
          (sheetContext) => _ProfileForm(
            nameController: nameController,
            locationController: locationController,
            onDone: (ok) => Navigator.of(sheetContext).pop(ok),
          ),
    );

    final name = nameController.text;
    final location = locationController.text;
    nameController.dispose();
    locationController.dispose();

    if (saved != true) {
      return;
    }
    if (!InputValidators.isDisplayName(name) ||
        !InputValidators.isLocationLabel(location)) {
      if (mounted) {
        AppToast.show(
          context,
          context.tr('profile_invalid'),
          type: AppToastType.warning,
        );
      }
      return;
    }

    await ref
        .read(userProfileProvider.notifier)
        .update(name: name, location: location);
    if (mounted) {
      AppToast.show(
        context,
        context.tr('profile_saved'),
        type: AppToastType.success,
      );
    }
  }

  // ---------------------------------------------------------------- update

  /// The Play build: Play owns updates, so ask it, and fall back to the
  /// store listing when it cannot be asked.
  Future<void> _checkPlayUpdate() async {
    final outcome = await PlayUpdateService.checkNow();
    if (!mounted) return;
    switch (outcome) {
      case PlayUpdateOutcome.started:
        return;
      case PlayUpdateOutcome.upToDate:
        AppToast.show(
          context,
          context.tr('app_update_play_latest'),
          type: AppToastType.success,
        );
      case PlayUpdateOutcome.unavailable:
        await launchUrl(
          Uri.parse(AppDistribution.playStoreUrl),
          mode: LaunchMode.externalApplication,
        );
    }
  }

  String _playUpdateSubtitle(BuildContext context) {
    final description = context.tr('app_update_play_desc');
    if (_patch <= 0) return description;
    final version = AppLocalizations.translate(
      Localizations.localeOf(context).languageCode,
      'app_version_patch',
      replacements: {'version': _version, 'patch': '$_patch'},
    );
    return '$description $version';
  }

  String _updateSubtitle(BuildContext context) {
    final state = ref.watch(appUpdateProvider);
    final language = Localizations.localeOf(context).languageCode;
    switch (state.status) {
      case AppUpdateStatus.checking:
        return context.tr('app_update_checking');
      case AppUpdateStatus.available:
        final release = state.release;
        return AppLocalizations.translate(
          language,
          'app_update_available',
          replacements: {
            'version':
                release == null
                    ? ''
                    : AppUpdateDialog.versionText(context, release),
            'size': AppUpdateDialog.sizeText(context, release?.apkBytes ?? 0),
          },
        );
      case AppUpdateStatus.downloading:
        return AppLocalizations.translate(
          language,
          'app_update_downloading',
          replacements: {'percent': '${state.progress?.percent ?? 0}'},
        );
      case AppUpdateStatus.installing:
        return context.tr('app_update_installing');
      case AppUpdateStatus.failed:
        return context.tr('app_update_failed');
      case AppUpdateStatus.current:
        return AppLocalizations.translate(
          language,
          'app_update_current',
          replacements: {
            'installed': state.currentLabel.isEmpty ? '—' : state.currentLabel,
            'latest': state.release?.label ?? '—',
          },
        );
      case AppUpdateStatus.idle:
        return context.tr('app_update_desc');
    }
  }

  // ---------------------------------------------------------------- sheets

  Future<void> _openMethodSheet(int current) async {
    await AppSheet.show<void>(
      context: context,
      title: context.tr('calculation_method'),
      builder:
          (sheetContext) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Text(
                  sheetContext.tr('calc_method_desc'),
                  style: AppTextStyles.caption(
                    sheetContext,
                    color: sheetContext.tokens.inkMuted,
                  ),
                ),
              ),
              for (final entry in AppConstants.prayerCalculationMethods.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _ChoiceCard(
                    title: sheetContext.tr(entry.value),
                    subtitle:
                        AppConstants.prayerCalculationRegions[entry.key] == null
                            ? null
                            : sheetContext.tr(
                              AppConstants.prayerCalculationRegions[entry.key]!,
                            ),
                    selected: entry.key == current,
                    onTap: () {
                      ref
                          .read(prayerMethodProvider.notifier)
                          .setMethod(entry.key);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                ),
            ],
          ),
    );
  }

  /// The three readings, reachable from Settings so the choice does not wait
  /// on opening a surah.
  Future<void> _openRiwayaSheet() async {
    await AppSheet.show<void>(
      context: context,
      title: context.tr('riwaya'),
      builder: (sheetContext) => const _RiwayaPicker(),
    );
  }

  /// Export everything to a file, or restore from one.
  Future<void> _openBackupSheet() async {
    await AppSheet.show<void>(
      context: context,
      title: context.tr('backup'),
      builder:
          (sheetContext) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                child: Text(
                  sheetContext.tr('backup_explain'),
                  style: AppTextStyles.caption(
                    sheetContext,
                    color: sheetContext.tokens.inkMuted,
                  ),
                ),
              ),
              AppSettingsSection(
                children: [
                  AppListTile(
                    icon: Icons.ios_share_rounded,
                    title: sheetContext.tr('backup_export'),
                    subtitle: sheetContext.tr('backup_export_desc'),
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      await BackupService.exportBackup();
                    },
                  ),
                  AppListTile(
                    icon: Icons.restore_rounded,
                    title: sheetContext.tr('backup_import'),
                    subtitle: sheetContext.tr('backup_import_desc'),
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      await _restoreBackup();
                    },
                  ),
                ],
              ),
            ],
          ),
    );
  }

  Future<void> _restoreBackup() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final restoredMessage = context.tr('backup_restored');
    final invalidMessage = context.tr('backup_invalid');
    final versionMessage = context.tr('backup_newer_version');

    try {
      final summary = await BackupService.importBackup();
      if (summary == null) {
        return;
      }
      // Both hold their list in memory and write it back on the next save,
      // which would put the pre-restore places straight back over the
      // restored ones.
      await CrashReporting.instance.reload();
      container
        ..invalidate(readingHistoryProvider)
        ..invalidate(lastReadProvider);
      if (!mounted) {
        return;
      }
      AppToast.show(
        context,
        // The tasbeeh total is named because it is the number people are
        // most afraid of losing, and seeing it come back is the proof.
        '$restoredMessage — '
        '${summary.bookmarks} · ${summary.readingDays} · '
        '${summary.hifzItems}'
        '${summary.tasbeehTotal > 0 ? ' · ${summary.tasbeehTotal}' : ''}',
        type: AppToastType.success,
        duration: const Duration(seconds: 6),
      );
    } on BackupException catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.show(
        context,
        error.isWrongVersion ? versionMessage : invalidMessage,
        type: AppToastType.error,
      );
    }
  }

  // ---------------------------------------------------------- notifications

  Future<void> _setNotificationsEnabled(bool enabled) async {
    if (enabled) {
      final title = context.tr('adhan_notifications');
      final body = context.tr('notifications_enabled_body');
      final deniedMessage = context.tr('notifications_permission_denied');
      final granted = await NotificationService.requestPermissions();
      if (!granted) {
        if (mounted) {
          AppToast.show(context, deniedMessage, type: AppToastType.warning);
        }
        return;
      }
      await ref
          .read(notificationPreferencesProvider.notifier)
          .setMasterEnabled(true);
      await NotificationService.showNow(title: title, body: body);
    } else {
      await ref
          .read(notificationPreferencesProvider.notifier)
          .setMasterEnabled(false);
      if (mounted) {
        AppToast.show(context, context.tr('notifications_disabled'));
      }
    }
  }

  Future<void> _togglePrayerAlert(String prayerId) async {
    await ref
        .read(notificationPreferencesProvider.notifier)
        .togglePrayer(prayerId);
  }

  // ---------------------------------------------------------------- contact

  Future<void> _sendMessage() async {
    final subject = context.tr('contact_email_subject');
    final invalidMessage = context.tr('contact_message_invalid');
    final launchFailed = context.tr('contact_launch_failed');
    final messageController = TextEditingController();
    final sent = await AppSheet.show<bool>(
      context: context,
      title: context.tr('send_message'),
      builder:
          (sheetContext) => _MessageForm(
            controller: messageController,
            onDone: (ok) => Navigator.of(sheetContext).pop(ok),
          ),
    );

    final message = messageController.text;
    messageController.dispose();
    if (sent != true) {
      return;
    }
    if (!InputValidators.isFeedbackMessage(message)) {
      if (mounted) {
        AppToast.show(context, invalidMessage, type: AppToastType.warning);
      }
      return;
    }

    final uri = Uri.parse(
      'mailto:${AppConstants.supportEmail}'
      '?subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(InputValidators.sanitizeMessage(message))}',
    );

    try {
      final launched = await launchUrl(uri);
      if (!launched && mounted) {
        AppToast.show(context, launchFailed, type: AppToastType.error);
      }
    } catch (error, stackTrace) {
      AppLogger.error('Failed to open mail app', error, stackTrace);
      if (mounted) {
        AppToast.show(context, launchFailed, type: AppToastType.error);
      }
    }
  }

  Future<void> _logout() async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: context.tr('logout'),
      message: context.tr('logout_confirm'),
      confirmLabel: context.tr('logout'),
      destructive: true,
    );

    if (!confirmed) {
      return;
    }

    await ref.read(userProfileProvider.notifier).clear();
    await ref
        .read(notificationPreferencesProvider.notifier)
        .setMasterEnabled(false);
    ref.read(mainTabIndexProvider.notifier).openHome();

    if (!mounted) {
      return;
    }

    AppToast.show(context, context.tr('logged_out'));
  }
}

// ---------------------------------------------------------------------------
// Rows and forms
// ---------------------------------------------------------------------------

/// A row whose control is wide (a segmented control): the title sits on top
/// with its icon, the control spans the row beneath it.
class _SegmentRow extends StatelessWidget {
  const _SegmentRow({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md + 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(icon, role: AppIconRole.row),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(width: double.infinity, child: child),
        ],
      ),
    );
  }
}

/// The five daily prayers as tappable tiles; each one turns its own alert on
/// or off. They dim when the master switch above is off.
class _PrayerAlertRow extends StatelessWidget {
  const _PrayerAlertRow({required this.prefs, required this.onToggle});

  final NotificationPreferences prefs;
  final ValueChanged<String> onToggle;

  static const _prayers = <(String, IconData)>[
    ('fajr', Icons.wb_twilight_rounded),
    ('dhuhr', Icons.wb_sunny_rounded),
    ('asr', Icons.wb_cloudy_rounded),
    ('maghrib', Icons.nights_stay_rounded),
    ('isha', Icons.bedtime_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: AnimatedOpacity(
        duration: AppMotion.base,
        opacity: prefs.masterEnabled ? 1 : 0.55,
        child: Row(
          children: [
            for (var i = 0; i < _prayers.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _PrayerAlertTile(
                  label: context.tr(_prayers[i].$1),
                  icon: _prayers[i].$2,
                  active: prefs.modeFor(_prayers[i].$1).isEnabled,
                  onTap: () => onToggle(_prayers[i].$1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrayerAlertTile extends StatefulWidget {
  const _PrayerAlertTile({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_PrayerAlertTile> createState() => _PrayerAlertTileState();
}

class _PrayerAlertTileState extends State<_PrayerAlertTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final active = widget.active;
    final foreground = active ? tokens.brand : tokens.inkFaint;

    return Semantics(
      button: true,
      selected: active,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1,
          duration: AppMotion.fast,
          curve: AppMotion.enter,
          child: AnimatedContainer(
            duration: AppMotion.base,
            curve: AppMotion.enter,
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(
              horizontal: 2,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color:
                  active
                      ? tokens.brand.withValues(alpha: 0.13)
                      : tokens.groundAlt.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(
                color:
                    active
                        ? tokens.brand.withValues(alpha: 0.38)
                        : Colors.transparent,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 24, color: foreground),
                const SizedBox(height: AppSpacing.xs + 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 12,
                      color: active ? tokens.brand : tokens.inkMuted,
                    ).copyWith(
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A selectable card for a sheet: a check mark, a title and a note.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.titleDirection,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final TextDirection? titleDirection;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Semantics(
      selected: selected,
      child: AppCard(
        raised: selected,
        accent: selected ? tokens.brandSoft : null,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  key: ValueKey(selected),
                  size: 28,
                  color: selected ? tokens.brand : tokens.inkFaint,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      textDirection: titleDirection,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: tokens.ink,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppTextStyles.caption(
                          context,
                          fontSize: 13.5,
                          color: tokens.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RiwayaPicker extends ConsumerWidget {
  const _RiwayaPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(
      readerSettingsProvider.select((settings) => settings.edition),
    );
    final tokens = context.tokens;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final edition in MushafEdition.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _ChoiceCard(
              title: edition.nameAr,
              titleDirection: TextDirection.rtl,
              subtitle: context.tr('riwaya_${edition.id}_note'),
              selected: selected == edition,
              onTap: () {
                ref.read(readerSettingsProvider.notifier).setEdition(edition);
                Navigator.of(context).pop();
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            context.tr('riwaya_applies_everywhere'),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.xs,
        bottom: AppSpacing.xs + 2,
      ),
      child: Text(
        text,
        style: AppTextStyles.caption(
          context,
          fontSize: 12.5,
          color: context.tokens.inkMuted,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _FormActions extends StatelessWidget {
  const _FormActions({
    required this.confirmLabel,
    required this.confirmIcon,
    required this.onDone,
  });

  final String confirmLabel;
  final IconData confirmIcon;
  final ValueChanged<bool> onDone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppGlassButton(
            label: context.tr('cancel'),
            expand: true,
            onPressed: () => onDone(false),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          flex: 2,
          child: AppGlassButton(
            label: confirmLabel,
            icon: confirmIcon,
            style: AppButtonStyle.primary,
            expand: true,
            onPressed: () => onDone(true),
          ),
        ),
      ],
    );
  }
}

class _ProfileForm extends StatelessWidget {
  const _ProfileForm({
    required this.nameController,
    required this.locationController,
    required this.onDone,
  });

  final TextEditingController nameController;
  final TextEditingController locationController;
  final ValueChanged<bool> onDone;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FieldLabel(context.tr('profile_name_label')),
          AppTextField(
            controller: nameController,
            prefixIcon: Icons.person_outline_rounded,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.lg),
          _FieldLabel(context.tr('profile_location_label')),
          AppTextField(
            controller: locationController,
            prefixIcon: Icons.place_outlined,
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: AppSpacing.xl),
          _FormActions(
            confirmLabel: context.tr('save'),
            confirmIcon: Icons.check_rounded,
            onDone: onDone,
          ),
        ],
      ),
    );
  }
}

class _MessageForm extends StatelessWidget {
  const _MessageForm({required this.controller, required this.onDone});

  final TextEditingController controller;
  final ValueChanged<bool> onDone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              context.tr('settings_contact_hint'),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
          AppTextField(
            controller: controller,
            hintText: context.tr('contact_message_hint'),
            minLines: 4,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
          ),
          const SizedBox(height: AppSpacing.xl),
          _FormActions(
            confirmLabel: context.tr('send_message'),
            confirmIcon: Icons.send_rounded,
            onDone: onDone,
          ),
        ],
      ),
    );
  }
}
