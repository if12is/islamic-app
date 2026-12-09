import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../shared/providers/app_providers.dart';
import 'location_picker_sheet.dart';

/// Says so when the times on screen are not for where the user is.
///
/// Without a fix the app has no place to calculate for. It used to fall back to
/// a fixed city and show it as if it were the user's own — a person anywhere
/// else read the wrong times with no hint that anything was off. This names the
/// reason (GPS off, permission missing, no signal) and offers the one step
/// that fixes it, or a city to pick by hand.
class LocationGuessBanner extends ConsumerStatefulWidget {
  const LocationGuessBanner({super.key});

  @override
  ConsumerState<LocationGuessBanner> createState() =>
      _LocationGuessBannerState();
}

class _LocationGuessBannerState extends ConsumerState<LocationGuessBanner>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the system settings: look again, the user may have fixed it.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final coordinates = ref.read(currentLocationCoordinatesProvider).value;
      if (coordinates != null && coordinates.isGuess) {
        retryLocation(ref);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final coordinates = ref.watch(currentLocationCoordinatesProvider).value;
    if (coordinates == null || !coordinates.isGuess) {
      return const SizedBox.shrink();
    }

    final tokens = context.tokens;
    final issue = coordinates.issue ?? LocationIssue.noFix;
    final language = Localizations.localeOf(context).languageCode;

    final body = AppLocalizations.translate(language, switch (issue) {
      LocationIssue.servicesOff => 'location_guess_services',
      LocationIssue.denied => 'location_guess_denied',
      LocationIssue.deniedForever => 'location_guess_forever',
      LocationIssue.noFix => 'location_guess_nofix',
    });
    final action = AppLocalizations.translate(language, switch (issue) {
      LocationIssue.servicesOff => 'location_guess_open_location',
      LocationIssue.denied => 'location_guess_allow',
      LocationIssue.deniedForever => 'location_guess_open_settings',
      LocationIssue.noFix => 'location_guess_retry',
    });

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        accent: Color.alphaBlend(
          tokens.gold.withValues(alpha: tokens.isDark ? 0.16 : 0.14),
          tokens.surface,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const AppIconTile(
                  Icons.location_off_rounded,
                  role: AppIconRole.row,
                  tone: AppIconTone.accent,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    context.tr('location_guess_title'),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(body, style: AppTextStyles.caption(context)),
            const SizedBox(height: AppSpacing.xs),
            Text(
              context.tr('location_guess_note'),
              style: AppTextStyles.caption(context),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                AppGlassButton(
                  label: context.tr('location_guess_pick'),
                  style: AppButtonStyle.quiet,
                  onPressed: () => LocationPickerSheet.show(context),
                ),
                AppGlassButton(
                  label: action,
                  style: AppButtonStyle.primary,
                  onPressed: () => _fix(issue),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _fix(LocationIssue issue) async {
    try {
      switch (issue) {
        case LocationIssue.servicesOff:
          await Geolocator.openLocationSettings();
        case LocationIssue.deniedForever:
          await Geolocator.openAppSettings();
        case LocationIssue.denied:
          await Geolocator.requestPermission();
          if (mounted) {
            retryLocation(ref);
          }
        case LocationIssue.noFix:
          retryLocation(ref);
      }
    } catch (e) {
      // The settings screens are not reachable everywhere (the web, for one).
      // Trying again is still the right thing to do.
      AppLogger.warning('Could not open the location settings: $e');
      if (mounted) {
        retryLocation(ref);
      }
    }
  }
}
