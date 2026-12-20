import 'dart:math' as math;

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

  /// The largest type of a list; long lists step down from it until they fit.
  static double listSize(ShareRatio ratio) => switch (ratio) {
    ShareRatio.story => 58,
    ShareRatio.post => 50,
    _ => 44,
  };

  /// The smallest type a list steps down to before the card shrinks whole.
  static const double minListSize = 22;

  TextStyle _singleStyle(double size, Color? color) => TextStyle(
    fontFamily: style.font.family,
    fontSize: size,
    height: 1.85,
    color: color,
  );

  TextStyle _textStyle(double size, Color? color) => TextStyle(
    fontFamily: style.font.family,
    fontSize: size,
    height: 1.8,
    color: color,
  );

  static TextStyle _noteStyle(double size, Color? color) =>
      TextStyle(fontFamily: 'Cairo', fontSize: size * 0.46, color: color);

  static TextStyle _countStyle(double size, Color? color) =>
      TextStyle(fontFamily: 'Cairo', fontSize: size * 0.5, color: color);

  static TextStyle _numberStyle(double size, Color? color) => TextStyle(
    fontFamily: 'ReemKufi',
    fontSize: size * 1.25,
    height: 1.3,
    color: color,
  );

  static double _numberWidth(double size) => size * 1.9;
  static double _gap(double size) => size * 0.45;

  static double _measure(String text, TextStyle style, double width) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: math.max(1, width));
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// The height of the list at type [size] in a body [width] wide: what the
  /// widgets below lay out, line for line.
  double _listHeight(double size, double width) {
    final textWidth = width - _numberWidth(size) - _gap(size);
    var total = 0.0;
    for (final item in set.items) {
      var column = _measure(item.text, _textStyle(size, null), textWidth);
      if (style.showSource && item.reference.isNotEmpty) {
        column += _measure(item.reference, _noteStyle(size, null), textWidth);
      }
      var number = _measure(
        toArabicDigits('0'),
        _numberStyle(size, null),
        double.infinity,
      );
      if (item.count > 1 && style.showCount) {
        number += _measure(
          toArabicDigits('0'),
          _countStyle(size, null),
          double.infinity,
        );
      }
      total += math.max(column, number) + size * 1.24 + 1.5;
    }
    return total;
  }

  Widget _singleBody(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    final item = set.items.first;
    final minimal = style.layout == ShareLayout.minimal;
    final reference = item.reference;
    final area = ShareBodyArea.maybeOf(context);
    final size =
        style.fontSize ??
        (area == null
            ? singleSize(item.text.length, style.ratio)
            : fitTypeSize(
              max: singleSize(item.text.length, style.ratio),
              min: minListSize,
              height: area.height,
              measure: (size) {
                var height = _measure(
                  item.text,
                  _singleStyle(size, null),
                  area.width,
                );
                if (item.count > 1 && style.showCount) {
                  height += size * 0.4 + (size * 0.46).clamp(30.0, 56.0) * 2;
                }
                if (style.showOrnament && !minimal) {
                  height += size * 0.3 + 40;
                }
                if (style.showSource && reference.isNotEmpty) {
                  height += size * 0.25 + (size * 0.4).clamp(27.0, 56.0) * 1.8;
                }
                return height;
              },
            ));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.text,
          textAlign: TextAlign.center,
          style: _singleStyle(size, ink.text),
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
        if (style.showSource && reference.isNotEmpty)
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
    final area = ShareBodyArea.maybeOf(context);
    final items = set.items;
    final size =
        style.fontSize ??
        (area == null
            ? listSize(style.ratio)
            : fitTypeSize(
              max: listSize(style.ratio),
              min: minListSize,
              height: area.height,
              measure: (size) => _listHeight(size, area.width),
            ));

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
                  width: _numberWidth(size),
                  child: Column(
                    children: [
                      Text(
                        toArabicDigits('${i + 1}'),
                        style: _numberStyle(size, ink.accent),
                      ),
                      if (items[i].count > 1 && style.showCount)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${toArabicDigits('${items[i].count}')} ${countUnit(items[i].count)}',
                            maxLines: 1,
                            style: _countStyle(size, ink.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: _gap(size)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].text, style: _textStyle(size, ink.text)),
                      if (style.showSource && items[i].reference.isNotEmpty)
                        Text(
                          items[i].reference,
                          style: _noteStyle(size, ink.muted),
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
