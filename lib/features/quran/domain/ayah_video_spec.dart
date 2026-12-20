/// What a shared verse video or image should look like, and how long it runs.
///
/// Pure data: no colours, no widgets, no plugins. The frame widget turns a
/// [ShareStyle] into actual paint and the encoder turns a [VideoTimeline]
/// into a file, but the decisions — which verses, how big the type, how long
/// each verse stays on screen — are all made here where they can be tested.
library;

import '../../../core/share/share_background.dart';
import '../../../core/share/share_style.dart';

/// Output shape. The three that social platforms actually accept.
enum VideoAspect {
  /// 1080×1080 — feeds and WhatsApp.
  square(1080, 1080),

  /// 1080×1920 — stories and reels.
  portrait(1080, 1920),

  /// 1920×1080 — YouTube and a television.
  landscape(1920, 1080);

  const VideoAspect(this.width, this.height);

  final int width;
  final int height;

  double get ratio => width / height;

  /// The card shape this video shape is drawn in.
  ShareRatio get shareRatio => switch (this) {
    VideoAspect.square => ShareRatio.square,
    VideoAspect.portrait => ShareRatio.story,
    VideoAspect.landscape => ShareRatio.wide,
  };

  /// A video has no 4:5; a post-shaped style becomes a story.
  static VideoAspect fromRatio(ShareRatio ratio) => switch (ratio) {
    ShareRatio.square => VideoAspect.square,
    ShareRatio.wide => VideoAspect.landscape,
    ShareRatio.story || ShareRatio.post => VideoAspect.portrait,
  };
}

/// One verse holding the screen for as long as it is recited.
class VideoSegment {
  const VideoSegment({required this.verseNumber, required this.duration});

  final int verseNumber;
  final Duration duration;
}

/// One stretch of a video drawn from a single still: a verse, or a slice of a
/// verse when a progress bar has to move while it is recited.
class VideoSlice {
  const VideoSlice({
    required this.verseNumber,
    required this.start,
    required this.duration,
  });

  final int verseNumber;
  final Duration start;
  final Duration duration;

  /// Where the bar should stand while this slice is on screen: its middle, so
  /// the seconds label shows the second that is actually playing.
  Duration get middle => start + duration ~/ 2;
}

/// The running order of a video: which verse is on screen, and until when.
class VideoTimeline {
  const VideoTimeline(this.segments);

  final List<VideoSegment> segments;

  static const VideoTimeline empty = VideoTimeline([]);

  bool get isEmpty => segments.isEmpty;

  Duration get total =>
      segments.fold(Duration.zero, (sum, segment) => sum + segment.duration);

  /// Which verse is showing at [position].
  ///
  /// Past the end it stays on the last verse rather than going blank — a
  /// video whose final frame is empty looks like it failed.
  int? verseAt(Duration position) {
    if (segments.isEmpty) {
      return null;
    }
    var elapsed = Duration.zero;
    for (final segment in segments) {
      elapsed += segment.duration;
      if (position < elapsed) {
        return segment.verseNumber;
      }
    }
    return segments.last.verseNumber;
  }

  /// How long a still may stay up while a progress bar is moving: a second,
  /// stretched so a long recitation does not need hundreds of stills.
  static Duration sliceStep(Duration total, {int maxSlices = 90}) {
    final stretched = total.inMilliseconds ~/ maxSlices;
    return Duration(milliseconds: stretched < 1000 ? 1000 : stretched);
  }

  /// The stills a video is made of.
  ///
  /// Without a bar that is one per verse. With one, each verse is cut into
  /// equal pieces no longer than [step], on the verse's own boundaries, so the
  /// lit verse changes exactly when the recitation does and only the bar
  /// moves in between.
  List<VideoSlice> slices({Duration? step}) {
    final out = <VideoSlice>[];
    var elapsed = Duration.zero;
    for (final segment in segments) {
      final pieces =
          step == null || step <= Duration.zero
              ? 1
              : (segment.duration.inMicroseconds / step.inMicroseconds)
                  .ceil()
                  .clamp(1, 1 << 20);
      final piece = Duration(
        microseconds: segment.duration.inMicroseconds ~/ pieces,
      );
      for (var i = 0; i < pieces; i++) {
        // The last piece takes the rounding, so the pieces add up exactly.
        final length =
            i == pieces - 1
                ? segment.duration - piece * (pieces - 1)
                : piece;
        out.add(
          VideoSlice(
            verseNumber: segment.verseNumber,
            start: elapsed + piece * i,
            duration: length,
          ),
        );
      }
      elapsed += segment.duration;
    }
    return out;
  }

  /// Where each verse starts, for a progress bar or a seek.
  List<Duration> get starts {
    final starts = <Duration>[];
    var elapsed = Duration.zero;
    for (final segment in segments) {
      starts.add(elapsed);
      elapsed += segment.duration;
    }
    return starts;
  }

  /// Build a timeline from measured audio lengths, in verse order.
  ///
  /// A verse whose audio could not be measured still gets a turn: it is given
  /// [fallback] rather than being dropped, because a video that silently skips
  /// an ayah is worse than one that lingers a moment too long on it.
  static VideoTimeline fromDurations(
    Map<int, Duration?> durations, {
    Duration fallback = const Duration(seconds: 6),
  }) {
    final verses = durations.keys.toList()..sort();
    return VideoTimeline([
      for (final verse in verses)
        VideoSegment(
          verseNumber: verse,
          duration: _sane(durations[verse]) ?? fallback,
        ),
    ]);
  }

