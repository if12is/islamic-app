/// Watches how far behind real time the listening engine is and decides when
/// the reciter should be told their phone may be too slow for the full model.
///
/// Pure Dart. Feed it every `TilawaLevel.lagMs` with the time it arrived. The
/// hint is *raised* only when the lag stays above [threshold] continuously for
/// [sustain] — a single slow frame never triggers it — and once raised it stays
/// until [reset] (a new session). It never changes the model by itself.
class LagWatch {
  LagWatch({
    this.threshold = const Duration(milliseconds: 2500),
    this.sustain = const Duration(seconds: 6),
  });

  final Duration threshold;
  final Duration sustain;

  DateTime? _overSince;
  bool _raised = false;
  double _smoothedMs = 0;
  bool _any = false;

  /// Whether the "try the Lite model" hint should be on screen.
  bool get raised => _raised;

  /// A calm, smoothed lag in milliseconds, for the little indicator.
  int get smoothedMs => _smoothedMs.round();

  /// Whether anything has been measured yet.
  bool get hasReading => _any;

  /// Whether the (smoothed) lag is currently over the threshold.
  bool get over => _smoothedMs > threshold.inMilliseconds;

  /// Returns true when the hint was raised by this reading.
  bool update(int lagMs, DateTime now) {
    final value = lagMs < 0 ? 0 : lagMs;
    _smoothedMs = _any ? _smoothedMs * 0.7 + value * 0.3 : value.toDouble();
    _any = true;
    if (value > threshold.inMilliseconds) {
      _overSince ??= now;
      if (!_raised && now.difference(_overSince!) >= sustain) {
        _raised = true;
        return true;
      }
    } else {
      _overSince = null;
    }
    return false;
  }

  void reset() {
    _overSince = null;
    _raised = false;
    _smoothedMs = 0;
    _any = false;
  }
}
