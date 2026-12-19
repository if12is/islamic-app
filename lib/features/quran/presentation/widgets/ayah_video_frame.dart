import 'package:flutter/material.dart';

import '../../../../core/share/share_shell.dart';
import '../../../../core/share/share_style.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../data/services/quran_local_service.dart';
import '../../domain/ayah_video_spec.dart';

/// Where the video is, for the bar under the verse.
class VideoPlayhead {
  const VideoPlayhead({required this.elapsed, required this.total});

  final Duration elapsed;
  final Duration total;

  double get fraction =>
      total.inMilliseconds <= 0
          ? 0
          : (elapsed.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);

  /// `٠:٠٧`, or `0:07` when the user asked for Western digits.
  static String clock(Duration value, {required bool western}) {
    final seconds = value.inSeconds;
    final text =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return western ? text : toArabicDigits(text);
  }
}

/// One frame of a verse video — and, on its own, the shareable still image.
///
/// It is laid out at the export resolution rather than at screen size, so what
/// the studio previews and what lands in the gallery are the same composition
/// scaled, not two designs that drift apart.
///
/// The whole passage is on screen at once with the verse being recited lit and
/// the rest dimmed — per verse, the way a page of the Mushaf reads: you see
/// where you are inside the passage, not one line floating alone.
///
/// A video draws the [ShareLayer.background] once, lets FFmpeg move it slowly,
/// and lays [ShareLayer.content] frames over it; everything else draws [all].
class AyahVideoFrame extends StatelessWidget {
  const AyahVideoFrame({
    super.key,
    required this.spec,
    required this.verses,
    this.activeVerse,
    this.playhead,
    this.layer = ShareLayer.all,
  });

  final AyahVideoSpec spec;

  /// The passage, in order.
  final List<QuranVerse> verses;

  /// Which verse is being recited right now. Null lights all of them, which is
  /// what a still image wants.
  final int? activeVerse;

  /// Where the video is. Null (a still) draws no bar.
  final VideoPlayhead? playhead;
  final ShareLayer layer;

  String get _surah => verses.isEmpty ? '' : verses.first.surahNameAr;

  String _range() {
    if (verses.isEmpty) {
      return '';
    }
    final first = toArabicDigits('${verses.first.numberInSurah}');
    if (verses.length == 1) {
      return 'الآية $first';
    }
    return 'الآيات $first–${toArabicDigits('${verses.last.numberInSurah}')}';
  }

  @override
  Widget build(BuildContext context) {
    final style = spec.style.copyWith(ratio: spec.aspect.shareRatio);
    final minimal = style.layout == ShareLayout.minimal;
    final showChip = spec.showSurahName && !minimal;
    final showReciter = spec.showReciter && !minimal;

    Widget? header;
    if (showChip || showReciter) {
      header = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showChip) ShareChip('سورة $_surah', sub: _range()),
          if (showChip && showReciter) const SizedBox(height: 16),
          if (showReciter) _ReciterLine(name: spec.reciterName),
        ],
      );
    }

    final bar = playhead != null && spec.showProgress && !minimal;
    Widget? footer;
    if (bar || style.showMark) {
      footer = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (bar)
            Padding(
              padding: const EdgeInsets.only(bottom: 26),
              child: _ProgressBar(
                playhead: playhead!,
                western: style.westernDigits,
              ),
            ),
          if (style.showMark) const ShareFooter(),
        ],
      );
    }

    return ShareCard.composed(
      style: style,
      size: style.ratio.size,
      layer: layer,
      header: header,
      footer: footer ?? const SizedBox.shrink(),
      body: Builder(builder: _body),
    );
  }

  Widget _body(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    final size = spec.fontSize;
    final spans = <InlineSpan>[];
    for (final verse in verses) {
      // Dim the verses that are not being recited so the eye lands on the one
      // that is. With no active verse — a still image — nothing is dimmed.
      final lit = activeVerse == null || verse.numberInSurah == activeVerse;
      spans
        ..add(
          TextSpan(
            text: '${verse.text} ',
            style: TextStyle(color: ink.text.withValues(alpha: lit ? 1 : 0.46)),
          ),
        )
        ..add(
          TextSpan(
            text: '﴿${toArabicDigits('${verse.numberInSurah}')}﴾ ',
            style: TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: size * 0.66,
              color: ink.accent.withValues(alpha: lit ? 1 : 0.4),
            ),
          ),
        );
    }
    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: spec.fontFamily,
        fontSize: size,
        height: 2.05,
        color: ink.text,
      ),
    );
  }
}

class _ReciterLine extends StatelessWidget {
  const _ReciterLine({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final h in const [10.0, 20.0, 28.0, 16.0, 24.0, 12.0, 18.0])
          Container(
            width: 5,
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: ink.accent,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 14),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'القارئ: ', style: TextStyle(color: ink.muted)),
                TextSpan(
                  text: name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: ink.text,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 30),
          ),
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.playhead, required this.western});

  final VideoPlayhead playhead;
  final bool western;

  @override
  Widget build(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    Widget time(Duration value) => SizedBox(
      width: 96,
      child: Text(
        VideoPlayhead.clock(value, western: western),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        style: TextStyle(fontFamily: 'Cairo', fontSize: 34, color: ink.muted),
      ),
    );

    return Row(
      children: [
        time(playhead.elapsed),
        Expanded(
          child: SizedBox(
            height: 28,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final fill = constraints.maxWidth * playhead.fraction;
                return Stack(
                  alignment: AlignmentDirectional.centerStart,
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: ink.line,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    PositionedDirectional(
                      start: 0,
                      width: fill,
                      height: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ink.accent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: fill - 12,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: ink.accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: ink.accent.withValues(alpha: 0.3),
                              spreadRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        time(playhead.total),
      ],
    );
  }
}
