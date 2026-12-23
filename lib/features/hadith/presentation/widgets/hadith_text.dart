import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../domain/hadith.dart';

/// The hadith itself: a full-tashkeel naskh in Arabic, the body face in
/// English, each in its own direction whatever the interface's is.
class HadithText extends StatelessWidget {
  const HadithText(
    this.hadith, {
    super.key,
    required this.fontSize,
    this.color,
    this.textAlign = TextAlign.start,
  });

  final Hadith hadith;

  /// The Arabic size; English is set smaller to match it by eye.
  final double fontSize;
  final Color? color;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final english = hadith.inEnglish(lang);
    final base = AppTextStyles.body(
      context,
      fontSize: english ? fontSize * 0.72 : fontSize,
      height: english ? 1.65 : 1.9,
      color: color,
    );

    return Text(
      hadith.text(lang),
      textAlign: textAlign,
      textDirection: english ? TextDirection.ltr : TextDirection.rtl,
      // Scheherazade, not the Mushaf face: that one is kept for the Quran.
      style: english ? base : base.copyWith(fontFamily: 'ScheherazadeNew'),
    );
  }
}
