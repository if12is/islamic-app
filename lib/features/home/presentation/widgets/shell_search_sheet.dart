import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../quran/data/services/quran_local_service.dart';
import '../../../quran/presentation/pages/recitation_page.dart';
import '../../../quran/presentation/pages/surah_reader_page.dart';

/// What the round search button in the tab bar opens.
///
/// The most useful search in the app is the Quran's: type a word from a verse
/// (matched offline, ignoring diacritics) or a surah's name or number, and tap
/// the result to land on that verse in the reader. Above the results sits the
/// other way in — "Which verse is this?", which listens to a recitation and
/// finds the verse — because it answers the question people ask when they can
/// *not* remember the words.
class ShellSearchSheet extends StatefulWidget {
  const ShellSearchSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('shell_search_title'),
      size: AppSheetSize.expandable,
      padding: EdgeInsets.zero,
      builder: (_) => const ShellSearchSheet(),
    );
  }

  @override
  State<ShellSearchSheet> createState() => _ShellSearchSheetState();
}

class _ShellSearchSheetState extends State<ShellSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  List<QuranSurahInfo> _surahs = const [];
  List<QuranVerse> _verses = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    _debounce?.cancel();
    final query = raw.trim();
    if (query.isEmpty) {
      setState(() {
        _query = '';
        _surahs = const [];
        _verses = const [];
      });
      return;
    }
    // The verse scan walks the whole Mushaf, so wait for the typing to settle.
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) {
        return;
      }
      final digits = toWesternDigits(query);
      setState(() {
        _query = query;
        _surahs = QuranLocalService.searchSurahs(digits).take(8).toList();
        _verses = QuranLocalService.search(query, limit: 40);
      });
    });
  }

  void _openSurah(int surah, [int? verse]) {
    // Close the sheet, then open the reader over the shell.
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute<void>(
        builder:
            (_) => SurahReaderPage(surahNumber: surah, initialVerse: verse),
      ),
    );
  }

  void _identify() {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const RecitationPage.identify()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final arabic = context.isAppRtl;
    final hasResults = _surahs.isNotEmpty || _verses.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: GlassSearchField(
            controller: _controller,
            hintText: context.tr('shell_search_hint'),
            onChanged: _onChanged,
            flat: true,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.xl,
            ),
            children: [
              AppCard(
                onTap: _identify,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    const AppIconTile(
                      Icons.mic_none_rounded,
                      role: AppIconRole.row,
                      tone: AppIconTone.accent,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('shell_search_identify'),
                            style: AppTextStyles.display(
                              context,
                              fontSize: 15.5,
                              color: tokens.ink,
                            ),
                          ),
                          Text(
                            context.tr('shell_search_identify_desc'),
                            style: AppTextStyles.caption(
                              context,
                              color: tokens.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_query.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    context.tr('shell_search_prompt'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 13.5,
                      color: tokens.inkFaint,
                    ),
                  ),
                )
              else if (!hasResults)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    context.tr('no_ayahs_match'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 13.5,
                      color: tokens.inkFaint,
                    ),
                  ),
                )
              else ...[
                if (_surahs.isNotEmpty) ...[
                  _GroupLabel(context.tr('shell_search_surahs')),
                  for (final surah in _surahs)
                    _SurahRow(
                      title: arabic ? surah.nameAr : surah.nameEn,
                      meta:
                          '${localizeDigits(context, '${surah.versesCount}')} '
                          '${context.tr('ayah_word')}',
                      badge: localizeDigits(context, '${surah.id}'),
                      onTap: () => _openSurah(surah.id),
                    ),
                ],
                if (_verses.isNotEmpty) ...[
                  _GroupLabel(context.tr('shell_search_verses')),
                  for (final verse in _verses)
                    _VerseRow(
                      reference:
                          '${arabic ? verse.surahNameAr : verse.surahNameEn}'
                          ' · ${localizeDigits(context, '${verse.numberInSurah}')}',
                      text: verse.text,
                      onTap:
                          () => _openSurah(
                            verse.surahNumber,
                            verse.numberInSurah,
                          ),
                    ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.sm,
        bottom: AppSpacing.sm,
        top: AppSpacing.xs,
      ),
      child: Text(
        text,
        style: AppTextStyles.caption(
          context,
          fontSize: 12.5,
          color: context.tokens.inkMuted,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({
    required this.title,
    required this.meta,
    required this.badge,
    required this.onTap,
  });

  final String title;
  final String meta;
  final String badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppListRow(
      title: title,
      meta: meta,
      badge: badge,
      onTap: onTap,
      dense: true,
    );
  }
}

class _VerseRow extends StatelessWidget {
  const _VerseRow({
    required this.reference,
    required this.text,
    required this.onTap,
  });

  final String reference;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              reference,
              style: AppTextStyles.body(
                context,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: tokens.brand,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              text,
              textDirection: TextDirection.rtl,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.quran(
                context,
                fontSize: 21,
                height: 1.8,
                color: tokens.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
