import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/update_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../shared/providers/app_update_provider.dart';

/// Check-and-install sheet used from Settings and from the startup prompt.
class AppUpdateDialog extends ConsumerWidget {
  const AppUpdateDialog({super.key});

  static Future<void> present(
    BuildContext context,
    WidgetRef ref, {
    bool forceCheck = false,
  }) async {
    final notifier = ref.read(appUpdateProvider.notifier);
    final current = ref.read(appUpdateProvider);
    if (forceCheck ||
        current.release == null ||
        current.status == AppUpdateStatus.idle ||
        current.status == AppUpdateStatus.failed) {
      await notifier.check(force: true);
    }
    if (!context.mounted) {
      return;
    }

    final next = ref.read(appUpdateProvider);
    if (next.status == AppUpdateStatus.current || next.release == null) {
      // A check that could not reach GitHub says so, and offers to try again.
      // A check that succeeded names both builds — the one installed and the
      // newest published — because "you are on the latest version" is a claim
      // the reader cannot check, and has no way to challenge when they think
      // it is wrong.
      final failed = next.status == AppUpdateStatus.failed;
      final language = Localizations.localeOf(context).languageCode;

      final message =
          failed
              ? context.tr(next.messageKey ?? 'app_update_failed')
              : AppLocalizations.translate(
                language,
                'app_update_current',
                replacements: {
                  'installed':
                      next.currentLabel.isEmpty ? '—' : next.currentLabel,
                  'latest': next.release?.label ?? '—',
                },
              );

      AppToast.show(
        context,
        message,
        type: failed ? AppToastType.error : AppToastType.info,
        duration: const Duration(seconds: 6),
        actionLabel: failed ? context.tr('retry') : null,
        onAction: failed ? () => present(context, ref, forceCheck: true) : null,
      );
      return;
    }

    await AppSheet.show<void>(
      context: context,
      title: context.tr('app_update_available_title'),
      // Never dismissible by a tap outside. Once the download starts there is
      // no way to bring the sheet back, and a download nobody can see is one
      // nobody can cancel or tell has finished. Every exit is a button.
      dismissible: false,
      builder: (_) => const AppUpdateDialog(),
    );
  }

  /// "١.٥.٠" — the name people know a version by, in their own digits. The
  /// build number stays in the comparison and out of the sentence: a
  /// seven-digit versionCode means nothing to anyone holding the phone.
  static String versionText(BuildContext context, AppRelease release) =>
      localizeDigits(context, release.versionName);

