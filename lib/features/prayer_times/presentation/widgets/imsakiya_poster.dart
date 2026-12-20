import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/services/hijri_service.dart';
import '../../../../core/share/share_background.dart';
import '../../../../core/share/share_painters.dart';
import '../../../../core/share/share_palette.dart';
import '../../../../core/share/share_shell.dart';
import '../../../../core/share/share_style.dart';
import '../../../../core/utils/arabic_numerals.dart';

/// One row of the timetable.
class ImsakiyaEntry {
  const ImsakiyaEntry({
    required this.hijriDay,
    required this.gregorian,
    required this.weekday,
    required this.imsak,
    required this.fajr,
    required this.maghrib,
  });

  final int hijriDay;
  final DateTime gregorian;
  final String weekday;
  final String imsak;
  final String fajr;
  final String maghrib;
}

/// Text the posters need, resolved by the caller.
class ImsakiyaPosterLabels {
  const ImsakiyaPosterLabels({
    required this.title,
    required this.dayNumber,
    required this.date,
    required this.weekday,
    required this.imsak,
    required this.fajr,
    required this.iftar,
    required this.footer,
    required this.appName,
    this.today = 'إمساكية اليوم',
    this.oddNights = 'ليالي الوتر',
    this.dua =
        'ذَهَبَ الظَّمَأُ، وَابْتَلَّتِ الْعُرُوقُ، وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ',
  });

  final String title;
  final String dayNumber;
  final String date;
  final String weekday;
  final String imsak;
  final String fajr;
  final String iftar;
  final String footer;
  final String appName;
  final String today;
  final String oddNights;
  final String dua;
}

/// How the timetable itself is drawn.
enum ImsakiyaTableStyle {
  /// Frosted, like the rest of the app.
  glass,

  /// Cream paper with a brown head: reads best printed.
  paper,

  /// No box, just rows and hairlines, straight on the background.
  flat;

  String get labelKey => 'imsakiya_table_$name';
}

/// Ramadan's odd nights of the last ten, where Laylat al-Qadr is sought.
bool isOddNight(int hijriMonth, int hijriDay) =>
    HijriService.isOddNightOfLastTen(hijriMonth, hijriDay);

const List<String> _gregorianMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// `٨ فبراير – ٩ مارس ٢٠٢٧`.
String gregorianSpan(DateTime from, DateTime to) {
  String day(DateTime d, {bool year = false}) =>
      '${toArabicDigits('${d.day}')} ${_gregorianMonths[d.month - 1]}'
      '${year ? ' ${toArabicDigits('${d.year}')}' : ''}';
  return '${day(from, year: from.year != to.year)} – ${day(to, year: true)}';
}

/// Arabic-Indic digits to the Latin ones (and nothing else).
String westernDigitsOf(String input) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final out = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    final i = arabic.indexOf(ch);
    out.write(i < 0 ? ch : '$i');
  }
  return out.toString();
}

/// The shared look of a timetable: three table styles over any background.
class _TableLook {
  _TableLook(ShareStyle style)
    : style = ImsakiyaTableStyle.values.firstWhere(
        (s) => s.name == style.extra('table', 'paper'),
        orElse: () => ImsakiyaTableStyle.paper,
      ),
      ink = style.colours,
      odd = style.extra('odd', 'on') == 'on',
      western = style.westernDigits {
    final paper = this.style == ImsakiyaTableStyle.paper;
    text = paper ? ShareInkColors.paperText : ink.text;
    muted = paper ? ShareInkColors.paperMuted : ink.muted;
    accent = paper ? ShareInkColors.paperAccent : ink.accent;
    line = paper ? ShareInkColors.paperLine : ink.line;
  }

  final ImsakiyaTableStyle style;
  final ShareInkColors ink;
  final bool odd;
  final bool western;
  late final Color text;
  late final Color muted;
  late final Color accent;
  late final Color line;

  bool get paper => style == ImsakiyaTableStyle.paper;

  String time(String value) => western ? westernDigitsOf(value) : value;
}

const List<int> _columnFlex = [11, 15, 17, 15, 15, 15];

/// The table: a head row and one row per entry.
class _TimetableTable extends StatelessWidget {
  const _TimetableTable({
    required this.entries,
    required this.labels,
    required this.look,
    required this.hijriMonth,
    required this.rowHeight,
    required this.fontSize,
  });

  final List<ImsakiyaEntry> entries;
  final ImsakiyaPosterLabels labels;
  final _TableLook look;
  final int hijriMonth;
  final double rowHeight;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final heads = [
      labels.dayNumber,
      labels.date,
      labels.weekday,
      labels.imsak,
      labels.fajr,
      labels.iftar,
    ];

