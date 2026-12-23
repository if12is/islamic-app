import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/share/share_options_sheet.dart';
import '../../../../core/share/share_studio.dart';
import '../../../../core/share/share_style.dart';
import '../../../../shared/providers/share_style_provider.dart';
import '../../../azkar/domain/azkar_share_set.dart';
import '../../../azkar/presentation/widgets/azkar_share_card.dart';
import '../../domain/hadith.dart';

/// The share studio with a hadith on a dhikr card. The card is always Arabic.
///
/// Unlike the dhikr studio there is no switch for the source line: the grade,
/// the attribution and HadeethEnc.com go wherever the hadith goes.
class HadithSharePage extends ConsumerWidget {
  const HadithSharePage({super.key, required this.hadith});

  final Hadith hadith;

  static Future<void> open(BuildContext context, Hadith hadith) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HadithSharePage(hadith: hadith),
        ),
      );

  static AzkarShareSet cardSet(Hadith hadith) => AzkarShareSet(
    title: 'حديث شريف',
    items: [
      ShareableZikr(
        id: 'hadith:${hadith.summary.id}',
        text: hadith.textAr,
        reference:
            '${hadith.summary.attributionAr} · ${hadith.summary.gradeAr}\n'
            '$kHadithSource',
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = shareStyleProvider(ShareSurface.azkar);
    final style = ref.watch(provider).copyWith(showSource: true);
    final set = cardSet(hadith);

    return ShareStudio(
      titleKey: 'hadith_share_title',
      style: style,
      onStyleChanged: ref.read(provider.notifier).set,
      options: const ShareOptions(ratios: ShareRatio.stills, ornament: true),
      cards: [
        ShareStudioCard(
          fileName: 'hadith_${hadith.summary.id}.png',
          size: style.ratio.size,
          build:
              (context, s) => AzkarShareCard(
                set: set,
                style: s.copyWith(showSource: true),
              ),
        ),
      ],
    );
  }
}