  /// "٨٦٫٨ ميجابايت" / "86.8 MB".
  static String sizeText(BuildContext context, int bytes) {
    if (bytes <= 0) {
      return '';
    }
    final language = Localizations.localeOf(context).languageCode;
    final megabytes = bytes >= 1000000;
    var value =
        megabytes
            ? (bytes / 1000000).toStringAsFixed(1)
            : '${(bytes / 1000).round()}';
    if (language == 'ar') {
      value = localizeDigits(context, value).replaceAll('.', '٫');
    }
    return AppLocalizations.translate(
      language,
      megabytes ? 'size_mb' : 'size_kb',
      replacements: {'value': value},
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appUpdateProvider);
    final release = state.release;
    final language = Localizations.localeOf(context).languageCode;
    final tokens = context.tokens;
    final busy =
        state.status == AppUpdateStatus.downloading ||
        state.status == AppUpdateStatus.installing;

    // Android's installer takes over at this point and the app is about to be
    // replaced; there is nothing left to cancel.
    final installing = state.status == AppUpdateStatus.installing;
    final percent = state.progress?.percent;

    // Only what the reader can use: which version, how big, and what changed
    // — in the language the app is in. This used to print the version code,
    // the installed build, a note about CPU packages, and then the raw GitHub
    // release body: English in an Arabic dialog, backticks and all.
    final whatsNew = release?.whatsNewIn(language) ?? const <String>[];
    final showVersion =
        release != null &&
        UpdateService.compareVersionNames(
              release.versionName,
              state.currentVersionName,
            ) !=
            0;
    final size = sizeText(context, release?.apkBytes ?? 0);

    return PopScope(
      // The back button is the other way a sheet gets dismissed, and it has
      // to be closed off for the same reason the barrier is.
      canPop: !busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (release != null && showVersion || size.isNotEmpty)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (release != null && showVersion)
                  _Pill(
                    icon: Icons.new_releases_rounded,
                    text: AppLocalizations.translate(
                      language,
                      'app_update_version',
                      replacements: {'version': versionText(context, release)},
                    ),
                    strong: true,
                  ),
                if (size.isNotEmpty)
                  _Pill(
                    icon: Icons.download_rounded,
                    text: AppLocalizations.translate(
                      language,
                      'app_update_size',
                      replacements: {'size': size},
                    ),
                  ),
              ],
            ),
          if (whatsNew.isNotEmpty && !busy) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              context.tr('app_update_whats_new'),
              style: AppTextStyles.display(
                context,
                fontSize: 16,
                color: tokens.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.3,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in whatsNew)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 9),
                              child: Icon(
                                Icons.circle,
                                size: 6,
                                color: tokens.brand,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                line,
                                style: AppTextStyles.body(
                                  context,
                                  fontSize: 14.5,
                                  color: tokens.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (busy) ...[
            const SizedBox(height: AppSpacing.lg),
            // Null until the first byte arrives, so the bar is indeterminate
            // rather than sitting at a false zero.
            AppProgress.linear(
              height: 8,
              minWidth: 100,
              value: percent == null ? null : (percent / 100).clamp(0, 1),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    installing
                        ? context.tr('app_update_installing')
                        : AppLocalizations.translate(
                          language,
                          'app_update_downloading',
                          replacements: {
                            'percent': localizeDigits(
                              context,
                              '${percent ?? 0}',
                            ),
                          },
                        ),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
                if (!installing && percent != null && release != null)
                  Text(
                    // Derived from the percent against a size GitHub gave us,
                    // so the megabytes are honest about the total even though
                    // the plugin only reports a percentage.
                    AppLocalizations.translate(
                      language,
                      'app_update_downloaded',
                      replacements: {
                        'done': sizeText(
                          context,
                          (release.apkBytes * percent / 100).round(),
                        ),
                        'total': sizeText(context, release.apkBytes),
                      },
                    ),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
              ],
            ),
          ],
          if (state.status == AppUpdateStatus.failed) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              context.tr(state.messageKey ?? 'app_update_failed'),
              style: AppTextStyles.caption(context, color: tokens.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          if (busy && !installing)
            AppGlassButton(
              label: context.tr('cancel'),
              expand: true,
              onPressed: () {
                ref.read(appUpdateProvider.notifier).cancelDownload();
              },
            ),
          if (!busy) ...[
            AppGlassButton(
              label: context.tr('app_update_now'),
              icon: Icons.system_update_alt_rounded,
              style: AppButtonStyle.primary,
              expand: true,
              onPressed:
                  !state.canInstall
                      ? null
                      : () => unawaited(
                        ref.read(appUpdateProvider.notifier).download(),
                      ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: AppGlassButton(
                    label: context.tr('app_update_later'),
                    style: AppButtonStyle.quiet,
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                Expanded(
                  child: AppGlassButton(
                    label: context.tr('app_update_skip'),
                    style: AppButtonStyle.quiet,
                    expand: true,
                    onPressed: () async {
                      await ref.read(appUpdateProvider.notifier).skip();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, this.strong = false});

  final IconData icon;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = strong ? tokens.brand : tokens.inkMuted;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: (strong ? tokens.brand : tokens.ink).withValues(alpha: 0.10),
        borderRadius: AppRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              text,
              style: AppTextStyles.caption(context, color: color).copyWith(
                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