    Widget row({
      required List<Widget> cells,
      required double height,
      Color? fill,
      bool last = false,
    }) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: fill,
          border:
              last
                  ? null
                  : Border(bottom: BorderSide(color: look.line, width: 1)),
        ),
        child: Row(
          children: [
            for (var i = 0; i < cells.length; i++)
              Expanded(
                flex: _columnFlex[i],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Center(child: cells[i]),
                ),
              ),
          ],
        ),
      );
    }

    // A cell that cannot fit its column at this size shrinks instead of being
    // clipped ("رمضان" on a narrow card used to lose its last letter).
    Widget cell(
      String text, {
      Color? color,
      FontWeight weight = FontWeight.w500,
      double? size,
      bool ltr = false,
    }) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          textDirection: ltr ? TextDirection.ltr : null,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: size ?? fontSize,
            fontWeight: weight,
            color: color ?? look.text,
          ),
        ),
      );
    }

    final headFill =
        look.paper
            ? ShareInkColors.paperHead
            : look.accent.withValues(alpha: 0.26);
    final headColor = look.paper ? ShareInkColors.paperHeadText : look.text;

    final children = <Widget>[
      row(
        height: rowHeight + 6,
        fill: headFill,
        cells: [
          for (final h in heads)
            cell(
              h,
              color: headColor,
              weight: FontWeight.w700,
              size: fontSize - 2,
            ),
        ],
      ),
      for (var i = 0; i < entries.length; i++)
        () {
          final e = entries[i];
          final odd = look.odd && isOddNight(hijriMonth, e.hijriDay);
          final hi = HijriService.isLastTenOfRamadan(hijriMonth, e.hijriDay);
          final alt = e.hijriDay.isEven && !odd;
          return row(
            height: rowHeight,
            last: i == entries.length - 1,
            fill:
                odd
                    ? look.accent.withValues(alpha: 0.14)
                    : (alt ? look.text.withValues(alpha: 0.05) : null),
            cells: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    cell(
                      toArabicDigits('${e.hijriDay}'),
                      color: look.accent,
                      weight: FontWeight.w700,
                    ),
                    if (odd) ...[
                      SizedBox(width: fontSize * 0.3),
                      CustomPaint(
                        size: Size.square(fontSize * 0.62),
                        painter: _OddStar(look.accent),
                      ),
                    ],
                  ],
                ),
              ),
              cell(
                '${toArabicDigits('${e.gregorian.day}')}/${toArabicDigits('${e.gregorian.month}')}',
              ),
              cell(e.weekday),
              cell(look.time(e.imsak), ltr: look.western),
              cell(look.time(e.fajr), ltr: look.western),
              cell(
                look.time(e.maghrib),
                ltr: look.western,
                weight: hi ? FontWeight.w800 : FontWeight.w600,
              ),
            ],
          );
        }(),
    ];

    final inner = Column(mainAxisSize: MainAxisSize.min, children: children);
    return _tableBox(look, inner);
  }
}

Widget _tableBox(_TableLook look, Widget inner) {
  switch (look.style) {
    case ImsakiyaTableStyle.glass:
      return ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: look.ink.glass,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: look.ink.edge, width: 1.5),
            ),
            child: inner,
          ),
        ),
      );
    case ImsakiyaTableStyle.paper:
      return DecoratedBox(
        decoration: BoxDecoration(
          color: ShareInkColors.paperFill,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: ShareInkColors.paperEdge, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: ShareInkColors.paperText.withValues(alpha: 0.14),
              blurRadius: 50,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(28), child: inner),
      );
    case ImsakiyaTableStyle.flat:
      return DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: look.line, width: 1.5)),
        ),
        child: inner,
      );
  }
}

class _OddStar extends CustomPainter {
  const _OddStar(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      eightPointStar(size.center(Offset.zero), size.width * 0.43),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_OddStar old) => old.colour != colour;
}

/// The head of a timetable: bismillah, title, the year, the city.
class _Head extends StatelessWidget {
  const _Head({
    required this.title,
    required this.sub,
    required this.city,
    required this.compact,
    this.titleSize,
  });

  final String title;
  final String sub;
  final String city;
  final bool compact;
  final double? titleSize;

  @override
  Widget build(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact)
          Text(
            'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
            style: TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: 40,
              color: ink.text,
            ),
          ),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'ReemKufi',
            fontSize: titleSize ?? (compact ? 66 : 84),
            height: 1.25,
            color: ink.text,
          ),
        ),
        SizedBox(height: compact ? 10 : 4),
        Text(
          sub,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'ReemKufi',
            fontSize: compact ? 34 : 42,
            height: 1.3,
            color: ink.accent,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 26 : 30,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: ink.chip,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ink.accent, width: 2),
          ),
          child: Text(
            city,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: compact ? 26 : 28,
              fontWeight: FontWeight.w600,
              color: ink.text,
            ),
          ),
        ),
      ],
    );
  }
}