  /// A zero or absurd duration is a failed probe, not a real measurement.
  static Duration? _sane(Duration? value) {
    if (value == null || value <= Duration.zero) {
      return null;
    }
    return value > const Duration(minutes: 5) ? null : value;
  }
}

/// Everything the studio needs to render and export one passage.
///
/// How it looks (background, layout, shape, font, ink, scrim, blur, the little
/// switches) is a [ShareStyle], the same object the verse, dhikr and imsakiya
/// cards use, so one picker and one options panel serve all four.
class AyahVideoSpec {
  const AyahVideoSpec({
    required this.surahNumber,
    required this.fromVerse,
    required this.toVerse,
    required this.reciterCode,
    this.fontSize = 56,
    this.style = const ShareStyle(
      background: ShareBackground.photo('P20'),
      ratio: ShareRatio.story,
    ),
    this.reciterName = '',
  });

  final int surahNumber;
  final int fromVerse;
  final int toVerse;

  /// Which voice recites it. Verse-by-verse audio, so the passage can be cut
  /// at the ayah — a whole-surah recording has no seam to cut on.
  final String reciterCode;

  /// Point size on the export canvas, whose width is [VideoAspect.width].
  final double fontSize;

  final ShareStyle style;

  /// The voice's name as printed on the video; empty hides the line.
  final String reciterName;

  VideoAspect get aspect => VideoAspect.fromRatio(style.ratio);
  String get fontFamily => style.font.family;
  bool get showAppMark => style.showMark;

  /// The switches the video has on top of the shared ones live in the style's
  /// `extras`, so they are remembered with it. All default on.
  bool _on(String key) => style.extra(key, 'on') == 'on';

  bool get showSurahName => _on('surah');
  bool get showReciter => _on('reciter') && reciterName.isNotEmpty;
  bool get showProgress => _on('progress');

  /// A slow push-in on the photograph. Only photographs move, and not behind
  /// the framed panel, which would drift with them.
  bool get kenBurns =>
      _on('zoom') &&
      style.background.isPhoto &&
      style.layout != ShareLayout.framed;

  /// A long passage makes a long file and a slow export, and nobody watches a
  /// twelve-minute verse card. The studio refuses past this and says why.
  static const int maxVerses = 20;

  /// Smallest and largest type the studio will set.
  static const double minFontSize = 28;
  static const double maxFontSize = 110;

  int get verseCount => (toVerse - fromVerse + 1).clamp(0, 1 << 20);

  List<int> get verseNumbers => [
    for (var verse = fromVerse; verse <= toVerse; verse++) verse,
  ];

  bool get isTooLong => verseCount > maxVerses;

  /// Type that fits without the studio having to be told.
  ///
  /// Sized off the longest verse in the passage, not the average: the card is
  /// one fixed size, so the verse that overflows is the one that decides.
  static double suggestedFontSize(
    Iterable<String> verses, {
    VideoAspect aspect = VideoAspect.portrait,
  }) {
    if (verses.isEmpty) {
      return 56;
    }
    final longest = verses
        .map((text) => text.length)
        .reduce((a, b) => a > b ? a : b);

    final base = switch (longest) {
      <= 60 => 92.0,
      <= 120 => 76.0,
      <= 200 => 64.0,
      <= 320 => 54.0,
      <= 500 => 44.0,
      <= 800 => 36.0,
      _ => 30.0,
    };

    // A square has far less vertical room than a story for the same width.
    final roomFactor = switch (aspect) {
      VideoAspect.portrait => 1.0,
      VideoAspect.square => 0.82,
      VideoAspect.landscape => 0.7,
    };

    return (base * roomFactor).clamp(minFontSize, maxFontSize).toDouble();
  }

  AyahVideoSpec copyWith({
    int? surahNumber,
    int? fromVerse,
    int? toVerse,
    String? reciterCode,
    double? fontSize,
    ShareStyle? style,
    VideoAspect? aspect,
    String? reciterName,
  }) {
    final from = fromVerse ?? this.fromVerse;
    final to = toVerse ?? this.toVerse;
    var nextStyle = style ?? this.style;
    if (aspect != null) {
      nextStyle = nextStyle.copyWith(ratio: aspect.shareRatio);
    }
    return AyahVideoSpec(
      surahNumber: surahNumber ?? this.surahNumber,
      fromVerse: from,
      // Keep the range the right way round however the sliders were dragged.
      toVerse: to < from ? from : to,
      reciterCode: reciterCode ?? this.reciterCode,
      fontSize:
          (fontSize ?? this.fontSize)
              .clamp(minFontSize, maxFontSize)
              .toDouble(),
      style: nextStyle,
      reciterName: reciterName ?? this.reciterName,
    );
  }

  /// `an-nasr_1-3` — a file name someone can find again in their gallery.
  String fileStem(String surahSlug) =>
      fromVerse == toVerse
          ? '${surahSlug}_$fromVerse'
          : '${surahSlug}_$fromVerse-$toVerse';
}
