import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/seasonal_settings.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../shared/providers/app_providers.dart';

/// Asks, once per season, whether a pinned user wants the real season for its
/// days — "Eid has begun: wear the Eid look during its days only, then go back
/// to your choice?".
///
/// It never changes a pinned choice silently, never asks an Automatic user
/// (they are dressed and undressed without a word), and asks again only when a
/// *different* season starts. "Don't ask again" silences it for good.
/// Mounted at the top of Home; draws nothing itself.
class SeasonalPromptHost extends ConsumerStatefulWidget {
  const SeasonalPromptHost({super.key});

  @override
  ConsumerState<SeasonalPromptHost> createState() => _SeasonalPromptHostState();
}

class _SeasonalPromptHostState extends ConsumerState<SeasonalPromptHost> {
  bool _showing = false;
  Timer? _delay;

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  void _maybeAsk() {
    final settings = ref.read(seasonalSettingsProvider);
    final calendar = ref.read(seasonalCalendarProvider);
    if (_showing || !SeasonalSettingsStore.promptDue(settings, calendar)) {
      return;
    }
    _delay?.cancel();
    // Let the opening play out and the page settle before interrupting.
    _delay = Timer(const Duration(milliseconds: 1800), () async {
      if (!mounted || _showing) {
        return;
      }
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) {
        return;
      }
      _showing = true;
      final never = ValueNotifier<bool>(false);
      final name = context.tr(SeasonalTheme.nameKey(calendar.event));
      final guest = await AppDialog.show<bool>(
        context: context,
        barrierDismissible: false,
        title: context
            .tr('seasonal_prompt_title')
            .replaceAll('{name}', name),
        message: context.tr('seasonal_prompt_body').replaceAll('{name}', name),
        content: _NeverAskBox(never),
        actions: [
          AppDialogAction<bool>(
            label: context.tr('seasonal_prompt_no'),
            value: false,
          ),
          AppDialogAction<bool>(
            label: context.tr('seasonal_prompt_yes'),
            value: true,
            isPrimary: true,
          ),
        ],
      );
      _showing = false;
      if (!mounted) {
        never.dispose();
        return;
      }
      await ref
          .read(seasonalSettingsProvider.notifier)
          .answerPrompt(
            calendar: calendar,
            guest: guest ?? false,
            neverAsk: never.value,
          );
      never.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(seasonalCalendarProvider, (_, _) => _maybeAsk());
    ref.listen(seasonalSettingsProvider, (_, _) => _maybeAsk());
    // The first frame too: the season may already be under way.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _maybeAsk();
      }
    });
    return const SizedBox.shrink();
  }
}

class _NeverAskBox extends StatelessWidget {
  const _NeverAskBox(this.value);

  final ValueNotifier<bool> value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ValueListenableBuilder<bool>(
      valueListenable: value,
      builder:
          (context, checked, _) => Row(
            children: [
              AppSwitch(
                value: checked,
                semanticLabel: context.tr('seasonal_prompt_never'),
                onChanged: (v) => value.value = v,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  context.tr('seasonal_prompt_never'),
                  style: AppTextStyles.caption(context, color: tokens.ink),
                ),
              ),
            ],
          ),
    );
  }
}