/// The whole month on one tall poster, 1080 wide.
class ImsakiyaPoster extends StatelessWidget {
  const ImsakiyaPoster({
    super.key,
    required this.entries,
    required this.hijriYear,
    required this.hijriMonth,
    required this.locationLabel,
    required this.labels,
    required this.style,
    this.layer = ShareLayer.all,
  });

  final List<ImsakiyaEntry> entries;
  final int hijriYear;
  final int hijriMonth;
  final String locationLabel;
  final ImsakiyaPosterLabels labels;
  final ShareStyle style;
  final ShareLayer layer;

  static const double width = 1080;

  @override
  Widget build(BuildContext context) {
    final look = _TableLook(style);
    final classic =
        style.background.kind == ShareBackgroundKind.pattern &&
        style.background.pattern == SharePattern.classic;
    final sub =
        entries.isEmpty
            ? ''
            : '${HijriService.monthName(hijriMonth)} ${toArabicDigits('$hijriYear')} هـ · '
                '${gregorianSpan(entries.first.gregorian, entries.last.gregorian)}';

    final Widget content = Builder(
      builder:
          (context) => Padding(
            padding:
                classic
                    ? ShareClassicPainter.contentInset
                    : const EdgeInsets.fromLTRB(70, 96, 70, 70),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Head(
                  title: labels.title,
                  sub: sub,
                  city: locationLabel,
                  compact: false,
                ),
                const SizedBox(height: 40),
                _TimetableTable(
                  entries: entries,
                  labels: labels,
                  look: look,
                  hijriMonth: hijriMonth,
                  rowHeight: 59,
                  fontSize: 29,
                ),
                const SizedBox(height: 26),
                Text(
                  labels.footer,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 22,
                    height: 1.5,
                    color: ShareCardScope.of(context).ink.muted,
                  ),
                ),
                if (style.showMark) ...[
                  const SizedBox(height: 14),
                  const ShareFooter(),
                ],
              ],
            ),
          ),
    );

    return ShareCard(
      style: style,
      size: const Size(width, 1920),
      naturalHeight: true,
      layer: layer,
      child: content,
    );
  }
}

/// Ten days of the month as one card, sized for a story or a post.
class ImsakiyaSlide extends StatelessWidget {
  const ImsakiyaSlide({
    super.key,
    required this.entries,
    required this.hijriYear,
    required this.hijriMonth,
    required this.locationLabel,
    required this.labels,
    required this.style,
    required this.subtitle,
    this.note,
    this.layer = ShareLayer.all,
  });

  /// The ten (or so) rows on this card.
  final List<ImsakiyaEntry> entries;
  final int hijriYear;
  final int hijriMonth;
  final String locationLabel;
  final ImsakiyaPosterLabels labels;
  final ShareStyle style;

  /// `الأيام ١–١٠ · العشر الأول`.
  final String subtitle;
  final String? note;
  final ShareLayer layer;

  @override
  Widget build(BuildContext context) {
    final look = _TableLook(style);
    final size = style.ratio.size;
    final story = style.ratio == ShareRatio.story;
    final top = story ? 150.0 : (style.ratio == ShareRatio.post ? 60.0 : 48.0);
    final bottom = story ? 150.0 : 56.0;
    final maxRow =
        story ? 118.0 : (style.ratio == ShareRatio.post ? 80.0 : 64.0);
    final maxFont =
        story ? 44.0 : (style.ratio == ShareRatio.post ? 38.0 : 32.0);

    return ShareCard(
      style: style,
      size: size,
      layer: layer,
      child: Padding(
        padding: EdgeInsets.fromLTRB(70, top, 70, bottom),
        child: Builder(
          builder:
              (context) => Column(
                children: [
                  _Head(
                    title: labels.title,
                    sub: subtitle,
                    city: locationLabel,
                    compact: true,
                    titleSize: story ? 66 : 52,
                  ),
                  const SizedBox(height: 32),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final rows = entries.length + 1.1;
                        // Less the table's own border, so it never outgrows its room.
                        final rh = math.min(
                          maxRow,
                          (constraints.maxHeight - 16) / rows,
                        );
                        return Align(
                          alignment: Alignment.topCenter,
                          child: _TimetableTable(
                            entries: entries,
                            labels: labels,
                            look: look,
                            hijriMonth: hijriMonth,
                            rowHeight: rh,
                            fontSize: math.min(maxFont, rh * 0.4),
                          ),
                        );
                      },
                    ),
                  ),
                  if (note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        note!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 26,
                          color: ShareCardScope.of(context).ink.muted,
                        ),
                      ),
                    ),
                  if (style.showMark) ...[
                    const SizedBox(height: 18),
                    const ShareFooter(),
                  ],
                ],
              ),
        ),
      ),
    );
  }
}

