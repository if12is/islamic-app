import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../shared/providers/app_providers.dart';

/// Choose where the app thinks you are: follow the device, or pin a city.
///
/// Pinning matters for people who keep location off, and for anyone who wants
/// their home city's times while travelling.
class LocationPickerSheet extends ConsumerStatefulWidget {
  const LocationPickerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('location_settings'),
      builder: (_) => const LocationPickerSheet(),
    );
  }

  @override
  ConsumerState<LocationPickerSheet> createState() =>
      _LocationPickerSheetState();
}

class _LocationPickerSheetState extends ConsumerState<LocationPickerSheet> {
  final TextEditingController _controller = TextEditingController();

  Timer? _debounce;
  List<PlaceSuggestion> _results = const [];
  bool _searching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final languageCode = ref.read(localeProvider).languageCode;
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
      });
      return;
    }

    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final results = await LocationService.search(
        value,
        languageCode: languageCode,
      );
      if (mounted) {
        setState(() {
          _results = results;
          _searching = false;
        });
      }
    });
  }

  Future<void> _useAutomatic() async {
    await applyLocationChoice(ref);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _pick(PlaceSuggestion place) async {
    await applyLocationChoice(ref, place: place);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isManual = ref.watch(locationIsManualProvider);
    final label = ref.watch(locationLabelProvider).value ?? '';

    return Directionality(
      textDirection: context.appTextDirection,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('location_settings_desc'),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          AppSettingsSection(
            children: [
              AppListTile(
                icon: Icons.my_location_rounded,
                title: context.tr('location_automatic'),
                subtitle:
                    isManual
                        ? context.tr('location_automatic_desc')
                        : (label.isEmpty ? context.tr('location') : label),
                trailing:
                    isManual
                        ? null
                        : Icon(Icons.check_circle_rounded, color: tokens.brand),
                onTap: _useAutomatic,
              ),
            ],
          ),
          AppTextField(
            controller: _controller,
            onChanged: _onQueryChanged,
            textInputAction: TextInputAction.search,
            prefixIcon: Icons.search_rounded,
            hintText: context.tr('location_search_hint'),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_searching)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(child: AppProgress.circular()),
            )
          else if (_results.isEmpty && _controller.text.trim().length >= 2)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                context.tr('location_no_results'),
                textAlign: TextAlign.center,
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            )
          else if (_results.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(
                child: AppSettingsSection(
                  children: [
                    for (final place in _results)
                      AppListTile(
                        leading: const AppIconTile(
                          Icons.place_outlined,
                          role: AppIconRole.row,
                          tone: AppIconTone.neutral,
                        ),
                        title: place.label,
                        subtitle:
                            '${place.latitude.toStringAsFixed(3)}, '
                            '${place.longitude.toStringAsFixed(3)}',
                        onTap: () => _pick(place),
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
