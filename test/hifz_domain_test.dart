import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/domain/entities/lag_watch.dart';
import 'package:islamic_app/features/quran/domain/entities/passage_progress.dart';
import 'package:islamic_app/features/quran/domain/entities/recitation_summary.dart';
import 'package:islamic_app/features/quran/domain/entities/tilawa_event.dart';
import 'package:islamic_app/features/quran/presentation/widgets/tilawa_passage_view.dart';

PassageProgress _nas() => PassageProgress(
  surah: 114,
  words: {
    for (var a = 1; a <= 6; a++)
      a: PassageProgress.splitWords(QuranLocalService.verse(114, a).text),
  },
);

TilawaPosition _at(PassageProgress p, int ayah, int word) {
  final at = WordPosition(114, ayah, word);
  return TilawaPosition(
    state: TrackState.locked,
    expected: at,
    observed: at,
    spanStart: const WordPosition(114, 1, 1),
    spanEnd: at,
    confidence: 1,
  );
}

void main() {
  group('LagWatch', () {
    final t0 = DateTime(2026, 1, 1, 12);

    test('stays quiet while the engine keeps up', () {
      final watch = LagWatch();
      for (var i = 0; i < 100; i++) {
        expect(
          watch.update(700, t0.add(Duration(milliseconds: i * 100))),
          isFalse,
        );
      }
      expect(watch.raised, isFalse);
      expect(watch.over, isFalse);
    });

    test('is raised only after the lag stays high for the whole window', () {
      final watch = LagWatch();
      expect(watch.update(3200, t0), isFalse);
      expect(watch.update(3300, t0.add(const Duration(seconds: 3))), isFalse);
      expect(watch.raised, isFalse);
      expect(watch.update(3400, t0.add(const Duration(seconds: 6))), isTrue);
      expect(watch.raised, isTrue);
    });

    test('a dip below the threshold restarts the window', () {
      final watch = LagWatch();
      watch.update(3200, t0);
      watch.update(900, t0.add(const Duration(seconds: 4)));
      expect(watch.update(3300, t0.add(const Duration(seconds: 5))), isFalse);
      expect(watch.update(3300, t0.add(const Duration(seconds: 9))), isFalse);
      expect(watch.update(3300, t0.add(const Duration(seconds: 11))), isTrue);
    });

    test('once raised it stays raised until reset', () {
      final watch = LagWatch(sustain: Duration.zero);
      expect(watch.update(4000, t0), isTrue);
      expect(watch.update(500, t0.add(const Duration(seconds: 1))), isFalse);
      expect(watch.raised, isTrue);
      watch.reset();
      expect(watch.raised, isFalse);
      expect(watch.hasReading, isFalse);
    });

    test('the displayed lag is smoothed, not jumpy', () {
      final watch = LagWatch();
      watch.update(1000, t0);
      watch.update(3000, t0.add(const Duration(milliseconds: 100)));
      expect(watch.smoothedMs, inInclusiveRange(1500, 1800));
    });
  });

  group('PassageProgress additions', () {
    test('countOf mirrors statusAt', () {
      final p = _nas();
      expect(p.countOf(WordStatus.pending), p.length);
      p.apply(_at(p, 1, 3));
      final recited = p.countOf(WordStatus.recited);
      final tentative = p.countOf(WordStatus.tentative);
      expect(recited + tentative, 3);
      expect(p.furthestHeard, 2);
    });

    test('finish settles the trailing tentative words and nothing else', () {
      final p = _nas();
      p.apply(_at(p, 1, 4));
      expect(p.countOf(WordStatus.tentative), PassageProgress.settleWords);
      p.finish();
      expect(p.countOf(WordStatus.tentative), 0);
      expect(p.countOf(WordStatus.recited), 4);
      expect(p.countOf(WordStatus.pending), p.length - 4);
    });
  });

  group('RecitationSummary', () {
    test('nothing heard is silent, not a failure of the reciter', () {
      final s = RecitationSummary.of(_nas());
      expect(s.outcome, RecitationOutcome.silent);
      expect(s.coverage, 0);
    });

    test('everything heard and nothing flagged is complete', () {
      final p = _nas();
      p.apply(_at(p, 6, 3));
      p.finish();
      final s = RecitationSummary.of(p, mistakes: const []);
      expect(s.outcome, RecitationOutcome.complete);
      expect(s.coverage, 1);
    });

    test('stopping early is partial', () {
      final p = _nas();
      p.apply(_at(p, 2, 2));
      p.finish();
      expect(RecitationSummary.of(p).outcome, RecitationOutcome.partial);
    });

    test('a confirmed slip is reported by kind', () {
      final p = _nas();
      p.apply(_at(p, 6, 3));
      p.apply(
        const TilawaChecker(
          id: 'x',
          state: CheckerState.confirmed,
          kind: MistakeKind.wrongWord,
          location: WordPosition(114, 4, 1),
          confidence: 0.9,
        ),
      );
      p.finish();
      final s = RecitationSummary.of(
        p,
        mistakes: const [
          TilawaMistake(MistakeKind.wrongWord, WordPosition(114, 4, 1)),
          TilawaMistake(MistakeKind.omittedWord, WordPosition(114, 5, 2)),
        ],
      );
      expect(s.outcome, RecitationOutcome.slips);
      expect(s.mistakeCount, 2);
      expect(s.mistakes[MistakeKind.wrongWord], 1);
      expect(s.wrong, 1);
    });

    test('words passed without being heard are gaps, not slips', () {
      final p = _nas();
      // The reciter is heard at ayah 1, then well into ayah 4, and the engine
      // places the span's start at ayah 4: ayahs 2-3 were never heard.
      p.apply(_at(p, 1, 4));
      p.apply(
        const TilawaPosition(
          state: TrackState.locked,
          expected: null,
          observed: WordPosition(114, 4, 4),
          spanStart: WordPosition(114, 4, 1),
          spanEnd: WordPosition(114, 4, 4),
          confidence: 1,
        ),
      );
      p.finish();
      final s = RecitationSummary.of(p);
      expect(s.unverified, greaterThan(0));
      expect(s.outcome, RecitationOutcome.gaps);
    });
  });

  group('firstLetterOf', () {
    test('keeps the vowel marks of the first letter and stops there', () {
      expect(firstLetterOf('بِسْمِ'), 'بِ');
      expect(firstLetterOf('قُلْ'), 'قُ');
      expect(firstLetterOf('ٱللَّهِ'), 'ٱ');
    });
  });
}
