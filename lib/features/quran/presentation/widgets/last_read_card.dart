import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../data/services/quran_local_service.dart';
import '../pages/surah_reader_page.dart';
import '../providers/bookmarks_provider.dart';
import '../providers/reading_history_provider.dart';
import 'reading_history_sheet.dart';

/// "Continue where you left off."
///
/// Reads the live position rather than a snapshot taken when the screen was
/// built, so it is right even if the reader was closed a second ago — and it
/// shows how far into the surah that position is.
///
/// It is the Quran tab's one gold surface: the same plate the other tabs open
/// with, so "carry on" is where the eye lands first.
class LastReadCard extends ConsumerWidget {
  const LastReadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastRead = ref.watch(lastReadProvider);
    final history = ref.watch(readingHistoryProvider);
    if (lastRead == null) {
      return const SizedBox.shrink();
    }
    final resume = resumeForLastRead(lastRead, history);

    final tokens = context.tokens;
    final surah = QuranLocalService.surahInfo(lastRead.surahNumber);
    final verse = lastRead.verseNumber.clamp(1, surah.versesCount);
    final progress = verse / surah.versesCount;
    final languageCode = Localizations.localeOf(context).languageCode;

    void open() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => SurahReaderPage(
              surahNumber: lastRead.surahNumber,
              initialVerse: verse,
              historyId: resume?.historyId,
            ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadii.lgAll,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: tokens.heroGradient,
        ),
        border: Border.all(
          color: tokens.surfaceRaised.withValues(alpha: 0.45),
          width: 1,
        ),
        boxShadow: AppShadows.lift(tokens.ink),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.lgAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: Stack(
            children: [
              PositionedDirectional(
                end: -14,
                top: 4,
                bottom: 4,
                width: 150,
                child: IgnorePointer(
                  child: Icon(
                    Icons.auto_stories_rounded,
                    size: 120,
                    color: tokens.onGold.withValues(alpha: 0.10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg + 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 15,
                          color: tokens.onGold.withValues(alpha: 0.78),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.tr('last_read'),
                          style: AppTextStyles.caption(
                            context,
                            fontSize: 12,
                            color: tokens.onGold.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      '${context.tr('surah_word')} ${surah.nameAr}',
                      style: AppTextStyles.display(
                        context,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: tokens.onGold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppLocalizations.translate(
                        languageCode,
                        'last_read_position',
                        replacements: {
                          'verse': localizeDigits(context, '$verse'),
                          'total': localizeDigits(
                            context,
                            '${surah.versesCount}',
                          ),
                          'page': localizeDigits(
                            context,
                            '${QuranLocalService.verse(lastRead.surahNumber, verse).page}',
                          ),
                        },
                      ),
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 12.5,
                        color: tokens.onGold.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ClipRRect(
                      borderRadius: AppRadii.pillAll,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: progress),
                        duration: AppMotion.slow,
                        curve: AppMotion.enter,
                        builder:
                            (context, value, _) => LinearProgressIndicator(
                              value: value,
                              minHeight: 6,
                              backgroundColor: tokens.onGold.withValues(
                                alpha: 0.16,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                tokens.onGold,
                              ),
                            ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _HeroPill(
                          icon: Icons.play_arrow_rounded,
                          label: context.tr('continue_reading'),
                          filled: true,
                          onTap: open,
                        ),
                        // "Last read" is only ever the last place. Everywhere
                        // before it — the khatmah left for a verse looked up in
                        // a search — is one tap further, not gone.
                        if (history.length > 1)
                          _HeroPill(
                            icon: Icons.history_rounded,
                            label: context.tr('history_open'),
                            onTap: () => ReadingHistorySheet.show(context),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A button that lives on the gold plate: deep green when it is the main
/// action, a faint wash when it is the second.
class _HeroPill extends StatelessWidget {
  const _HeroPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final foreground =
        filled
            ? (tokens.isDark ? tokens.ink : tokens.surfaceRaised)
            : tokens.onGold;

    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: Material(
          color: filled ? tokens.onGold : tokens.onGold.withValues(alpha: 0.10),
          borderRadius: AppRadii.pillAll,
          child: InkWell(
            borderRadius: AppRadii.pillAll,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 19, color: foreground),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontFamily: AppTextStyles.bodyFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
