import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../providers/reader_settings_provider.dart';

/// Which way a hand moves to turn forward: right in an Arabic book, left in a
/// left-to-right one. The page that comes next is the page the reader is
/// already pulling towards.
double forwardSign(BuildContext context) => context.isAppRtl ? 1 : -1;

/// A route that slides the next Surah in from the side the hand came from.
Route<T> slideInRoute<T>(BuildContext context, WidgetBuilder builder) {
  final from = Offset(-forwardSign(context), 0);
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder:
        (context, animation, _, child) => SlideTransition(
          position: Tween<Offset>(
            begin: from,
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
          child: child,
        ),
  );
}

/// Lets the reader pull the page sideways once it has reached the end of the
/// Surah, and calls [onCommit] when the pull is long or quick enough.
///
/// It does nothing anywhere else on the page: a sideways swipe in the middle
/// of a Surah is not a request to leave it. [progress] runs from 0 to 1 while
/// the hand moves and eases back to 0 if it lets go too early, so the hint
/// below can show how far the reader has pulled.
class SwipeToNextGesture extends StatefulWidget {
  const SwipeToNextGesture({
    super.key,
    required this.enabled,
    required this.atEnd,
    required this.progress,
    required this.onCommit,
    required this.child,
  });

  final bool enabled;
  final ValueListenable<bool> atEnd;
  final ValueNotifier<double> progress;
  final VoidCallback onCommit;
  final Widget child;

  @override
  State<SwipeToNextGesture> createState() => _SwipeToNextGestureState();
}

class _SwipeToNextGestureState extends State<SwipeToNextGesture>
    with SingleTickerProviderStateMixin {
  /// How far a full pull is, as a share of the screen's width.
  static const double _fullPull = 0.34;

  late final AnimationController _snap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(() => widget.progress.value = _from * (1 - _snap.value));

  double _from = 0;
  double _travelled = 0;
  bool _active = false;

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  void _start(DragStartDetails _) {
    _snap.stop();
    _active = widget.enabled && widget.atEnd.value;
    _travelled = 0;
  }

  void _update(DragUpdateDetails details) {
    if (!_active) return;
    final width = MediaQuery.sizeOf(context).width;
    _travelled = math.max(
      0,
      _travelled + details.delta.dx * forwardSign(context),
    );
    widget.progress.value = (_travelled / (width * _fullPull)).clamp(0.0, 1.0);
  }

  void _end(DragEndDetails details) {
    if (!_active) return;
    _active = false;
    final speed = details.velocity.pixelsPerSecond.dx * forwardSign(context);
    final value = widget.progress.value;
    if (value >= 1 || (speed > 900 && value > 0.25)) {
      widget.onCommit();
      // The route has taken over: leave the pull where it is until the page is
      // gone, rather than snapping back under the incoming slide.
      return;
    }
    _release();
  }

  void _release() {
    _from = widget.progress.value;
    _snap.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final sign = forwardSign(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: widget.enabled ? _start : null,
      onHorizontalDragUpdate: widget.enabled ? _update : null,
      onHorizontalDragEnd: widget.enabled ? _end : null,
      onHorizontalDragCancel: widget.enabled ? _release : null,
      child: ValueListenableBuilder<double>(
        valueListenable: widget.progress,
        // The page itself is not rebuilt as the hand moves: only moved.
        child: widget.child,
        builder:
            (context, value, child) => Transform.translate(
              offset: Offset(sign * 44 * Curves.easeOut.transform(value), 0),
              child: child,
            ),
      ),
    );
  }
}

/// The same hand movement for the page-by-page view, where the sideways drag
/// already belongs to the pages. Pulling further forward on the last page
/// shows up as overscroll, which is measured here instead of dragged.
class OverscrollToNextSurah extends StatefulWidget {
  const OverscrollToNextSurah({
    super.key,
    required this.enabled,
    required this.atEnd,
    required this.progress,
    required this.onCommit,
    required this.child,
  });

  final bool enabled;
  final ValueListenable<bool> atEnd;
  final ValueNotifier<double> progress;
  final VoidCallback onCommit;
  final Widget child;

  @override
  State<OverscrollToNextSurah> createState() => _OverscrollToNextSurahState();
}

