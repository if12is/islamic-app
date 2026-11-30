import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../data/services/mushaf_reader.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/tafsir_service.dart';
import '../providers/reader_settings_provider.dart';
import '../providers/tafsir_provider.dart';

/// Tafsir for a single verse, with a switcher across editions.
///
/// The first time a surah is opened online its tafsir is cached permanently,
/// so re-reading it later works offline.
class TafsirSheet extends ConsumerWidget {
  const TafsirSheet({super.key, required this.verse});

  final QuranVerse verse;

  static Future<void> show(BuildContext context, QuranVerse verse) {
    return AppSheet.show<void>(
      context: context,
      size: AppSheetSize.expandable,
      title:
          // The reading's own number, which for a verse it splits in two is a
          // range: the commentary covers both halves.
          '${context.tr('tafsir')} · ${context.tr('surah_word')} '
          '${verse.surahNameAr} '
          '${MushafReader.numberLabelOf(verse.surahNumber, verse.hafsVerseNumber)}',
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        0,
      ),
      builder: (_) => TafsirSheet(verse: verse),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editionId = ref.watch(tafsirEditionProvider);
    final settings = ref.watch(readerSettingsProvider);
    final tafsir = ref.watch(
      tafsirTextProvider(
        TafsirRequest(
          editionId: editionId,
          surahNumber: verse.surahNumber,
          // The tafsir corpus is indexed in Hafs, like every other corpus the
          // app talks to. Asked for the number printed on a Warsh or Qalun
          // page, it returns the commentary on a neighbouring ayah — which
          // reads as a correct answer to the wrong question.
          verseNumber: verse.hafsVerseNumber,
        ),
      ),
    );

    final tokens = context.tokens;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            verse.text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: settings.font.family,
              fontSize: settings.fontSize * 0.8,
              height: 1.9,
              color: tokens.ink,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: TafsirService.editions.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final edition = TafsirService.editions[index];
              return Center(
                child: AppChip(
                  selected: edition.id == editionId,
                  onChanged:
                      (_) => ref
                          .read(tafsirEditionProvider.notifier)
                          .select(edition.id),
                  label: context.isAppRtl ? edition.nameAr : edition.nameEn,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        tafsir.when(
          loading:
              () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                child: Center(child: AppProgress.circular(size: 28)),
              ),
          error: (_, _) => _message(context, 'tafsir_unavailable'),
          data: (text) {
            if (text == null || text.isEmpty) {
              return _message(context, 'tafsir_unavailable');
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text(
                text,
                textAlign: TextAlign.justify,
                style: AppTextStyles.body(
                  context,
                  fontSize: 16,
                  height: 1.9,
                  color: tokens.ink,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _message(BuildContext context, String key) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, color: tokens.inkFaint),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              context.tr(key),
              style: AppTextStyles.body(
                context,
                fontSize: 14.5,
                color: tokens.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
