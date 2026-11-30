import 'passage_progress.dart';
import 'tilawa_event.dart';

/// What the end-of-session card says, in one word. The copy chosen for it is
/// deliberately a mirror, not a verdict: the listener can miss words in a
/// noisy room, so nothing here is phrased as a mark.
enum RecitationOutcome {
  /// Not one word was heard.
  silent,

  /// A slip was confirmed.
  slips,

  /// No slip was confirmed, but some words behind the reciter were not heard.
  gaps,

  /// Everything heard was right, but the passage was not finished.
  partial,

  /// The whole passage was heard and nothing was flagged.
  complete,
}

/// The numbers behind the end-of-session card. Pure Dart.
class RecitationSummary {
  const RecitationSummary({
    required this.total,
    required this.recited,
    required this.tentative,
    required this.unverified,
    required this.wrong,
    required this.mistakes,
  });

  /// Reads the final state of [progress]; [mistakes] are what the engine
  /// confirmed when the session ended (null when it has not said).
  factory RecitationSummary.of(
    PassageProgress progress, {
    List<TilawaMistake>? mistakes,
  }) {
    final byKind = <MistakeKind, int>{};
    for (final m in mistakes ?? const <TilawaMistake>[]) {
      byKind[m.kind] = (byKind[m.kind] ?? 0) + 1;
    }
    return RecitationSummary(
      total: progress.length,
      recited: progress.countOf(WordStatus.recited),
      tentative: progress.countOf(WordStatus.tentative),
      unverified: progress.countOf(WordStatus.unverified),
      wrong: progress.countOf(WordStatus.wrong),
      mistakes: byKind,
    );
  }

  final int total;
  final int recited;
  final int tentative;
  final int unverified;
  final int wrong;

  /// Confirmed slips by kind, as the engine reported them at the end.
  final Map<MistakeKind, int> mistakes;

  /// Words the engine heard, settled or not.
  int get heard => recited + tentative;

  /// Share of the passage that was heard, 0..1.
  double get coverage => total == 0 ? 0 : (heard / total).clamp(0.0, 1.0);

  int get mistakeCount => mistakes.values.fold(0, (a, b) => a + b);

  /// Whether anything at all was flagged as wrong.
  bool get hasSlips => mistakeCount > 0 || wrong > 0;

  RecitationOutcome get outcome {
    if (heard == 0 && !hasSlips) {
      return RecitationOutcome.silent;
    }
    if (hasSlips) {
      return RecitationOutcome.slips;
    }
    if (unverified > 0) {
      return RecitationOutcome.gaps;
    }
    // Everything up to the last word heard was fine; short of the end it is
    // simply unfinished. A couple of trailing words are forgiven because the
    // engine settles the final word late.
    if (total - heard > 1) {
      return RecitationOutcome.partial;
    }
    return RecitationOutcome.complete;
  }
}
