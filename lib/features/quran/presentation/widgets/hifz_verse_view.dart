import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../data/services/quran_local_service.dart';
import '../../domain/entities/passage_progress.dart';
import 'tilawa_passage_view.dart';

/// How much of the text is hidden while practising.
enum HifzMask {
  /// Everything visible — read it through.
  none,

  /// Only the first letter of each word: the classic memorisation crutch.
  firstLetters,

  /// Nothing but placeholders; tap a word to check yourself.
  hidden,
}

/// A passage with its words progressively hidden, tap to reveal.
///
/// Hidden words are frosted pills that keep the width of the word, so the
/// lines never reflow as you reveal; tapping one brings that word into focus.
/// A stumble costs one word rather than the whole page.
class HifzVerseView extends StatefulWidget {
  const HifzVerseView({
    super.key,
    required this.verses,
    required this.mask,
    this.fontSize = 24,
  });

  final List<QuranVerse> verses;
  final HifzMask mask;
  final double fontSize;

  @override
  State<HifzVerseView> createState() => _HifzVerseViewState();
}

class _HifzVerseViewState extends State<HifzVerseView> {
  /// Words the reader has uncovered, addressed as `verseKey#wordIndex`.
  final Set<String> _revealed = {};

  @override
  void didUpdateWidget(covariant HifzVerseView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Changing the mask starts a fresh attempt.
    if (oldWidget.mask != widget.mask) {
      _revealed.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final concealed = widget.mask != HifzMask.none;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 7,
        runSpacing: 2,
        children: [
          for (final verse in widget.verses) ...[
            for (final (index, word)
                in PassageProgress.splitWords(verse.text).indexed)
              _cell(context, verse, index, word, concealed),
            _verseNumber(context, verse),
          ],
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    QuranVerse verse,
    int index,
    String word,
    bool concealed,
  ) {
    final id = '${verse.key}#$index';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap:
          concealed
              ? () {
                HapticFeedback.selectionClick();
                setState(() {
                  if (!_revealed.add(id)) {
                    _revealed.remove(id);
                  }
                });
              }
              : null,
      child: TilawaWord(
        key: ValueKey(id),
        text: word,
        // A word the reader has uncovered is "shown"; a hidden one is a pill.
        status:
            _revealed.contains(id) ? WordStatus.recited : WordStatus.pending,
        concealed: concealed,
        hint: widget.mask == HifzMask.firstLetters,
        fontSize: widget.fontSize,
        plain: true,
        hiddenLabel: context.tr('hifz_x_word_hidden'),
      ),
    );
  }

  Widget _verseNumber(BuildContext context, QuranVerse verse) {
    return ExcludeSemantics(
      child: Text(
        '﴿${toArabicDigits('${verse.numberInSurah}')}﴾',
        textDirection: TextDirection.rtl,
        style: AppTextStyles.quran(
          context,
          fontSize: widget.fontSize * 0.82,
          height: 1.75,
          color: context.tokens.goldInk,
        ),
      ),
    );
  }
}
