import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../domain/entities/passage_progress.dart';
import '../controllers/recitation_session.dart';

/// Where one word of the passage lies in a paragraph of the page.
@immutable
class RecitationWord {
  const RecitationWord(this.index, this.start, this.end);

  /// In [PassageProgress].
  final int index;

  /// Offsets into the paragraph's text.
  final int start;
  final int end;

  @override
  bool operator ==(Object other) =>
      other is RecitationWord &&
      other.index == index &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(index, start, end);

  static final RegExp _token = RegExp(r'\S+');
  static final RegExp _letters = RegExp(r'[ء-يٱ-ۓ]');

  /// The words of [text], which begins at [offset] in its paragraph and is
  /// numbered from [firstIndex]. A stop mark standing alone is not a word (see
  /// [PassageProgress.splitWords]); it belongs to the word before it, so it is
  /// hidden and shown with it.
  static List<RecitationWord> of(
    String text, {
    required int offset,
    required int firstIndex,
  }) {
    final words = <RecitationWord>[];
    for (final token in _token.allMatches(text)) {
      if (_letters.hasMatch(token[0]!)) {
        words.add(
          RecitationWord(
            firstIndex + words.length,
            offset + token.start,
            offset + token.end,
          ),
        );
      } else if (words.isNotEmpty) {
        final last = words.removeLast();
        words.add(RecitationWord(last.index, last.start, offset + token.end));
      }
    }
    return words;
  }
}

/// The colours a recitation is drawn in, from the page it is drawn on.
@immutable
class RecitationInk {
  const RecitationInk({
    required this.paper,
    required this.line,
    required this.heard,
    required this.unsure,
    required this.wrong,
  });

  /// What a hidden word is covered with: the page itself.
  final Color paper;

  /// The ruled line left where a word is hidden.
  final Color line;
  final Color heard;
  final Color unsure;
  final Color wrong;

  @override
  bool operator ==(Object other) =>
      other is RecitationInk &&
      other.paper == paper &&
      other.line == line &&
      other.heard == heard &&
      other.unsure == unsure &&
      other.wrong == wrong;

  @override
  int get hashCode => Object.hash(paper, line, heard, unsure, wrong);
}

/// The paragraphs of the page that are being recited, so the page can find
/// where a word is and follow the reciter to it.
class RecitationAnchors {
  final Set<RenderRecitationLayer> _layers = {};

  /// The word's place on the screen, or null when its paragraph is not laid
  /// out (another leaf of the page view).
  (Rect, BuildContext)? find(int index) {
    for (final layer in _layers) {
      final rect = layer.rectOf(index);
      if (rect != null) {
        return (rect, layer.element);
      }
    }
    return null;
  }
}

/// Draws a recitation over a paragraph of the Mushaf without touching its
/// text.
///
/// Hiding a word by changing its style would lay the whole paragraph out again
/// — a surah is one paragraph — every time a word is recited, which is several
/// times a second on the phone that is also running the model. Here the text
/// is laid out once and never changes: a word waiting to be recited is covered
/// with the colour of the page, and reciting it takes the cover off.
class RecitationLayer extends SingleChildRenderObjectWidget {
  const RecitationLayer({
    super.key,
    required this.words,
    required this.session,
    required this.concealed,
    required this.ink,
    required this.anchors,
    required RichText super.child,
  });

  final List<RecitationWord> words;
  final RecitationSession session;
  final bool concealed;
  final RecitationInk ink;
  final RecitationAnchors anchors;

  @override
  RenderRecitationLayer createRenderObject(BuildContext context) =>
      RenderRecitationLayer(
        element: context,
        words: words,
        session: session,
        concealed: concealed,
        ink: ink,
        anchors: anchors,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderRecitationLayer renderObject,
  ) {
    renderObject
      ..element = context
      ..words = words
      ..session = session
      ..concealed = concealed
      ..ink = ink;
  }
}

class RenderRecitationLayer extends RenderProxyBox {
  RenderRecitationLayer({
    required this.element,
    required List<RecitationWord> words,
    required RecitationSession session,
    required bool concealed,
    required RecitationInk ink,
    required RecitationAnchors anchors,
  }) : _words = words,
       _session = session,
       _concealed = concealed,
       _ink = ink,
       _anchors = anchors;

