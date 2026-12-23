import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../data/services/quran_local_service.dart';
import '../../domain/word_meaning.dart';

/// A few meanings in one card: the word on the right, what it means beside it.
class WordMeaningsCard extends StatelessWidget {
  const WordMeaningsCard({super.key, required this.meanings});

  final List<WordMeaning> meanings;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      // Arabic on both sides, whatever language the app is in.
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            for (final (index, meaning) in meanings.indexed) ...[
              if (index > 0) Divider(height: 1, color: tokens.line),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        meaning.word,
                        style: AppTextStyles.quran(
                          context,
                          fontSize: 20,
                          height: 1.7,
                          color: tokens.goldInk,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 4,
                      child: Text(
                        meaning.meaning,
                        style: AppTextStyles.body(
                          context,
                          fontSize: 15.5,
                          height: 1.8,
                          color: tokens.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Every meaning of a surah, to revise or to look a word up.
class WordMeaningsSheet extends StatefulWidget {
  const WordMeaningsSheet({
    super.key,
    required this.surahNumber,
    required this.meanings,
  });

  final int surahNumber;
  final WordMeanings meanings;

  static Future<void> show(
    BuildContext context, {
    required int surahNumber,
    required WordMeanings meanings,
  }) {
    final info = QuranLocalService.surahInfo(surahNumber);
    return AppSheet.show<void>(
      context: context,
      size: AppSheetSize.expandable,
      title:
          '${context.tr('word_meanings')} · '
          '${context.isAppRtl ? info.nameAr : info.nameEn}',
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      builder:
          (_) =>
              WordMeaningsSheet(surahNumber: surahNumber, meanings: meanings),
    );
  }

  @override
  State<WordMeaningsSheet> createState() => _WordMeaningsSheetState();
}

class _WordMeaningsSheetState extends State<WordMeaningsSheet> {
  late final List<(int, List<WordMeaning>)> _all = widget.meanings.ofSurah(
    widget.surahNumber,
    QuranLocalService.surahInfo(widget.surahNumber).versesCount,
  );
  String _query = '';

  List<(int, List<WordMeaning>)> get _shown {
    final query = QuranLocalService.normalizeArabic(_query).trim();
    if (query.isEmpty) {
      return _all;
    }
    bool matches(WordMeaning m) => QuranLocalService.normalizeArabic(
      '${m.word} ${m.meaning}',
    ).contains(query);
    return [
      for (final (ayah, list) in _all)
        if (list.where(matches).toList() case final found when found.isNotEmpty)
          (ayah, found),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final shown = _shown;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      itemCount: shown.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppTextField(
              hintText: context.tr('word_meanings_search'),
              prefixIcon: Icons.search_rounded,
              onChanged: (value) => setState(() => _query = value),
            ),
          );
        }
        if (index == shown.length + 1) {
          return Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Text(
              shown.isEmpty
                  ? context.tr('word_meanings_none')
                  : '${context.isAppRtl ? WordMeanings.sourceAr : WordMeanings.sourceEn}'
                      ' · ${widget.meanings.version} · QuranEnc.com',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption(
                context,
                fontSize: 12,
                color: tokens.inkFaint,
              ),
            ),
          );
        }
        final (ayah, list) = shown[index - 1];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.md,
                bottom: AppSpacing.xs,
              ),
              child: Text(
                '﴿${toArabicDigits('$ayah')}﴾',
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: AppTextStyles.quran(
                  context,
                  fontSize: 21,
                  height: 1.5,
                  color: tokens.goldInk,
                ),
              ),
            ),
            WordMeaningsCard(meanings: list),
          ],
        );
      },
    );
  }
}
