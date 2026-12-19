import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/share/share_background.dart';
import '../../../../core/share/share_options_sheet.dart';
import '../../../../core/share/share_studio.dart';
import '../../../../core/share/share_style.dart';
import '../../../../shared/providers/share_style_provider.dart';
import '../../domain/azkar_share_copy.dart';
import '../../domain/azkar_share_set.dart';
import '../widgets/azkar_share_card.dart';

/// Pick a background, see the card, then share or save the PNG.
///
/// What is on the card is decided elsewhere (the morning/evening set, or
/// whatever the dhikr picker built); this page only draws [set].
class AzkarSharePage extends ConsumerWidget {
  const AzkarSharePage({super.key, required this.set});

  final AzkarShareSet set;

  /// What a first-time user sees: dawn for the morning, a dusk crescent at
  /// the foot of the picture for the evening.
  static ShareStyle firstStyle(AzkarShareSet set) {
    final base = ShareSurface.azkar.defaults;
    return switch (set.period) {
      AzkarSharePeriod.evening => base.copyWith(
        background: const ShareBackground.photo('P05'),
        layout: ShareLayout.bottom,
      ),
      _ => base,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = shareStyleProvider(ShareSurface.azkar);
    final notifier = ref.read(provider.notifier);
    final stored = ref.watch(provider);
    final style = notifier.hasSaved ? stored : firstStyle(set);

    final stem = set.period?.name ?? 'dua';

    return ShareStudio(
      titleKey: 'azkar_share_title',
      style: style,
      onStyleChanged: notifier.set,
      options: const ShareOptions(
        ratios: ShareRatio.stills,
        source: true,
        ornament: true,
        count: true,
      ),
      cards: [
        ShareStudioCard(
          fileName:
              'azkar_${stem}_${style.background.encode().replaceAll(':', '-')}.png',
          size: style.ratio.size,
          build: (context, s) => AzkarShareCard(set: set, style: s),
        ),
      ],
    );
  }
}