  /// For finding the scroll view this paragraph is in.
  BuildContext element;
  final RecitationAnchors _anchors;

  List<RecitationWord> _words;
  set words(List<RecitationWord> value) {
    if (value.length == _words.length &&
        value.indexed.every((entry) => entry.$2 == _words[entry.$1])) {
      return;
    }
    _words = value;
    _boxes.clear();
    markNeedsPaint();
  }

  RecitationSession _session;
  set session(RecitationSession value) {
    if (identical(value, _session)) {
      return;
    }
    if (attached) {
      _session.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _session = value;
    markNeedsPaint();
  }

  bool _concealed;
  set concealed(bool value) {
    if (value != _concealed) {
      _concealed = value;
      markNeedsPaint();
    }
  }

  RecitationInk _ink;
  set ink(RecitationInk value) {
    if (value != _ink) {
      _ink = value;
      markNeedsPaint();
    }
  }

  /// Boxes by text range, kept until the paragraph is laid out again. While
  /// someone recites only the run under their voice changes, so a frame asks
  /// the paragraph for one or two ranges and no more.
  final Map<(int, int), List<Rect>> _boxes = {};

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _session.addListener(markNeedsPaint);
    _anchors._layers.add(this);
  }

  @override
  void detach() {
    _anchors._layers.remove(this);
    _session.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void performLayout() {
    super.performLayout();
    _boxes.clear();
  }

  List<Rect> _rects(int start, int end) => _boxes.putIfAbsent((start, end), () {
    // Runs shrink a word at a time; without a ceiling a long surah would keep
    // every one it ever drew.
    if (_boxes.length > 600) {
      _boxes.clear();
    }
    return [
      for (final box in (child! as RenderParagraph).getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
        boxHeightStyle: ui.BoxHeightStyle.max,
      ))
        box.toRect(),
    ];
  });

  Rect? rectOf(int index) {
    if (!attached || !hasSize || _words.isEmpty) {
      return null;
    }
    final at = index - _words.first.index;
    if (at < 0 || at >= _words.length) {
      return null;
    }
    final boxes = _rects(_words[at].start, _words[at].end);
    return boxes.isEmpty
        ? null
        : MatrixUtils.transformRect(getTransformTo(null), boxes.first);
  }

  bool _isHidden(WordStatus status, int index) =>
      _concealed &&
      status == WordStatus.pending &&
      !_session.peeked.contains(index);

