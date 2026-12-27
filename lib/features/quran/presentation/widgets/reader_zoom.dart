import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../providers/reader_settings_provider.dart';

/// Pinch the page to make the Mushaf bigger or smaller.
///
/// The size of the script was reachable only through a settings sheet — a
/// menu, a slider, and a trip out of the page and back to see the result. That
/// is a long way round for the one adjustment people make most, and it is the
/// adjustment they make most because eyes differ and the default cannot suit
/// everyone. Two fingers on the page is the gesture everybody already knows
/// from photographs and maps, and it shows the result while it is happening.
///
/// It scales the type, not the pixels. A [Transform] would blur the script and
/// leave the lines running off the side; changing the font size reflows the
/// page, so the text stays sharp and every line still fits.
///
/// The gesture has its own recognizer rather than `GestureDetector.onScale*`.
/// The page under it scrolls, and a scroll takes the gesture as soon as one
/// finger has moved a little; two fingers hardly ever land together, so the
/// pinch lost that race for the whole touch. Here nothing is claimed while one
/// finger is down — scrolling, page turning and taps are untouched — and the
/// moment a second lands:
///
/// * every finger's gesture arena is claimed, so no tap, double tap, long
///   press or new drag can come out of this touch;
/// * a scroll that had already won the first finger cannot be taken back from
///   the arena, so it is stopped at the scroll position, which drops the drag
///   for good: the finger left over moves nothing;
/// * both last until every finger has lifted.
class ReaderZoom extends ConsumerStatefulWidget {
  const ReaderZoom({
    super.key,
    required this.child,
    this.onChanged,
    this.onPinching,
    this.anchor,
  });

  final Widget child;

  /// Called as the size changes, so the page can show what it is now.
  final ValueChanged<double>? onChanged;

  /// True when a second finger lands, false once every finger is up.
  final ValueChanged<bool>? onPinching;

  /// Keeps the reader's place while the text reflows.
  final ZoomAnchor? anchor;

  static const double minSize = 18;
  static const double maxSize = 56;

  @override
  ConsumerState<ReaderZoom> createState() => _ReaderZoomState();
}

class _ReaderZoomState extends ConsumerState<ReaderZoom> {
  /// The size the pinch is measured from.
  double _startSize = 0;

  /// Set from the first size change until it is written to disk.
  ReaderSettingsNotifier? _unsaved;
  double _size = 0;

  void _onPinchStart() {
    widget.onPinching?.call(true);
    _holdScrolling();
  }

  /// Stop whatever is moving under the fingers. `jumpTo` ends the drag or the
  /// fling that owns a position; a page half turned settles on the nearer one.
  void _holdScrolling() {
    void visit(Element element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        final position = (element.state as ScrollableState).position;
        if (position.hasPixels && position.hasContentDimensions) {
          if (position is PageMetrics) {
            final metrics = position as PageMetrics;
            final extent = metrics.viewportDimension * metrics.viewportFraction;
            position.jumpTo(metrics.page!.roundToDouble() * extent);
          } else {
            position.jumpTo(position.pixels);
          }
        }
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
  }

  /// A new pair of fingers, or the first: measure from here, so nothing jumps.
  void _onBaseline(Offset focal) {
    _startSize = ref.read(readerSettingsProvider).fontSize;
    widget.anchor?.hold(focal);
  }

  void _onScale(double scale) {
    final size =
        (_startSize * scale)
            .clamp(ReaderZoom.minSize, ReaderZoom.maxSize)
            .toDouble();
    final current = ref.read(readerSettingsProvider).fontSize;
    // Half a point is under the threshold of noticing, and each change lays
    // the whole page out again. The ends of the range are always reached.
    if (size == current ||
        ((size - current).abs() < 0.5 &&
            size != ReaderZoom.minSize &&
            size != ReaderZoom.maxSize)) {
      return;
    }

    _unsaved = ref.read(readerSettingsProvider.notifier);
    _size = size;
    widget.anchor?.reflow();
    _unsaved!.previewFontSize(size);
    widget.onChanged?.call(size);
  }

  void _onPinchEnd() {
    _save();
    widget.onPinching?.call(false);
  }

  void _save() {
    final notifier = _unsaved;
    _unsaved = null;
    if (notifier != null) {
      unawaited(notifier.setFontSize(_size));
    }
  }

  @override
  void dispose() {
    // Left mid-pinch. After the frame: providers cannot change while the tree
    // is being torn down.
    if (_unsaved != null) {
      scheduleMicrotask(_save);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      // Opaque: margins and the space under a short surah are part of the page.
      behavior: HitTestBehavior.opaque,
      gestures: {
        _PinchRecognizer:
            GestureRecognizerFactoryWithHandlers<_PinchRecognizer>(
              () => _PinchRecognizer(debugOwner: this),
              (recognizer) {
                recognizer
                  ..onStart = _onPinchStart
                  ..onBaseline = _onBaseline
                  ..onScale = _onScale
                  ..onEnd = _onPinchEnd;
              },
            ),
      },
      child: widget.child,
    );
  }
}

/// Follows every finger on the page and takes over once there are two.
class _PinchRecognizer extends OneSequenceGestureRecognizer {
  _PinchRecognizer({super.debugOwner});

  late VoidCallback onStart;

  /// The point between the two fingers, each time the pair changes.
  late ValueChanged<Offset> onBaseline;

  /// How far apart the pair is now, against where it was at the baseline.
  late ValueChanged<double> onScale;
  late VoidCallback onEnd;

