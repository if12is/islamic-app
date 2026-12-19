import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/share/share_shell.dart';
import '../../../../core/share/share_style.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../data/services/quran_local_service.dart';

/// A verse (or a few) as a picture, on whichever background the user chose.
///
/// The Quran text is the app's own bundled text in the reading the user has
/// open; nothing here retypes it. What the card looks like — background,
/// layout, shape, type — is the [ShareStyle]; this widget only decides what
/// goes on it.
class AyahShareCard extends StatelessWidget {
  const AyahShareCard({
    super.key,
    required this.verses,
    required this.style,
    this.translation,
    this.layer = ShareLayer.all,
  });

  final List<QuranVerse> verses;
  final ShareStyle style;

  /// English under the Arabic, when the user asked for it and it is loaded.
  final String? translation;
  final ShareLayer layer;

  String get _surah => verses.isEmpty ? '' : verses.first.surahNameAr;

  /// `٥` or `٥–٦`.
  String get rangeLabel {
    if (verses.isEmpty) {
      return '';
    }
    final first = toArabicDigits('${verses.first.numberInSurah}');
    if (verses.length == 1) {
      return first;
    }
    return '$first–${toArabicDigits('${verses.last.numberInSurah}')}';
  }

  /// Type size from the amount of text and the shape of the card, so a short
  /// verse is large and a long one still sits on one card.
  static double autoSize(
    int length,
    ShareRatio ratio, {
    bool translated = false,
  }) {
    final shape = switch (ratio) {
      ShareRatio.wide => 0.8,
      ShareRatio.square => 0.86,
      ShareRatio.post => 0.94,
      ShareRatio.story => 1.0,
    };
    final base = switch (length) {
      <= 40 => 104.0,
      <= 90 => 86.0,
      <= 160 => 70.0,
      <= 280 => 58.0,
      <= 450 => 48.0,
      _ => 40.0,
    };
    return (base * shape).roundToDouble() * (translated ? 0.88 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = style.layout == ShareLayout.bottom;
    final minimal = style.layout == ShareLayout.minimal;
    final header =
        minimal
            ? null
            : Builder(
              builder:
                  (_) => ShareChip(
                    'سورة $_surah',
                    sub:
                        bottom && style.showSource
                            ? (verses.length > 1
                                ? 'الآيات $rangeLabel'
                                : 'الآية $rangeLabel')
                            : null,
                  ),
            );

    return ShareCard.composed(
      style: style,
      layer: layer,
      header: header,
      body: Builder(builder: _body),
    );
  }

  Widget _body(BuildContext context) {
    final t = ShareCardScope.of(context);
    final ink = t.ink;
    final length = verses.map((v) => v.text).join(' ').length;
    final size =
        style.fontSize ??
        autoSize(length, style.ratio, translated: translation != null);

    final spans = <InlineSpan>[
      for (var i = 0; i < verses.length; i++) ...[
        TextSpan(text: '${verses[i].text} '),
        TextSpan(
          text:
              '﴿${toArabicDigits('${verses[i].numberInSurah}')}﴾${i == verses.length - 1 ? '' : ' '}',
          style: TextStyle(
            fontFamily: 'AmiriQuran',
            fontSize: size * 0.66,
            color: ink.accent,
          ),
        ),
      ],
    ];

    final bottom = style.layout == ShareLayout.bottom;
    final minimal = style.layout == ShareLayout.minimal;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(children: spans),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: style.font.family,
            fontSize: size,
            height: 2.0,
            color: ink.text,
          ),
        ),
        if (translation != null && translation!.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: size * 0.4 * 0.65),
            child: FractionallySizedBox(
              widthFactor: 0.86,
              child: Text(
                translation!,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: size * 0.4,
                  height: 1.55,
                  fontWeight: FontWeight.w400,
                  color: ink.muted,
                ),
              ),
            ),
          ),
        if (style.showOrnament && !minimal)
          Padding(
            padding: EdgeInsets.only(top: size * 0.55 * 0.5),
            child: const ShareOrnament(width: 300),
          ),
        if (style.showSource && !bottom)
          Padding(
            padding: EdgeInsets.only(top: size * 0.4 * 0.5),
            child: ShareSourceLine(
              'سورة $_surah · $rangeLabel',
              size: (size * 0.4).clamp(27.0, 60.0),
            ),
          ),
      ],
    );
  }
}

/// Sharing a verse as plain text.
class AyahSharing {
  AyahSharing._();

  static Future<void> shareText(QuranVerse verse) async {
    final text =
        '${verse.text}\n\n﴿ سورة ${verse.surahNameAr} — الآية '
        '${verse.numberInSurah} ﴾';
    await SharePlus.instance.share(ShareParams(text: text));
  }
}
