import 'package:flutter/material.dart';

import '../../../../core/share/share_shell.dart';
import '../../../../core/share/share_style.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../domain/azkar_share_set.dart';

/// A dhikr, a du'a, or a list of them, as a picture.
///
/// One item reads large with its count and source; several read as a numbered
/// list. The background, layout, shape and type are the [ShareStyle]'s; this
/// widget only decides what goes on the card. The picture is always Arabic and
/// right to left, whatever language the rest of the app is in.
class AzkarShareCard extends StatelessWidget {
  const AzkarShareCard({
    super.key,
    required this.set,
    required this.style,
    this.layer = ShareLayer.all,
  });

  final AzkarShareSet set;
  final ShareStyle style;
  final ShareLayer layer;

  bool get _single => set.items.length == 1;

  @override
  Widget build(BuildContext context) {
    final minimal = style.layout == ShareLayout.minimal;
    return ShareCard.composed(
      style: style,
      layer: layer,
      header: minimal ? null : ShareChip(set.title),
      body: Builder(builder: _single ? _singleBody : _listBody),
      footerSub: minimal || set.period == null ? null : 'حصن المسلم',
    );
  }

  /// Arabic counts: 3-10 take the plural, 11 and over the singular.
  static String countUnit(int count) => count >= 11 ? 'مرة' : 'مرات';

  static double singleSize(int length, ShareRatio ratio) {
    final shape = switch (ratio) {
      ShareRatio.wide => 0.8,
      ShareRatio.square => 0.88,
      ShareRatio.post => 0.94,
      ShareRatio.story => 1.0,
    };
    final base = switch (length) {
      <= 60 => 76.0,
      <= 130 => 62.0,
      <= 260 => 50.0,
      _ => 42.0,
    };
    return (base * shape).roundToDouble();
  }

  static double listSize(ShareRatio ratio) => switch (ratio) {
    ShareRatio.story => 56,
    ShareRatio.post => 46,
    _ => 40,
  };

  Widget _singleBody(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    final item = set.items.first;
    final size = style.fontSize ?? singleSize(item.text.length, style.ratio);
    final minimal = style.layout == ShareLayout.minimal;
    final reference = item.reference;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: style.font.family,
            fontSize: size,
            height: 1.85,
            color: ink.text,
          ),
        ),
        if (item.count > 1 && style.showCount)
          Padding(
            padding: EdgeInsets.only(top: size * 0.4),
            child: ShareCountBadge(
              number: toArabicDigits('${item.count}'),
              unit: countUnit(item.count),
              size: (size * 0.46).clamp(30.0, 56.0),
            ),
          ),
        if (style.showOrnament && !minimal)
          Padding(
            padding: EdgeInsets.only(top: size * 0.3),
            child: const ShareOrnament(width: 260),
          ),
        if (style.showSource && reference != null && reference.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: size * 0.25),
            child: ShareSourceLine(
              reference,
              size: (size * 0.4).clamp(27.0, 56.0),
            ),
          ),
      ],
    );
  }

  Widget _listBody(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    final size = style.fontSize ?? listSize(style.ratio);
    final items = set.items;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++)
          Container(
            padding: EdgeInsets.symmetric(vertical: size * 0.62),
            decoration: BoxDecoration(
              border:
                  i == items.length - 1
                      ? null
                      : Border(bottom: BorderSide(color: ink.line, width: 1.5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: size * 2.4,
                  child: Column(
                    children: [
                      Text(
                        toArabicDigits('${i + 1}'),
                        style: TextStyle(
                          fontFamily: 'ReemKufi',
                          fontSize: size * 1.25,
                          height: 1.3,
                          color: ink.accent,
                        ),
                      ),
                      if (items[i].count > 1 && style.showCount)
                        Text(
                          '${toArabicDigits('${items[i].count}')} ${countUnit(items[i].count)}',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: size * 0.5,
                            color: ink.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: size * 0.5),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].text,
                        style: TextStyle(
                          fontFamily: style.font.family,
                          fontSize: size,
                          height: 1.8,
                          color: ink.text,
                        ),
                      ),
                      if (style.showSource &&
                          (items[i].reference ?? '').isNotEmpty)
                        Text(
                          items[i].reference!,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: size * 0.46,
                            color: ink.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