  final Map<int, Offset> _fingers = {};
  bool _pinching = false;
  double _span = 1;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _fingers[event.pointer] = event.position;
    if (_fingers.length < 2) {
      return;
    }
    if (!_pinching) {
      _pinching = true;
      // Claim first: a drag losing its arena here must not start afterwards.
      resolve(GestureDisposition.accepted);
      onStart();
    } else {
      resolve(GestureDisposition.accepted);
    }
    if (_fingers.length == 2) {
      _rebase();
    }
  }

  List<Offset> get _pair => _fingers.values.take(2).toList();

  double _distance() {
    final pair = _pair;
    return math.max((pair[0] - pair[1]).distance, 1);
  }

  void _rebase() {
    final pair = _pair;
    _span = _distance();
    onBaseline((pair[0] + pair[1]) / 2);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _fingers[event.pointer] = event.position;
      if (_pinching && _fingers.length >= 2) {
        onScale(_distance() / _span);
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      final paired = _fingers.keys.take(2).contains(event.pointer);
      _fingers.remove(event.pointer);
      stopTrackingPointer(event.pointer);
      if (_pinching && paired && _fingers.length >= 2) {
        _rebase();
      }
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _fingers.clear();
    if (_pinching) {
      _pinching = false;
      onEnd();
    }
  }

  @override
  String get debugDescription => 'reader pinch';
}

/// Keeps the line between the fingers where it is while the text reflows.
///
/// The verses are found by the zero-size marker each one starts with. The
/// place held is a share of the way from one marker to the next one down, and
/// the correction is applied during layout (see [ZoomScrollController]), so no
/// frame is ever painted in the wrong place.
class ZoomAnchor {
  ZoomAnchor(this.markers);

  /// The markers on the page, in reading order.
  final Iterable<GlobalKey> Function() markers;

  Offset _focal = Offset.zero;
  _Held? _held;
  bool _reflowed = false;

  /// Choose what to hold at [focal], a global position.
  void hold(Offset focal) {
    _focal = focal;
    _held = null;
  }

  /// The text is about to be laid out at a new size.
  void reflow() {
    _held ??= _pick();
    _reflowed = _held != null;
  }

  _Held? _pick() {
    GlobalKey? above;
    GlobalKey? below;
    var aboveY = 0.0;
    var belowY = 0.0;
    RenderObject? viewport;
    var focalY = 0.0;

    for (final key in markers()) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) {
        continue;
      }
      if (viewport == null) {
        final found = RenderAbstractViewport.maybeOf(box);
        if (found is! RenderBox) {
          continue;
        }
        viewport = found;
        focalY = (found as RenderBox).globalToLocal(_focal).dy;
      }
      final y = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (above == null || y <= focalY) {
        above = key;
        aboveY = y;
        below = null;
      } else if (below == null && y > aboveY + 0.5) {
        below = key;
        belowY = y;
        break;
      }
    }

    if (above == null) {
      return null;
    }
    // Between two markers the place is a share of that stretch; above the
    // first or below the last it is a fixed distance from the marker.
    final between = below != null && focalY >= aboveY;
    final share = between ? (focalY - aboveY) / (belowY - aboveY) : 0.0;
    return _Held(
      above: above,
      below: between ? below : null,
      share: share,
      offset: between ? 0 : focalY - aboveY,
      focalY: focalY,
    );
  }

  /// How far [position] must scroll to put the held place back.
  double? _take(ScrollPosition position) {
    final held = _held;
    if (!_reflowed || held == null) {
      return null;
    }
    final context = held.above.currentContext;
    final box = context?.findRenderObject();
    if (context == null ||
        box is! RenderBox ||
        context.findAncestorStateOfType<ScrollableState>()?.position !=
            position) {
      return null;
    }
    final viewport = RenderAbstractViewport.maybeOf(box);
    double? topOf(RenderObject? marker) =>
        marker is RenderBox
            ? marker.localToGlobal(Offset.zero, ancestor: viewport).dy
            : null;

    var y = topOf(box)! + held.offset;
    final next = topOf(held.below?.currentContext?.findRenderObject());
    if (next != null) {
      y += held.share * (next - topOf(box)!);
    }
    _reflowed = false;
    return y - held.focalY;
  }
}

class _Held {
  const _Held({
    required this.above,
    required this.below,
    required this.share,
    required this.offset,
    required this.focalY,
  });

  final GlobalKey above;
  final GlobalKey? below;
  final double share;
  final double offset;
  final double focalY;
}

/// A scroll controller that lets a [ZoomAnchor] adjust the offset as the
/// reflowed page is laid out.
class ZoomScrollController extends ScrollController {
  ZoomScrollController(this.anchor);

  final ZoomAnchor anchor;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _AnchoredPosition(
    anchor: anchor,
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
  );
}

class _AnchoredPosition extends ScrollPositionWithSingleContext {
  _AnchoredPosition({
    required this.anchor,
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
  });

  final ZoomAnchor anchor;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final delta = anchor._take(this);
    if (delta != null) {
      correctPixels(
        (pixels + delta).clamp(minScrollExtent, maxScrollExtent).toDouble(),
      );
    }
    return super.applyContentDimensions(minScrollExtent, maxScrollExtent);
  }
}

/// The size, shown briefly while a pinch is happening.
///
/// Without it the page grows with no number attached, and someone who has gone
/// too far has nothing to aim back at.
class ZoomBadge extends StatelessWidget {
  const ZoomBadge({super.key, required this.fontSize, required this.visible});

  final double fontSize;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: AppMotion.fast,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: tokens.ink.withValues(alpha: 0.82),
            borderRadius: AppRadii.pillAll,
          ),
          child: Text(
            '${fontSize.round()}',
            style: AppTextStyles.display(
              context,
              fontSize: 18,
              color: tokens.surface,
            ),
          ),
        ),
      ),
    );
  }
}