class _OverscrollToNextSurahState extends State<OverscrollToNextSurah>
    with SingleTickerProviderStateMixin {
  static const double _fullPull = 0.34;

  late final AnimationController _snap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(() => widget.progress.value = _from * (1 - _snap.value));

  double _from = 0;
  double _travelled = 0;

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  bool _onNotification(ScrollNotification notification) {
    if (!widget.enabled || notification.metrics.axis != Axis.horizontal) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _snap.stop();
      _travelled = 0;
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null &&
        widget.atEnd.value) {
      final width = MediaQuery.sizeOf(context).width;
      _travelled = math.max(0, _travelled + notification.overscroll);
      widget.progress.value = (_travelled / (width * _fullPull)).clamp(
        0.0,
        1.0,
      );
    } else if (notification is ScrollEndNotification) {
      if (widget.progress.value >= 1) {
        widget.onCommit();
      } else if (widget.progress.value > 0) {
        _from = widget.progress.value;
        _snap.forward(from: 0);
      }
      _travelled = 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final sign = forwardSign(context);
    return NotificationListener<ScrollNotification>(
      onNotification: _onNotification,
      child: ValueListenableBuilder<double>(
        valueListenable: widget.progress,
        child: widget.child,
        builder:
            (context, value, child) => Transform.translate(
              offset: Offset(sign * 44 * Curves.easeOut.transform(value), 0),
              child: child,
            ),
      ),
    );
  }
}

/// The line under the last verse that says there is more, and shows it
/// moving as the reader pulls. It plays only while the end is on screen.
class SwipeNextHint extends StatefulWidget {
  const SwipeNextHint({
    super.key,
    required this.atEnd,
    required this.progress,
    required this.nextName,
    required this.palette,
  });

  final ValueListenable<bool> atEnd;
  final ValueNotifier<double> progress;
  final String nextName;
  final ReaderPalette palette;

  @override
  State<SwipeNextHint> createState() => _SwipeNextHintState();
}

class _SwipeNextHintState extends State<SwipeNextHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void initState() {
    super.initState();
    widget.atEnd.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    widget.atEnd.removeListener(_sync);
    _loop.dispose();
    super.dispose();
  }

  void _sync() {
    if (!mounted) return;
    final still = MediaQuery.of(context).disableAnimations;
    if (widget.atEnd.value && !still) {
      if (!_loop.isAnimating) _loop.repeat();
    } else {
      _loop.stop();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final visible = widget.atEnd.value;
    final sign = forwardSign(context);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOut,
      opacity: visible ? 1 : 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        offset: visible ? Offset.zero : const Offset(0, 0.6),
        child: ExcludeSemantics(
          excluding: !visible,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: ValueListenableBuilder<double>(
              valueListenable: widget.progress,
              builder: (context, pull, _) {
                final ready = pull >= 1;
                final tint = ready ? palette.accent : palette.text;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 26,
                      child: AnimatedBuilder(
                        animation: _loop,
                        builder:
                            (context, _) => Row(
                              mainAxisSize: MainAxisSize.min,
                              textDirection: TextDirection.ltr,
                              children: [
                                for (var i = 0; i < 3; i++)
                                  _Chevron(
                                    // Three chevrons light up in turn, in the
                                    // direction the hand should go. Holding
                                    // still, they are simply all lit.
                                    glow:
                                        _loop.isAnimating
                                            ? _wave(_loop.value, i, sign)
                                            : 0.7,
                                    pull: pull,
                                    color: tint,
                                    pointsRight: sign > 0,
                                  ),
                              ],
                            ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ready
                          ? context.tr('swipe_next_release')
                          : context.tr('swipe_next_hint'),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: tint.withValues(alpha: 0.75),
                      ),
                    ),
                    Text(
                      widget.nextName,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: tint,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // How far the pull has come.
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: SizedBox(
                        width: 120,
                        height: 4,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ColoredBox(
                                color: palette.text.withValues(alpha: 0.12),
                              ),
                            ),
                            Align(
                              alignment:
                                  sign > 0
                                      ? Alignment.centerLeft
                                      : Alignment.centerRight,
                              child: FractionallySizedBox(
                                widthFactor: pull,
                                heightFactor: 1,
                                child: ColoredBox(color: palette.accent),
                              ),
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
      ),
    );
  }

  /// A pulse that travels along the chevrons in the swipe's direction.
  double _wave(double t, int index, double sign) {
    final order = sign > 0 ? index : 2 - index;
    final phase = (t * 3 - order) % 3;
    final distance = phase < 0 ? phase + 3 : phase;
    return (1 - (distance / 1.4)).clamp(0.0, 1.0) * 0.75 + 0.25;
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron({
    required this.glow,
    required this.pull,
    required this.color,
    required this.pointsRight,
  });

  final double glow;
  final double pull;
  final Color color;
  final bool pointsRight;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: math.max(glow, pull).clamp(0.0, 1.0),
      // Left-to-right whatever the app's language: the icon would otherwise
      // mirror itself and point against the swipe it is asking for.
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Icon(
          pointsRight
              ? Icons.chevron_right_rounded
              : Icons.chevron_left_rounded,
          size: 26,
          color: color,
        ),
      ),
    );
  }
}
