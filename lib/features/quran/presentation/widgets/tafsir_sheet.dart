import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../data/services/mushaf_reader.dart';
import '../../data/services/quran_local_service.dart';
import '../../data/services/tafsir_service.dart';
import '../providers/reader_settings_provider.dart';
import '../../domain/entities/riwaya.dart';
import '../../domain/word_meaning.dart';
import '../providers/tafsir_library_provider.dart';
import '../providers/tafsir_provider.dart';
import '../providers/word_meanings_provider.dart';
import 'tafsir_library_sheet.dart';
import 'word_marks.dart';
import 'word_meanings_sheet.dart';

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
          '${localizeDigits(context, MushafReader.numberLabelOf(verse.surahNumber, verse.hafsVerseNumber))}',
      // None at the sides: the row of editions runs edge to edge, and the
      // rest keeps the page padding itself.
      padding: EdgeInsets.zero,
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
    final edition = TafsirService.editionById(editionId);
    // Placed in the Hafs text, so they are only claimed of it.
    final meanings =
        settings.edition == MushafEdition.hafs
            ? (ref.watch(wordMeaningsProvider).value ?? WordMeanings.empty).of(
              verse.surahNumber,
              verse.hafsVerseNumber,
            )
            : const <WordMeaning>[];
    final library = ref.watch(tafsirLibraryProvider);
    final verseStyle = TextStyle(
      fontFamily: settings.font.family,
      fontSize: settings.fontSize * 0.8,
      height: 2.1,
      color: tokens.ink,
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        _inset(
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text.rich(
              TextSpan(
                children: WordMarks.apply(
                  spans: [TextSpan(text: verse.text, style: verseStyle)],
                  verseText: verse.text,
                  meanings: meanings,
                  gold: tokens.gold,
                ),
              ),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
            ),
          ),
        ),
        if (meanings.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.page + AppSpacing.xs,
            ),
            child: Text(
              context.tr('word_meanings'),
              style: AppTextStyles.display(
                context,
                fontSize: 16,
                color: tokens.goldInk,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _inset(WordMeaningsCard(meanings: meanings)),
          const SizedBox(height: AppSpacing.xs),
        ],
        const SizedBox(height: AppSpacing.xs),
        AppChipRow(
          selectedIndex: TafsirService.editions.indexWhere(
            (edition) => edition.id == editionId,
          ),
          children: [
            for (final edition in TafsirService.editions)
              AppChip(
                selected: edition.id == editionId,
                onChanged:
                    (_) => ref
                        .read(tafsirEditionProvider.notifier)
                        .select(edition.id),
                icon:
                    library[edition.work?.key]?.isInstalled ?? false
                        ? Icons.download_done_rounded
                        : null,
                label: context.isAppRtl ? edition.nameAr : edition.nameEn,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _inset(
          tafsir.when(
            loading:
                () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Center(child: AppProgress.circular(size: 28)),
                ),
            error: (_, _) => _unavailable(context, ref, edition, library),
            data: (found) {
              if (found == null || found.text.isEmpty) {
                return _unavailable(context, ref, edition, library);
              }
              return _commentary(context, edition, found);
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _inset(
          AppCard(
            padding: EdgeInsets.zero,
            child: AppListTile(
              icon: Icons.download_for_offline_outlined,
              title: context.tr('tafsir_library'),
              chevron: true,
              onTap: () => TafsirLibrarySheet.show(context),
            ),
          ),
        ),
      ],
    );
  }

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
    child: child,
  );

  Widget _commentary(
    BuildContext context,
    TafsirEdition edition,
    TafsirText found,
  ) {
    final tokens = context.tokens;
    final style = AppTextStyles.body(
      context,
      fontSize: 16,
      height: 1.9,
      color: tokens.ink,
    );
    return Directionality(
      textDirection:
          edition.isTranslation ? TextDirection.ltr : TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Text(
              found.text,
              textAlign:
                  edition.isTranslation ? TextAlign.start : TextAlign.justify,
              style: style,
            ),
          ),
          if (found.footnotes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Text(
                found.footnotes,
                style: style.copyWith(fontSize: 14, height: 1.7),
              ),
            ),
          ],
          if (found.version != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xs,
                AppSpacing.sm,
                AppSpacing.xs,
                0,
              ),
              // The publisher asks for the source and the version beside
              // the text.
              child: Text(
                '${context.isAppRtl ? edition.work!.publisherAr : edition.work!.publisherEn}'
                ' · ${context.tr('tafsir_version')} ${localizeDigits(context, found.version!)}'
                ' · ${context.tr('tafsir_source')}: QuranEnc.com',
                textDirection: context.appTextDirection,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12,
                  color: tokens.inkFaint,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Neither on the phone nor reachable: say so, and where the text can be
  /// kept, offer to.
  Widget _unavailable(
    BuildContext context,
    WidgetRef ref,
    TafsirEdition edition,
    Map<String, LibraryEntry> library,
  ) {
    final work = edition.work;
    if (work == null) {
      return _message(context, 'tafsir_unavailable');
    }
    final downloading = library[work.key]?.isDownloading ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _message(context, 'tafsir_download_offer'),
        AppGlassButton(
          style: AppButtonStyle.primary,
          icon: Icons.download_rounded,
          loading: downloading,
          label: context.tr('tafsir_library_download'),
          onPressed:
              () => ref.read(tafsirLibraryProvider.notifier).download(work.key),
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