/// "Today": the three times that matter, large.
class ImsakiyaTodayCard extends StatelessWidget {
  const ImsakiyaTodayCard({
    super.key,
    required this.entry,
    required this.hijriYear,
    required this.hijriMonth,
    required this.locationLabel,
    required this.labels,
    required this.style,
    this.layer = ShareLayer.all,
  });

  final ImsakiyaEntry entry;
  final int hijriYear;
  final int hijriMonth;
  final String locationLabel;
  final ImsakiyaPosterLabels labels;
  final ShareStyle style;
  final ShareLayer layer;

  @override
  Widget build(BuildContext context) {
    final western = style.westernDigits;
    final size = style.ratio.size;
    final wide = size.width > size.height;
    final story = style.ratio == ShareRatio.story;
    final sub =
        '${toArabicDigits('${entry.hijriDay}')} ${HijriService.monthName(hijriMonth)} '
        '${toArabicDigits('$hijriYear')} هـ · ${entry.weekday} '
        '${toArabicDigits('${entry.gregorian.day}')}/${toArabicDigits('${entry.gregorian.month}')}';

    Widget box(String label, String value) {
      return Builder(
        builder: (context) {
          final ink = ShareCardScope.of(context).ink;
          final parts = value.split(' ');
          final clock = western ? westernDigitsOf(parts.first) : parts.first;
          final suffix = parts.length > 1 ? parts.last : '';
          return ClipRRect(
            borderRadius: BorderRadius.circular(36),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 30, 10, 26),
                decoration: BoxDecoration(
                  color: ink.glass,
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: ink.edge, width: 1.5),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'ReemKufi',
                        fontSize: 36,
                        color: ink.accent,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        clock,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 92,
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                          color: ink.text,
                        ),
                      ),
                    ),
                    Text(
                      suffix,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 26,
                        color: ink.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    return ShareCard(
      style: style,
      size: size,
      layer: layer,
      child: Builder(
        builder: (context) {
          final ink = ShareCardScope.of(context).ink;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              80,
              story ? 150 : (wide ? 60 : 96),
              80,
              story ? 150 : 70,
            ),
            child: Column(
              children: [
                Text(
                  'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 44,
                    color: ink.text,
                  ),
                ),
                Text(
                  labels.today,
                  style: TextStyle(
                    fontFamily: 'ReemKufi',
                    fontSize: 76,
                    height: 1.3,
                    color: ink.text,
                  ),
                ),
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'ReemKufi',
                    fontSize: 40,
                    height: 1.3,
                    color: ink.accent,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 30,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: ink.chip,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: ink.accent, width: 2),
                  ),
                  child: Text(
                    locationLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: ink.text,
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child:
                        story
                            // A story is tall: one time under another, large.
                            ? Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                box(labels.imsak, entry.imsak),
                                const SizedBox(height: 26),
                                box(labels.fajr, entry.fajr),
                                const SizedBox(height: 26),
                                box(labels.iftar, entry.maghrib),
                              ],
                            )
                            : Row(
                              children: [
                                Expanded(child: box(labels.imsak, entry.imsak)),
                                const SizedBox(width: 26),
                                Expanded(child: box(labels.fajr, entry.fajr)),
                                const SizedBox(width: 26),
                                Expanded(
                                  child: box(labels.iftar, entry.maghrib),
                                ),
                              ],
                            ),
                  ),
                ),
                Text(
                  labels.dua,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 26,
                    color: ink.muted,
                  ),
                ),
                if (style.showMark) ...[
                  const SizedBox(height: 14),
                  const ShareFooter(),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Builds the rows from calculated days.
List<ImsakiyaEntry> imsakiyaEntriesFrom({
  required int hijriYear,
  required int hijriMonth,
  required List<String> weekdayNames,
  required DateTime Function(int hijriDay) gregorianFor,
  required String Function(DateTime date) imsakFor,
  required String Function(DateTime date) fajrFor,
  required String Function(DateTime date) maghribFor,
}) {
  final days = HijriService.daysInMonth(hijriYear, hijriMonth);
  return List<ImsakiyaEntry>.generate(days, (index) {
    final hijriDay = index + 1;
    final gregorian = gregorianFor(hijriDay);
    return ImsakiyaEntry(
      hijriDay: hijriDay,
      gregorian: gregorian,
      weekday: weekdayNames[gregorian.weekday % 7],
      imsak: imsakFor(gregorian),
      fajr: fajrFor(gregorian),
      maghrib: maghribFor(gregorian),
    );
  });
}
