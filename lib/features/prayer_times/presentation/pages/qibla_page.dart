import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/utils/qibla_math.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/app_providers.dart';
import '../widgets/location_picker_sheet.dart';
import '../widgets/qibla_compass.dart';

/// The qibla, on its own screen.
///
/// Everything here answers one question, so nothing else competes for the
/// space: which way to turn. The place is named at the top — a prayer
/// direction computed from coordinates the user cannot read is a direction
/// they cannot check.
class QiblaPage extends ConsumerWidget {
  const QiblaPage({super.key, this.headingStream});

  /// A heading source to use instead of the device compass (tests, previews).
  final Stream<double>? headingStream;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final coordinatesAsync = ref.watch(currentLocationCoordinatesProvider);
    final label = ref.watch(locationLabelProvider).value ?? '';

    return AppScaffold(
      title: 'qibla_direction',
      showBack: true,
      body: coordinatesAsync.when(
        loading: () => const Center(child: AppProgress.circular(size: 28)),
        error:
            (_, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppIconTile(
                      Icons.location_off_outlined,
                      role: AppIconRole.feature,
                      tone: AppIconTone.neutral,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      context.tr('location_unknown'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(context),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppGlassButton(
                      label: context.tr('location_settings'),
                      icon: Icons.place_outlined,
                      onPressed: () => LocationPickerSheet.show(context),
                    ),
                  ],
                ),
              ),
            ),
        data: (coordinates) {
          final bearing = QiblaMath.bearingTo(
            latitude: coordinates.latitude,
            longitude: coordinates.longitude,
          );
          final distance = QiblaMath.distanceToKaabaKm(
            latitude: coordinates.latitude,
            longitude: coordinates.longitude,
          );

          return Builder(
            builder:
                (context) => ListView(
                  padding: AppScaffold.scrollPaddingOf(context),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width - 80,
                        ),
                        child: AppGlassButton(
                          label:
                              label.isEmpty
                                  ? context.tr('location_unknown')
                                  : label,
                          icon: Icons.place_rounded,
                          onPressed: () => LocationPickerSheet.show(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Center(
                      child: LayoutBuilder(
                        builder:
                            (context, c) => QiblaCompass(
                              qiblaBearing: bearing,
                              alignedText: context.tr(
                                'qibla_correct_direction',
                              ),
                              headingStream: headingStream,
                              size: c.maxWidth.clamp(240.0, 300.0),
                            ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      children: [
                        Expanded(
                          child: _Fact(
                            icon: Icons.explore_outlined,
                            label: context.tr('qibla_bearing'),
                            value: localizeDigits(
                              context,
                              '${bearing.round()}°',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _Fact(
                            icon: Icons.straighten_rounded,
                            label: context.tr('qibla_distance'),
                            value: localizeDigits(
                              context,
                              '${distance.round()} '
                              '${context.tr('kilometre_short')}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: Text(
                        context.tr('qibla_precision_desc'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
          );
        },
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          AppIconTile(icon, role: AppIconRole.row, tone: AppIconTone.neutral),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(
                    context,
                    color: tokens.inkMuted,
                    fontSize: 12,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: AppTextStyles.display(context, fontSize: 17),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
