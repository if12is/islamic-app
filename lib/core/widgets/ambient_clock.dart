import 'dart:async';

import 'package:flutter/widgets.dart';

/// The one slow heartbeat behind every ambient animation: the backdrop, the
/// season's ornaments and the countdown arc.
///
/// A `Ticker` asks for a frame at every vsync even when nothing changed, and
/// each frame runs every backdrop blur on screen again — 120 times a second on
/// a fast phone. This is a plain timer instead, so an idle screen draws only
/// as often as something actually moves, and all of it in the same frame.
///
/// It stands still while a page is being scrolled, while one page slides over
/// another, and while the app is not in front (including behind the
/// notification shade), and runs no timer at all
/// while nothing listens.
class AmbientClock extends ChangeNotifier with WidgetsBindingObserver {
  AmbientClock._();

  static final AmbientClock instance = AmbientClock._();

  static const Duration frame = Duration(milliseconds: 50);

  /// How long after the last scroll movement the ambient motion resumes.
  static const Duration scrollRest = Duration(milliseconds: 250);

  Timer? _timer;
  bool _observing = false;
  int _resting = 0;
  final Set<Object> _holds = <Object>{};
  double _seconds = 0;

  /// Seconds of ambient motion so far; it does not advance while paused.
  double get seconds => _seconds;

  @visibleForTesting
  bool get isRunning => _timer != null;

  /// Keeps the motion still until [release] is given the same [owner].
  void hold(Object owner) => _holds.add(owner);

  void release(Object owner) => _holds.remove(owner);

  @visibleForTesting
  bool get isHeld => _holds.isNotEmpty;

  /// A page moved under a finger or a fling.
  void noteScroll() {
    if (_timer != null) {
      _resting = scrollRest.inMicroseconds ~/ frame.inMicroseconds;
    }
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(this);
    }
    _sync(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners && _observing) {
      _observing = false;
      WidgetsBinding.instance.removeObserver(this);
      _stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _sync(state);

  void _sync(AppLifecycleState? state) {
    final front = state == null || state == AppLifecycleState.resumed;
    if (front && hasListeners) {
      _timer ??= Timer.periodic(frame, _tick);
    } else {
      _stop();
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _resting = 0;
  }

  void _tick(Timer _) {
    if (_resting > 0) {
      _resting--;
      return;
    }
    if (_holds.isNotEmpty) {
      return;
    }
    _seconds += frame.inMicroseconds / Duration.microsecondsPerSecond;
    notifyListeners();
  }
}

/// Holds the ambient motion while anything below it scrolls. Mounted once,
/// above the navigator.
class AmbientScrollGate extends StatelessWidget {
  const AmbientScrollGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollUpdateNotification ||
            notification is OverscrollNotification) {
          AmbientClock.instance.noteScroll();
        }
        return false;
      },
      child: child,
    );
  }
}