  @override
  void paint(PaintingContext context, Offset offset) {
    final progress = _session.progress;
    if (progress == null) {
      super.paint(context, offset);
      return;
    }
    final canvas = context.canvas;

    // Behind the text: what was heard, and what to look at again.
    for (final word in _words) {
      if (word.index >= progress.length) {
        break;
      }
      final colour = switch (progress.statusAt(word.index)) {
        WordStatus.wrong => _ink.wrong.withValues(alpha: 0.20),
        WordStatus.tentative => _ink.heard.withValues(alpha: 0.20),
        // With the words in plain sight, a wash shows how far the voice has
        // come. Hidden words need none: being visible says it.
        WordStatus.recited when !_concealed => _ink.heard.withValues(
          alpha: 0.10,
        ),
        _ => null,
      };
      if (colour == null) {
        continue;
      }
      for (final rect in _rects(word.start, word.end)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            _band(rect).shift(offset),
            const Radius.circular(AppRadii.xs),
          ),
          Paint()..color = colour,
        );
      }
    }

    super.paint(context, offset);

    // Over the text: covers, and the line under a word not heard clearly.
    final visible = _visible(progress);
    int? from;
    int? to;
    void cover() {
      if (from != null) {
        _cover(canvas, offset, from!, to!, visible);
      }
      from = null;
    }

    for (final (position, word) in _words.indexed) {
      if (word.index >= progress.length) {
        break;
      }
      final status = progress.statusAt(word.index);
      if (_isHidden(status, word.index)) {
        // Neighbours share one cover, unless a verse number stands between.
        final joined = from != null && word.start - to! <= 1;
        if (!joined) {
          cover();
          from = word.start;
        }
        to = word.end;
        if (position == _words.length - 1) {
          cover();
        }
        continue;
      }
      cover();
      if (status == WordStatus.unverified || status == WordStatus.wrong) {
        final colour = status == WordStatus.wrong ? _ink.wrong : _ink.unsure;
        for (final rect in _rects(word.start, word.end)) {
          final band = _band(rect).shift(offset);
          _dashes(canvas, band.left, band.right, band.bottom, colour);
        }
      }
    }
  }

  /// The part of a line box the letters fill, for tints and lines.
  static Rect _band(Rect line) => Rect.fromLTRB(
    line.left - 1,
    line.top + line.height * 0.14,
    line.right + 1,
    line.bottom - line.height * 0.07,
  );

  /// Where words can be read: those already heard or shown, and the text either
  /// side of the passage. A cover never spills over these.
  List<Rect> _visible(PassageProgress progress) {
    if (!_concealed || _words.isEmpty) {
      return const [];
    }
    final rects = <Rect>[];
    int? from = 0;
    var to = _words.first.start;
    for (final word in _words) {
      if (word.index >= progress.length) {
        break;
      }
      if (_isHidden(progress.statusAt(word.index), word.index)) {
        if (from != null && to > from) {
          rects.addAll(_rects(from, to));
        }
        from = null;
        // The number that ends a verse is not a word to protect.
        to = word.end;
      } else {
        from ??= word.start;
        to = word.end;
      }
    }
    if (from != null && to > from) {
      rects.addAll(_rects(from, to));
    }
    return rects;
  }

  /// The part of [strip] no readable word stands in.
  static Iterable<Rect> _clear(Rect strip, List<Rect> visible) sync* {
    var left = strip.left;
    final standing = [
      for (final rect in visible)
        if (rect.overlaps(strip)) rect,
    ]..sort((a, b) => a.left.compareTo(b.left));
    for (final rect in standing) {
      if (rect.left > left) {
        yield Rect.fromLTRB(left, strip.top, rect.left, strip.bottom);
      }
      left = math.max(left, rect.right);
    }
    if (left < strip.right) {
      yield Rect.fromLTRB(left, strip.top, strip.right, strip.bottom);
    }
  }

  void _cover(
    Canvas canvas,
    Offset offset,
    int start,
    int end,
    List<Rect> visible,
  ) {
    final paper = Paint()..color = _ink.paper;
    final rule =
        Paint()
          ..color = _ink.line
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round;
    for (final box in _rects(start, end)) {
      final rect = box.shift(offset);
      // A little past the letters on every side: marks lean out sideways, and
      // two covers meeting on a pixel boundary would leave a hairline.
      canvas.drawRect(
        Rect.fromLTRB(
          rect.left - 2,
          rect.top - 1.5,
          rect.right + 2,
          rect.bottom + 1.5,
        ),
        paper,
      );
      // A deep kasra or a high madda leaves its line altogether, and would show
      // beside the verse number above or below.
      final spill = box.height * 0.16;
      for (final strip in [
        Rect.fromLTRB(box.left, box.top - spill, box.right, box.top),
        Rect.fromLTRB(box.left, box.bottom, box.right, box.bottom + spill),
      ]) {
        for (final part in _clear(strip, visible)) {
          canvas.drawRect(part.shift(offset), paper);
        }
      }
      final y = rect.top + rect.height * 0.74;
      if (rect.width > 8) {
        canvas.drawLine(
          Offset(rect.left + 4, y),
          Offset(rect.right - 4, y),
          rule,
        );
      }
    }
  }

  static void _dashes(
    Canvas canvas,
    double left,
    double right,
    double y,
    Color colour,
  ) {
    final paint =
        Paint()
          ..color = colour
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
    for (var x = left + 2; x < right - 2; x += 8) {
      canvas.drawLine(Offset(x, y), Offset((x + 4).clamp(x, right), y), paint);
    }
  }
}
