import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../domain/word_meaning.dart';

/// The small card that opens beside a tapped word.
///
/// Solid, not glass: it lies over the Mushaf, and letters showing through it
/// make both unreadable.
class WordMeaningBubble extends StatelessWidget {
  const WordMeaningBubble({
    super.key,
    required this.meaning,
    required this.surahName,
    required this.onTafsir,
  });

  final WordMeaning meaning;
  final String surahName;
  final VoidCallback onTafsir;

  static const double _arrow = 9;

  /// Opens at [anchor], the global point that was tapped; [lineHeight] is the
  /// height of a line of the page, so the word itself stays in view.
  static Future<void> show(
    BuildContext context, {
    required WordMeaning meaning,
    required String surahName,
    required Offset anchor,
    required double lineHeight,
    required VoidCallback onTafsir,
  }) {
    final still = MediaQuery.disableAnimationsOf(context);
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: still ? Duration.zero : AppMotion.fast,
      transitionBuilder:
          (_, animation, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: AppMotion.enter),
            child: child,
          ),
      pageBuilder: (dialogContext, _, _) {
        final media = MediaQuery.of(dialogContext);
        return _Placed(
          anchor: anchor,
          gap: lineHeight * 0.5,
          safe: media.padding,
          colour: dialogContext.tokens.surfaceRaised,
          edge: dialogContext.tokens.line,
          child: WordMeaningBubble(
            meaning: meaning,
            surahName: surahName,
            onTafsir: () {
              Navigator.of(dialogContext).pop();
              onTafsir();
            },
          ),
        );
      },
    );
  }

  /// The word, its meaning and where both come from, as text to send.
  static String shareText(WordMeaning meaning, String surahName) =>
      '${meaning.word}: ${meaning.meaning}\n'
      '[$surahName ${toArabicDigits('${meaning.ayah}')}]\n\n'
      '${WordMeanings.sourceAr} — QuranEnc.com';

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final source =
        context.isAppRtl ? WordMeanings.sourceAr : WordMeanings.sourceEn;
    return Directionality(
      textDirection: context.appTextDirection,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          meaning.word,
                          style: AppTextStyles.quran(
                            context,
                            fontSize: 25,
                            height: 1.9,
                            color: tokens.goldInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '$surahName ${toArabicDigits('${meaning.ayah}')}',
                        style: AppTextStyles.caption(
                          context,
                          fontSize: 12.5,
                          color: tokens.inkFaint,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    meaning.meaning,
                    style: AppTextStyles.body(
                      context,
                      fontSize: 17,
                      height: 1.7,
                      fontWeight: FontWeight.w600,
                      color: tokens.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '$source · QuranEnc.com',
              style: AppTextStyles.caption(
                context,
                fontSize: 11.5,
                color: tokens.inkFaint,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: AppGlassButton(
                    style: AppButtonStyle.primary,
                    icon: Icons.menu_book_outlined,
                    label: context.tr('word_meaning_tafsir'),
                    expand: true,
                    onPressed: onTafsir,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppIconButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: context.tr('word_meaning_share'),
                  flat: true,
                  onPressed:
                      () => SharePlus.instance.share(
                        ShareParams(text: shareText(meaning, surahName)),
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Lays the card under the word, or over it where there is no room below, with
/// its pointer on the word either way.
class _Placed extends StatelessWidget {
  const _Placed({
    required this.anchor,
    required this.gap,
    required this.safe,
    required this.colour,
    required this.edge,
    required this.child,
  });

  final Offset anchor;
  final double gap;
  final EdgeInsets safe;
  final Color colour;
  final Color edge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = (size.width - AppSpacing.page * 2).clamp(0.0, 330.0);
    final left = (anchor.dx - width / 2).clamp(
      AppSpacing.page,
      size.width - AppSpacing.page - width,
    );
    // Enough for a word, two lines of meaning and the buttons.
    final below = size.height - safe.bottom - anchor.dy - gap > 250;
    final card = Material(
      color: Colors.transparent,
      child: CustomPaint(
        painter: _BubblePainter(
          pointer: anchor.dx - left,
          up: below,
          colour: colour,
          edge: edge,
        ),
        child: Padding(
          padding: EdgeInsets.only(
            top: below ? WordMeaningBubble._arrow : 0,
            bottom: below ? 0 : WordMeaningBubble._arrow,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.height * 0.6),
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    );
    return Stack(
      children: [
        Positioned(
          left: left,
          width: width,
          top: below ? anchor.dy + gap : null,
          bottom: below ? null : size.height - anchor.dy + gap,
          child: card,
        ),
      ],
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.pointer,
    required this.up,
    required this.colour,
    required this.edge,
  });

  final double pointer;
  final bool up;
  final Color colour;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    const arrow = WordMeaningBubble._arrow;
    final body = RRect.fromLTRBR(
      0,
      up ? arrow : 0,
      size.width,
      up ? size.height : size.height - arrow,
      const Radius.circular(AppRadii.lg),
    );
    final x = pointer.clamp(
      AppRadii.lg + arrow,
      size.width - AppRadii.lg - arrow,
    );
    final base = up ? body.top : body.bottom;
    final tip = up ? 0.0 : size.height;
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      Path()
        ..moveTo(x - arrow, base)
        ..lineTo(x, tip)
        ..lineTo(x + arrow, base)
        ..close(),
    );
    canvas
      ..drawShadow(path, Colors.black.withValues(alpha: 0.5), 10, false)
      ..drawPath(path, Paint()..color = colour)
      ..drawPath(
        path,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.pointer != pointer ||
      old.up != up ||
      old.colour != colour ||
      old.edge != edge;
}
