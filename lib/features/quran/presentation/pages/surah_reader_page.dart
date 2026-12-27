import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    as lg
    show
        GlassContainer,
        GlassMenu,
        GlassMenuItem,
        GlassSurfaceStyle,
        InheritedGlassSurfaceStyle,
        LiquidRoundedSuperellipse;
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_glass_scope.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/islamic_ornaments.dart';
import '../../data/bookmark_store.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../data/services/mushaf_reader.dart';
import '../../data/services/quran_english_translation.dart';
import '../../data/services/quran_local_service.dart';
import '../../domain/entities/riwaya.dart';
import '../../domain/entities/tilawa_event.dart';
import '../../domain/tajweed_palette.dart';
import '../../domain/word_meaning.dart';
import '../controllers/recitation_session.dart';
import '../providers/bookmarks_provider.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/reader_settings_provider.dart';
import '../providers/reading_history_provider.dart';
import '../providers/reading_progress_provider.dart';
import '../providers/word_meanings_provider.dart';
import '../widgets/ayah_actions_sheet.dart';
import '../widgets/player_sheet.dart';
import '../widgets/reader_settings_sheet.dart';
import '../widgets/reader_tour.dart';
import '../widgets/mushaf_ornament.dart';
import '../widgets/reader_zoom.dart';
import '../widgets/recitation_bar.dart';
import '../widgets/recitation_layer.dart';
import '../widgets/swipe_to_next_surah.dart';
import '../widgets/tafsir_sheet.dart';
import '../widgets/tajweed_text.dart';
import '../widgets/word_marks.dart';
import '../widgets/word_meaning_bubble.dart';
import '../widgets/word_meanings_sheet.dart';
import 'bookmarks_page.dart';
import 'hifz_page.dart';
import 'notes_page.dart';
import 'recitation_page.dart';

/// The Quran reader.
///
/// Text comes from the bundled Mushaf, so opening a surah is instant and works
/// with no connection. Tapping a verse selects it and tapping it again opens
/// its actions — selecting is never the same thing as bookmarking.
class SurahReaderPage extends ConsumerStatefulWidget {
  const SurahReaderPage({
    super.key,
    this.surahNumber,
    this.juzNumber,
    this.hizbNumber,
    this.pageNumber,
    this.initialVerse,
    this.autoPlay = false,
    this.historyId,
    this.recite,
  }) : assert(
         surahNumber != null ||
             juzNumber != null ||
             hizbNumber != null ||
             pageNumber != null,
         'Provide a surah, juz, hizb, or page to read',
       );

  final int? surahNumber;
  final int? juzNumber;
  final int? hizbNumber;
  final int? pageNumber;

  /// Verse to scroll to on open (search results, bookmarks, resume).
  final int? initialVerse;

  /// Start reciting as soon as the passage is loaded (notification actions).
  final bool autoPlay;

  /// Open ready to recite this passage from memory (a memorisation item). Hafs
  /// numbering, inside [surahNumber].
  final RecitationPassage? recite;

  /// The reading-history line this session continues, when it was opened
  /// from one ("continue", the history sheet, the wird). Without it a new
  /// line starts, so a verse opened from a search does not drag the reader's
  /// khatmah along with it.
  final String? historyId;

  @override
  ConsumerState<SurahReaderPage> createState() => _SurahReaderPageState();
}

class _SurahReaderPageState extends ConsumerState<SurahReaderPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final ScrollController _scrollController = ZoomScrollController(
    _zoomAnchor,
  );
  final Map<String, GlobalKey> _verseKeys = {};

  /// Holds the reader's place while a pinch reflows the text.
  late final ZoomAnchor _zoomAnchor = ZoomAnchor(_markersOnScreen);

  /// Page view: one controller a leaf, so a pinch can hold its place too.
  final Map<int, ScrollController> _leafControllers = {};

  /// Two fingers are on the page.
  bool _pinching = false;

  /// One recognizer per verse, kept for the life of the page so page mode can
  /// build and rebuild pages without disposing spans that are still on screen.
  final Map<String, TapGestureRecognizer> _tapRecognizers = {};

  List<QuranVerse> _verses = const [];

  /// English translation keyed by `surah:ayah`, filled when that language is on.
  Map<String, String> _english = const {};
  String? _selectedKey;
  bool _loading = true;

  /// The chosen reading could not be loaded, so what is on screen is Hafs.
  ///
  /// Shown rather than swallowed. A reader who asked for Warsh and is quietly
  /// given Hafs has no way to tell, and would recite from it.
  bool _editionUnavailable = false;
  String _errorKey = '';

  int _headerJuz = 1;
  int _headerPage = 1;
  int _headerQuarter = 1;
  String _headerSurahName = '';

  Ticker? _autoScrollTicker;
  bool _autoScrolling = false;

  /// When the size readout should disappear, or null when it is hidden.
  ///
  /// A timestamp rather than a timer that gets cancelled and remade on every
  /// frame of a pinch: the pinch fires many times a second, and the badge only
  /// needs to know whether the last change was recent.
  DateTime? _zoomBadgeUntil;

  /// Elapsed time at the previous tick, so movement follows the clock.
  Duration _lastTick = Duration.zero;

  /// True while a finger is driving the scroll.
  bool _userIsScrolling = false;

  /// Pixels a second at speed 1.0 — a comfortable reading pace.
  static const double _pixelsPerSecond = 42;

  PageController? _pageController;
  List<int> _pages = const [];

  Timer? _saveDebounce;
  Timer? _readingClock;
  double? _previousBrightness;
  int _lastRecordedPage = 0;

  /// This sitting's line in the reading history.
  String? _historyId;

  /// The page at the top of the screen, and the timer that logs it once it
  /// has stayed there long enough to have been read.
  int _dwellPage = 0;
  Timer? _pageDwell;

  @override
  void initState() {
    super.initState();
    _historyId = widget.historyId;
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _startReadingClock();
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Leaving the app mid-page must not lose the position, so write it now
    // instead of waiting for the scroll debounce.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _saveDebounce?.cancel();
      final verse = _currentVerse();
      if (verse != null) {
        _persistPosition(verse);
      }
    }
  }

  /// Where the reader is right now: the selected verse if there is one,
  /// otherwise whatever sits at the top of the viewport.
  QuranVerse? _currentVerse() {
    if (_selectedKey != null) {
      for (final verse in _verses) {
        if (verse.key == _selectedKey) {
          return verse;
        }
      }
    }
    return _firstVisibleVerse();
  }

  /// The verse the header's bookmark button acts on. A notifier of its own,
  /// so that scrolling redraws the button and nothing else.
  final ValueNotifier<QuranVerse?> _bookmarkTarget = ValueNotifier(null);

  /// What the button removed in this sitting, so that pressing it again brings
  /// a verse's tag and note back rather than a blank mark.
  final Map<String, List<QuranBookmark>> _removedBookmarks = {};
  bool _togglingBookmark = false;
  VoidCallback? _dismissBookmarkToast;

  /// [_currentVerse], except that the page-turning view walks past the verses
  /// that were opened: there it is the selected or first verse of the leaf.
  QuranVerse? _verseToBookmark() {
    if (_verses.isEmpty) {
      return null;
    }
    final controller = _pageController;
    if (ref.read(readerSettingsProvider).viewMode == ReaderViewMode.pages &&
        controller != null &&
        controller.hasClients &&
        _pages.isNotEmpty) {
      final index = (controller.page?.round() ?? _pages.indexOf(_headerPage))
          .clamp(0, _pages.length - 1);
      final leaf = _versesOnPage(_pages[index]);
      if (leaf.isNotEmpty) {
        return leaf.firstWhere(
          (verse) => verse.key == _selectedKey,
          orElse: () => leaf.first,
        );
      }
    }
    return _currentVerse();
  }

  /// One press saves the verse, the next removes it; nothing is opened.
  Future<void> _toggleBookmark() async {
    final verse = _verseToBookmark();
    if (verse == null || _togglingBookmark) {
      return;
    }
    _togglingBookmark = true;
    // Taken now: the toast outlives this page.
    final bookmarks = ref.read(bookmarksProvider.notifier);
    try {
      final earlier = _removedBookmarks.remove(verse.key);
      final alreadySaved = (await ref.read(bookmarksProvider.future)).any(
        (item) =>
            item.surahNumber == verse.surahNumber &&
            verse.coversHafs(item.verseNumber),
      );
      if (earlier != null && !alreadySaved) {
        await bookmarks.restore(earlier);
        if (mounted) _bookmarkSaved(verse);
        return;
      }
      final removed = await bookmarks.toggle(verse);
      if (!mounted) {
        return;
      }
      if (removed.isEmpty) {
        _bookmarkSaved(verse);
        return;
      }
      _removedBookmarks[verse.key] = removed;
      final noted = removed.any((item) => item.note.isNotEmpty);
      _bookmarkToast(
        verse,
        noted ? 'reader_bookmark_removed_note' : 'reader_bookmark_removed',
        actionKey: 'undo',
        // Longer where there are words to lose.
        duration: Duration(seconds: noted ? 7 : 4),
        onAction: () {
          _removedBookmarks.remove(verse.key);
          unawaited(bookmarks.restore(removed));
        },
      );
    } catch (e, stack) {
      AppLogger.error('Failed to toggle a bookmark', e, stack);
    } finally {
      _togglingBookmark = false;
    }
  }

  void _bookmarkSaved(QuranVerse verse) {
    final navigator = Navigator.of(context);
    _bookmarkToast(
      verse,
      'reader_bookmark_saved',
      actionKey: 'reader_bookmark_view',
      onAction: () {
        if (navigator.mounted) {
          _openBookmarks(navigator);
        }
      },
    );
  }

  void _bookmarkToast(
    QuranVerse verse,
    String messageKey, {
    required String actionKey,
    required VoidCallback onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    _clearBookmarkToast();
    final message = context
        .tr(messageKey)
        .replaceAll('{verse}', _localizedNumber(verse.numberInSurah))
        .replaceAll(
          '{surah}',
          context.isAppRtl ? verse.surahNameAr : verse.surahNameEn,
        );
    _dismissBookmarkToast = AppToast.show(
      context,
      message,
      type: AppToastType.success,
      // At the foot: at the top it would cover the button itself, and the
      // next press is the way to take it back.
      atBottom: true,
      duration: duration,
      actionLabel: context.tr(actionKey),
      onAction: () {
        _clearBookmarkToast();
        onAction();
      },
    );
  }

  void _clearBookmarkToast() {
    final dismiss = _dismissBookmarkToast;
    _dismissBookmarkToast = null;
    try {
      dismiss?.call();
    } catch (_) {
      // It had already left by itself.
    }
  }

  void _openBookmarks(NavigatorState navigator) {
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const BookmarksPage()),
    );
  }

  /// Whether the last verse is on screen, and how far the reader has pulled
  /// the page sideways to carry on to the next Surah.
  final ValueNotifier<bool> _atEnd = ValueNotifier<bool>(false);
  final ValueNotifier<double> _swipePull = ValueNotifier<double>(0);

  /// Page-by-page view: whether the page on screen is the Surah's last.
  final ValueNotifier<bool> _onLastPage = ValueNotifier<bool>(false);

  void _checkAtEnd() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    _atEnd.value = position.hasContentDimensions && position.extentAfter < 48;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveDebounce?.cancel();
    _pageDwell?.cancel();
    _readingClock?.cancel();
    _autoScrollTicker?.dispose();
    for (final recognizer in [
      ..._tapRecognizers.values,
      ..._wordRecognizers.values,
    ]) {
      recognizer.dispose();
    }
    _recitation?.dispose();
    _pageController?.dispose();
    _scrollController.dispose();
    _bookmarkTarget.dispose();
    for (final controller in _leafControllers.values) {
      controller.dispose();
    }
    _atEnd.dispose();
    _onLastPage.dispose();
    _swipePull.dispose();
    _releaseScreenSettings();
    super.dispose();
  }

  // ------------------------------------------------------------ recitation

  /// The recitation going on in this page, or null while it is only read.
  RecitationSession? _recitation;

  /// Where a recitation starts, and how far it goes. The scope is null when
  /// the passage was given from outside.
  QuranVerse? _reciteFrom;
  RecitationScope? _reciteScope;
  bool _reciteConcealed = true;
  final RecitationAnchors _anchors = RecitationAnchors();
  int _followedWord = -1;

  /// Turn this page into the one being recited, from [verse] on.
  ///
  /// The listener knows the Hafs text alone. Over another reading's page it
  /// would call that reading's own words mistakes, so there the recitation
  /// opens on its own page, which shows Hafs and says so.
  void _startReciting(QuranVerse verse, {RecitationPassage? passage}) {
    if (ref.read(readerSettingsProvider).edition != MushafEdition.hafs) {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder:
                (_) => RecitationPage(
                  surahNumber: passage?.surah ?? verse.surahNumber,
                  fromAyah: passage?.fromAyah ?? verse.hafsVerseNumber,
                  toAyah: passage?.toAyah ?? verse.hafsVerseNumber,
                ),
          ),
        ),
      );
      return;
    }
    if (_autoScrolling) {
      _toggleAutoScroll();
    }
    unawaited(ref.read(quranAudioProvider.notifier).stop());
    _reciteFrom = verse;
    _reciteScope = passage == null ? RecitationScope.page : null;
    final wanted = passage ?? _passageFor(verse, RecitationScope.page);
    final current = _recitation;
    if (current != null) {
      current.setPassage(wanted);
    } else {
      _recitation = RecitationSession(
        ref.read(tilawaBackendProvider),
        passage: wanted,
      )..addListener(_onRecitation);
      // Reciting is minutes without a touch.
      unawaited(WakelockPlus.enable().catchError((_) {}));
    }
    _followedWord = -1;
    setState(() => _selectedKey = null);
    _scrollToVerse('${wanted.surah}:${wanted.fromAyah}');
  }

  RecitationPassage _passageFor(QuranVerse from, RecitationScope scope) {
    final surah = from.surahNumber;
    final last = QuranLocalService.surahInfo(surah).versesCount;
    final first = from.hafsVerseNumber;
    return RecitationPassage(surah, first, switch (scope) {
      RecitationScope.verse => first,
      RecitationScope.surah => last,
      RecitationScope.page => QuranLocalService.versesOfPage(from.page)
          .where((verse) => verse.surahNumber == surah)
          .fold(
            first,
            (end, verse) =>
                verse.hafsVerseNumber > end ? verse.hafsVerseNumber : end,
          ),
    });
  }

  void _setReciteScope(RecitationScope scope) {
    final from = _reciteFrom;
    if (from == null) {
      return;
    }
    _recitation?.setPassage(_passageFor(from, scope));
    setState(() => _reciteScope = scope);
  }

  void _stopReciting() {
    final session = _recitation;
    if (session == null) {
      return;
    }
    setState(() => _recitation = null);
    // After the frame: the page still draws from it until then.
    WidgetsBinding.instance.addPostFrameCallback((_) => session.dispose());
    if (!ref.read(readerSettingsProvider).keepScreenOn) {
      unawaited(WakelockPlus.disable().catchError((_) {}));
    }
  }

  /// Keep the word being recited in the upper half of the screen, turning the
  /// leaf when the reciter does.
  void _onRecitation() {
    final session = _recitation;
    final progress = session?.progress;
    if (!mounted || session == null || progress == null) {
      return;
    }
    if (!session.isListening) {
      _followedWord = -1;
      return;
    }
    // The next word, not the last one heard: it is what the eye wants.
    final word = (progress.furthestHeard + 1).clamp(0, progress.length - 1);
    if (word == _followedWord) {
      return;
    }
    _followedWord = word;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _followWord(progress.keyAt(word), word);
    });
  }

  void _followWord(WordPosition at, int index) {
    final still = MediaQuery.disableAnimationsOf(context);
    final pages = _pageController;
    if (ref.read(readerSettingsProvider).viewMode == ReaderViewMode.pages &&
        pages != null &&
        pages.hasClients) {
      final leaf = _pages.indexOf(
        QuranLocalService.verse(at.surah, at.ayah).page,
      );
      if (leaf >= 0 && leaf != pages.page?.round()) {
        if (still) {
          pages.jumpToPage(leaf);
        } else {
          unawaited(
            pages.animateToPage(
              leaf,
              duration: AppMotion.slow,
              curve: AppMotion.enter,
            ),
          );
        }
        return;
      }
    }
    final found = _anchors.find(index);
    if (found == null) {
      return;
    }
    final (rect, element) = found;
    final position = Scrollable.maybeOf(element)?.position;
    if (position == null || _userIsScrolling) {
      return;
    }
    final height = MediaQuery.sizeOf(context).height;
    final top = MediaQuery.paddingOf(context).top + AppGlassBar.toolbarHeight;
    if (rect.top > top + 8 && rect.bottom < height * 0.55) {
      return;
    }
    final target = (position.pixels + rect.top - height * 0.26).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (still) {
      position.jumpTo(target);
    } else {
      unawaited(
        position.animateTo(
          target,
          duration: AppMotion.slow,
          curve: AppMotion.enter,
        ),
      );
    }
  }

  Future<void> _load() async {
    try {
      final edition = ref.read(readerSettingsProvider).edition;

      var verses = switch (widget) {
        SurahReaderPage(surahNumber: final surah?) =>
          QuranLocalService.versesOfSurah(surah),
        SurahReaderPage(juzNumber: final juz?) => QuranLocalService.versesOfJuz(
          juz,
        ),
        SurahReaderPage(hizbNumber: final hizb?) =>
          QuranLocalService.versesOfHizb(hizb),
        SurahReaderPage(pageNumber: final page?) =>
          QuranLocalService.versesOfPage(page),
        _ => const <QuranVerse>[],
      };

      // Every opening obeys the reading, not just a whole surah.
      //
      // A juz, a hizb and a page cross surah boundaries, and the other
      // mushafs are published one surah at a time — so the selection is made
      // in Hafs, where the divisions are defined, and then each surah in it is
      // re-read in the chosen mushaf. The boundary stays where the Qur'an's
      // own index puts it; the words on the page are the ones the reader
      // picked. A page that came back part Warsh and part Hafs would be worse
      // than one that admits it could not fetch the reading, so it is all or
      // nothing and the notice says which.
      if (edition != MushafEdition.hafs && verses.isNotEmpty) {
        final other =
            widget.surahNumber != null
                ? await MushafReader.versesOfSurah(edition, widget.surahNumber!)
                : await MushafReader.versesLike(edition, verses);
        if (other.isNotEmpty) {
          verses = other;
        } else if (mounted) {
          // Offline and not yet downloaded. Saying so is the point: Hafs under
          // a Warsh heading is the silent substitution this change exists to
          // end.
          _editionUnavailable = true;
        }
      }

      _verseKeys.clear();
      for (final verse in verses) {
        _verseKeys[verse.key] = GlobalKey();
      }

      setState(() {
        _verses = verses;
        _loading = false;
        if (verses.isNotEmpty) {
          _headerJuz = verses.first.juz;
          _headerPage = verses.first.page;
          _headerQuarter = verses.first.hizbQuarter;
          _headerSurahName = verses.first.surahNameAr;
        }
      });

      if (verses.isNotEmpty) {
        _pages = _pageRangeFor(verses);
        _lastRecordedPage = verses.first.page;
        unawaited(
          ref
              .read(readingProgressProvider.notifier)
              .recordPage(verses.first.page),
        );
      }

      await _applyScreenSettings();
      _restorePosition();
      if (widget.recite case final passage?
          when mounted && _recitation == null) {
        final from = verses.where((v) => v.coversHafs(passage.fromAyah));
        if (from.isNotEmpty) {
          _startReciting(from.first, passage: passage);
        }
      }

      if (widget.autoPlay && verses.isNotEmpty) {
        // The requested verse is a Hafs address, like every stored place —
        // and it may be the second Hafs verse of one this reading merges, so
        // it is matched against everything the verse carries rather than
        // against its first number alone.
        final index =
            widget.initialVerse == null
                ? 0
                : verses.indexWhere(
                  (verse) => verse.coversHafs(widget.initialVerse!),
                );
        await _playFrom(verses[index < 0 ? 0 : index]);
      }

      // After the page is up, not before: a walkthrough over a blank screen
      // describes nothing. Never over an autoplay, which the reader started
      // on purpose and should not have to dismiss a card to hear.
      if (mounted &&
          !widget.autoPlay &&
          widget.recite == null &&
          _errorKey.isEmpty) {
        await ReaderTour.maybeShow(context);
      }
      if (mounted) {
        unawaited(_loadEnglish(verses));
      }
    } catch (e, stack) {
      AppLogger.error('Failed to load verses', e, stack);
      if (mounted) {
        setState(() {
          _errorKey = 'unable_load_verses_later';
          _loading = false;
        });
      }
    }
  }

  /// Jump to the requested verse, or back to where the reader stopped.
  void _restorePosition() {
    final target = _resolveResumeVerse();
    if (target == null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 250), () {
        if (mounted) {
          _scrollToVerse(target, select: widget.initialVerse != null);
        }
      });
    });
  }

  String? _resolveResumeVerse() {
    if (widget.initialVerse != null && widget.surahNumber != null) {
      return _keyForHafs(widget.surahNumber!, widget.initialVerse!);
    }

    final lastRead = ref.read(lastReadProvider);
    if (lastRead == null || widget.surahNumber == null) {
      return null;
    }
    if (lastRead.surahNumber != widget.surahNumber) {
      return null;
    }
    return _keyForHafs(lastRead.surahNumber, lastRead.verseNumber);
  }

  /// The key of the loaded verse that holds a stored Hafs address.
  ///
  /// Saved places are Hafs; the page may be Warsh or Qalun, where the same
  /// words carry a different number. Matching on the number alone would land
  /// a reader a verse or two from where they stopped — further and further as
  /// the surah goes on, since the readings drift rather than offset.
  String _keyForHafs(int surahNumber, int hafsVerse) {
    QuranVerse? nearest;
    for (final verse in _verses) {
      if (verse.surahNumber != surahNumber) {
        continue;
      }
      if (verse.coversHafs(hafsVerse)) {
        return verse.key;
      }
      // A merged verse covers more than one Hafs number but reports the first;
      // the one to land on is the last that starts at or before the target.
      if (verse.hafsVerseNumber < hafsVerse &&
          (nearest == null ||
              verse.hafsVerseNumber > nearest.hafsVerseNumber)) {
        nearest = verse;
      }
    }
    return nearest?.key ?? '$surahNumber:$hafsVerse';
  }

  Future<void> _applyScreenSettings() async {
    final settings = ref.read(readerSettingsProvider);

    if (settings.keepScreenOn) {
      await WakelockPlus.enable();
    }

    final brightness = settings.brightnessOverride;
    if (brightness != null) {
      try {
        _previousBrightness = await ScreenBrightness().application;
        await ScreenBrightness().setApplicationScreenBrightness(brightness);
      } catch (e) {
        AppLogger.warning('Brightness lock unavailable: $e');
      }
    }
  }

  Future<void> _releaseScreenSettings() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {
      // Nothing to release.
    }

    if (_previousBrightness != null) {
      try {
        await ScreenBrightness().resetApplicationScreenBrightness();
      } catch (_) {
        // Brightness already restored by the system.
      }
    }
  }

  void _onScroll() {
    if (_verses.isEmpty) {
      return;
    }

    final topVerse = _firstVisibleVerse();
    if (topVerse == null) {
      return;
    }
    if (_selectedKey == null) {
      _bookmarkTarget.value = topVerse;
    }

    if (topVerse.juz != _headerJuz ||
        topVerse.page != _headerPage ||
        topVerse.hizbQuarter != _headerQuarter ||
        topVerse.surahNameAr != _headerSurahName) {
      setState(() {
        _headerJuz = topVerse.juz;
        _headerPage = topVerse.page;
        _headerQuarter = topVerse.hizbQuarter;
        _headerSurahName = topVerse.surahNameAr;
      });
    }

    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 600), () {
      _persistPosition(topVerse);
    });

    // The debounce above only fires once the page stops moving, and under
    // auto-scroll it never stops: every frame restarts it, so a surah read
    // hands-free logged its first page and its last. A page that has stayed
    // at the top for a few seconds has been read, whether a finger or the
    // ticker put it there — and a fling past twenty pages is never there
    // long enough to count.
    if (topVerse.page != _dwellPage) {
      _dwellPage = topVerse.page;
      _pageDwell?.cancel();
      _pageDwell = Timer(const Duration(seconds: 3), () {
        if (!mounted || topVerse.page == _lastRecordedPage) {
          return;
        }
        _lastRecordedPage = topVerse.page;
        ref.read(readingProgressProvider.notifier).recordPage(topVerse.page);
      });
    }
  }

  QuranVerse? _firstVisibleVerse() {
    // The verses run down the page in order, so "the first one below the
    // header" is found by halving, not by asking every verse in the surah
    // where it is — which was two hundred and eighty-six render-box queries on
    // every frame of a scroll through al-Baqarah.
    double? topOf(int index) {
      final renderObject =
          _verseKeys[_verses[index].key]?.currentContext?.findRenderObject();
      if (renderObject is! RenderBox) {
        return null;
      }
      return renderObject.localToGlobal(Offset.zero).dy;
    }

    var low = 0;
    var high = _verses.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      final top = topOf(middle);
      if (top == null) {
        return _firstVisibleVerseSlowly();
      }
      if (top > 140) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    return _verses.isEmpty
        ? null
        : _verses[low < _verses.length ? low : _verses.length - 1];
  }

  /// The plain walk, for the moment some verse has no box to ask yet.
  QuranVerse? _firstVisibleVerseSlowly() {
    for (final verse in _verses) {
      final key = _verseKeys[verse.key];
      final renderObject = key?.currentContext?.findRenderObject();
      if (renderObject is! RenderBox) {
        continue;
      }
      final position = renderObject.localToGlobal(Offset.zero);
      if (position.dy > 140) {
        return verse;
      }
    }
    return _verses.isEmpty ? null : _verses.last;
  }

  void _persistPosition(QuranVerse verse) {
    // Saved in Hafs numbering, like every other stored place.
    //
    // A reader who stops at Warsh 2:285 and later opens the app in Hafs is
    // brought back to the same words, not to whichever ayah happens to carry
    // that number in the other reading.
    ref
        .read(lastReadProvider.notifier)
        .update(
          surahNumber: verse.surahNumber,
          verseNumber: verse.hafsVerseNumber,
          scrollOffset:
              _scrollController.hasClients ? _scrollController.offset : 0,
        );

    // And the history, so this place is still there to come back to after
    // the next search moves "last read" somewhere else.
    _historyId = ref
        .read(readingHistoryProvider.notifier)
        .record(
          sessionId: _historyId,
          surah: verse.surahNumber,
          verse: verse.hafsVerseNumber,
          page: verse.page,
        );

    // Feed the reading log, which drives the streak and the khatmah plan.
    if (verse.page != _lastRecordedPage) {
      _lastRecordedPage = verse.page;
      ref.read(readingProgressProvider.notifier).recordPage(verse.page);
    }
  }

  /// Counts reading time a minute at a time, so closing the app mid-session
  /// never loses what was already read.
  void _startReadingClock() {
    _readingClock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) {
        return;
      }
      ref.read(readingProgressProvider.notifier).addMinutes(1);
    });
  }

  void _scrollToVerse(
    String verseKey, {
    bool select = false,
    bool follow = false,
  }) {
    final context = _verseKeys[verseKey]?.currentContext;
    // Following the voice must not move the page from under a pinch.
    if (context == null || (follow && _pinching)) {
      return;
    }

    // A verse already in the comfortable part of the screen stays where it
    // is: following the voice scrolled the page for every ayah, which on a
    // long surah is a 600 ms animation of a very large paragraph each time.
    if (follow) {
      final box = context.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        final top = box.localToGlobal(Offset.zero).dy;
        final screen = MediaQuery.sizeOf(this.context).height;
        if (top > 150 && top < screen * 0.55) {
          return;
        }
      }
    }

    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOut,
      alignment: 0.2,
    );

    if (select) {
      setState(() => _selectedKey = verseKey);
    }
  }

  void _toggleAutoScroll() {
    if (_autoScrolling) {
      _autoScrollTicker?.stop();
      setState(() => _autoScrolling = false);
      return;
    }

    _lastTick = Duration.zero;
    _autoScrollTicker ??= createTicker(_onAutoScrollTick);
    _autoScrollTicker!.start();
    setState(() => _autoScrolling = true);
  }

  /// Advance the page by the time that has passed, not by a fixed step.
  ///
  /// Two things were wrong before. It moved a constant number of pixels per
  /// frame, so the speed depended on the refresh rate and the top of the range
  /// was still a crawl. And it called jumpTo on every frame, which cancels
  /// whatever scroll the reader has started — so the page could not be moved
  /// by hand at all while it was running. Now a drag simply wins, and the
  /// scroll picks up from wherever the reader let go, at the same pace.
  void _onAutoScrollTick(Duration elapsed) {
    if (!_scrollController.hasClients) {
      return;
    }

    final delta =
        _lastTick == Duration.zero ? Duration.zero : elapsed - _lastTick;
    _lastTick = elapsed;

    // A hand on the glass outranks the timer.
    if (_userIsScrolling || _pinching) {
      return;
    }

    final position = _scrollController.position;
    final speed = ref.read(readerSettingsProvider).autoScrollSpeed;
    final next =
        position.pixels +
        _pixelsPerSecond * speed * delta.inMicroseconds / 1000000;

    if (next >= position.maxScrollExtent) {
      _scrollController.jumpTo(position.maxScrollExtent);
      _autoScrollTicker?.stop();
      setState(() => _autoScrolling = false);
      return;
    }

    _scrollController.jumpTo(next);
  }

  /// Notice when the reader takes over, and stand aside until they let go.
  bool _onScrollNotification(ScrollNotification notification) {
    _atEnd.value = notification.metrics.extentAfter < 48;
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _userIsScrolling = true;
      }
    } else if (notification is ScrollEndNotification ||
        notification is UserScrollNotification &&
            notification.direction == ScrollDirection.idle) {
      _userIsScrolling = false;
    }
    return false;
  }

  Future<void> _playFrom(QuranVerse verse) async {
    final index = _verses.indexWhere((item) => item.key == verse.key);
    if (index < 0) {
      return;
    }

    final settings = ref.read(readerSettingsProvider);

    // The page is Hafs because the chosen mushaf could not be fetched, but
    // playback resolves its voice against the chosen reading — so it would
    // recite Warsh over a Hafs page, addressed by the wrong numbers, in the
    // one path that has already admitted something went wrong. Saying so is
    // the only honest answer until the mushaf is on the device.
    if (_editionUnavailable && settings.edition != MushafEdition.hafs) {
      final message = AppLocalizations.translate(
        Localizations.localeOf(context).languageCode,
        'mushaf_unavailable',
        replacements: {'riwaya': settings.edition.nameAr},
      );
      AppToast.show(context, message, type: AppToastType.warning);
      return;
    }

    await ref
        .read(quranAudioProvider.notifier)
        .playVerses(
          _verses,
          startIndex: index,
          // The saved choice as it stands, not a per-ayah id squeezed out of
          // it. Playback resolves against the reading; collapsing the id here
          // first threw away a whole-surah recording that can be cut at the
          // ayah and handed back al-Afasy, who recites Hafs.
          reciterCode: settings.reciterCode,
        );
  }

  void _openActions(QuranVerse verse) {
    setState(() => _selectedKey = verse.key);
    AyahActionsSheet.show(
      context,
      verse: verse,
      onPlayFromHere: () => _playFrom(verse),
      onRecite: () => _startReciting(verse),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readerSettingsProvider);
    final palette = settings.paletteFor(context);
    _meanings = _wordMeanings(settings);
    // Only the verse being recited. The whole audio state changes several times
    // a second while a voice plays (buffering, position, the queue), and the
    // whole surah is one paragraph: rebuilding it for each of those made a long
    // surah hang on a mid-range phone. The toolbar watches the full state on
    // its own, below.
    final playingKey = ref.watch(
      quranAudioProvider.select((state) => state.currentKey),
    );

    // Follow the recitation: keep the verse being recited on screen.
    ref.listen<QuranAudioState>(quranAudioProvider, (previous, next) {
      final key = next.currentKey;
      if (key != null && key != previous?.currentKey) {
        _scrollToVerse(key, follow: true);
      }
    });

    // Change the reading and the page changes under you.
    //
    // The verses are read once, in `_load`, so without this the reader could
    // pick Warsh from the settings sheet two taps away and go on looking at
    // Hafs until they left the surah and came back — which reads as the
    // setting not working.
    ref.listen<MushafEdition>(
      readerSettingsProvider.select((value) => value.edition),
      (previous, next) {
        if (previous == next) {
          return;
        }
        // Whatever is reciting is reciting the reading that was just left.
        // Letting it run is the exact thing this feature exists to prevent:
        // one text on the page and another in the ear, unannounced.
        unawaited(ref.read(quranAudioProvider.notifier).stop());
        _warmedPages.clear();
        setState(() {
          _loading = true;
          _editionUnavailable = false;
        });
        unawaited(_load());
      },
    );

    ref.listen<VerseLanguage>(
      readerSettingsProvider.select((value) => value.verseLanguage),
      (previous, next) {
        if (previous == next || next != VerseLanguage.english) {
          return;
        }
        unawaited(_loadEnglish(_verses));
      },
    );

    final bookmarks = ref.watch(bookmarksProvider).value ?? const [];
    // Which Hafs verses are bookmarked, per surah. Matched against everything
    // a verse carries rather than by key, because a verse this reading merges
    // answers to two Hafs numbers and a bookmark may be on either.
    final bookmarkedVerses = <int, Set<int>>{};
    for (final item in bookmarks) {
      bookmarkedVerses
          .putIfAbsent(item.surahNumber, () => <int>{})
          .add(item.verseNumber);
    }

    // Once laid out, since which verse is at the top is asked of the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bookmarkTarget.value = _verseToBookmark();
    });

    // How much of the top of the screen the glass header covers. The text
    // scrolls under it, so the reading starts below it and the header frosts
    // in as the first lines pass behind.
    final topInset =
        MediaQuery.paddingOf(context).top + AppGlassBar.toolbarHeight;

    return PopScope(
      // Back ends the recitation first and leaves the surah second — unless
      // reciting is all this page was opened for.
      canPop: _recitation == null || widget.recite != null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) {
          _stopReciting();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemOverlay(
          dark: palette.isDark,
          ground: palette.background,
        ),
        child: Directionality(
          textDirection: context.appTextDirection,
          child: Scaffold(
            backgroundColor: palette.background,
            extendBodyBehindAppBar: true,
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(AppGlassBar.toolbarHeight),
              child: _ChromeTheme(palette: palette, child: _appBar(palette)),
            ),
            body: Stack(
              // A short surah does not fill the screen; left to its own height
              // the stack ended with the text, and the bar floated with it.
              fit: StackFit.expand,
              children: [
                if (_loading)
                  Center(
                    child: _ChromeTheme(
                      palette: palette,
                      child: const AppProgress.circular(size: 28),
                    ),
                  )
                else if (_errorKey.isNotEmpty)
                  Center(
                    child: _ChromeTheme(
                      palette: palette,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.menu_book_outlined,
                              size: 40,
                              color: palette.accent,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              context.tr(_errorKey),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 15,
                                height: 1.6,
                                color: palette.text,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            AppGlassButton(
                              label: context.tr('retry'),
                              icon: Icons.refresh_rounded,
                              style: AppButtonStyle.primary,
                              onPressed: _load,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  // Two fingers on the page resize the script, the way they do on
                  // a photograph. It was reachable only through a settings sheet,
                  // which is a long way round for the adjustment people make most.
                  ReaderZoom(
                    onChanged: _onZoom,
                    onPinching: _onPinching,
                    anchor: _zoomAnchor,
                    child:
                        settings.viewMode == ReaderViewMode.pages
                            ? _pagesView(
                              settings,
                              palette,
                              bookmarkedVerses,
                              playingKey,
                              topInset,
                            )
                            : _readingView(
                              settings,
                              palette,
                              bookmarkedVerses,
                              playingKey,
                              topInset,
                            ),
                  ),
                // The text fades out under the toolbar instead of running into it.
                if (!_loading && _errorKey.isEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 130 + MediaQuery.paddingOf(context).bottom,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              palette.background.withValues(alpha: 0),
                              palette.background.withValues(alpha: 0.92),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (!_loading && _errorKey.isEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 20 + MediaQuery.paddingOf(context).bottom,
                    child: Center(
                      child: _ChromeTheme(
                        palette: palette,
                        child:
                            _recitation != null
                                ? Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                  ),
                                  child: RecitationBar(
                                    session: _recitation!,
                                    concealed: _reciteConcealed,
                                    onConceal:
                                        (value) => setState(
                                          () => _reciteConcealed = value,
                                        ),
                                    scope: _reciteScope,
                                    onScope: _setReciteScope,
                                    onClose: _stopReciting,
                                  ),
                                )
                                : _Rise(
                                  // Five labelled buttons are wider than a 320 px phone;
                                  // shrink the capsule rather than clip it.
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.sizeOf(context).width - 24,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Consumer(
                                        builder:
                                            (context, ref, _) => _toolbar(
                                              palette,
                                              ref.watch(quranAudioProvider),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                      ),
                    ),
                  ),
                if (!_loading && _errorKey.isEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: topInset + 8,
                    child: Center(
                      child: ZoomBadge(
                        fontSize: settings.fontSize,
                        visible: _zoomBadgeUntil != null,
                      ),
                    ),
                  ),
                // Said out loud, because the alternative is a reader reciting Hafs
                // from a page they asked to be Warsh.
                if (_editionUnavailable && !_loading)
                  Positioned(
                    left: AppSpacing.md,
                    right: AppSpacing.md,
                    top: topInset + 8,
                    child: _EditionNotice(
                      palette: palette,
                      edition: settings.edition,
                    ),
                  ),
                // The listener's own page has to be alive to listen; it draws
                // nothing.
                if (_recitation case final session?)
                  Positioned(
                    left: 0,
                    bottom: 0,
                    width: 1,
                    height: 1,
                    child: IgnorePointer(
                      child: ListenableBuilder(
                        listenable: session,
                        builder: (_, _) => session.engineView,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The glass header: back, what is being read and where, and the two things
  /// a reader reaches for from here — saved places, and a menu for the rest.
  Widget _appBar(ReaderPalette palette) {
    return AppGlassBar(
      scrollUnder: true,
      leading: const AppBackButton(),
      // As one block, so that at the largest text size both lines still fit
      // the bar instead of the second one landing on the page.
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _pageTitle(),
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            ),
            Text(
              '${context.tr('juz_word')} ${_localizedNumber(_headerJuz)}'
              ' · ${_hizbLabel(_headerQuarter)}'
              ' · ${context.tr('page_word')} ${_localizedNumber(_headerPage)}',
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: palette.accent,
              ),
            ),
          ],
        ),
      ),
      actions: [
        _BookmarkButton(
          target: _bookmarkTarget,
          savedColor: palette.accent,
          onPressed: _toggleBookmark,
        ),
        AppMenuButton(
          tooltip: context.tr('more_word'),
          items: [
            AppMenuItem(
              label: context.tr('bookmarks'),
              icon: Icons.bookmarks_outlined,
              onTap: () => _openBookmarks(Navigator.of(context)),
            ),
            AppMenuItem(
              label: context.tr('my_reflections'),
              icon: Icons.edit_note_rounded,
              onTap:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const NotesPage()),
                  ),
            ),
            AppMenuItem(
              label: context.tr('hifz'),
              icon: Icons.psychology_alt_outlined,
              onTap:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const HifzPage()),
                  ),
            ),
          ],
        ),
      ],
    );
  }

  /// The pages this passage covers, in order.
  /// Every page of the Mushaf, so a swipe carries on past the last verse of
  /// the surah the way turning a page does.
  ///
  /// This used to be only the pages the open surah touches, which meant the
  /// reader hit a wall at both ends of it — no next page, no previous one.
  /// [verses] is kept for the caller's convenience; the range is the book.
  List<int> _pageRangeFor(List<QuranVerse> verses) =>
      List<int>.generate(QuranLocalService.pageCount, (index) => index + 1);

  /// One leaf, in the reading the reader chose.
  ///
  /// The page-turning view walks the whole Mushaf, not only the surah that was
  /// opened, so the verses it needs cannot all be loaded up front. It draws
  /// what is in memory; when a leaf's surahs are not there yet it draws Hafs
  /// for that one frame and fetches them, which is the only place in the app
  /// where another reading appears without being asked for — and it lasts
  /// until the fetch returns rather than for the length of a surah.
  List<QuranVerse> _versesOnPage(int page) {
    final hafs = QuranLocalService.versesOfPage(page);
    final edition = ref.read(readerSettingsProvider).edition;
    if (edition == MushafEdition.hafs || hafs.isEmpty) {
      return hafs;
    }

    final ready = MushafReader.versesLikeSync(edition, hafs);
    if (ready != null) {
      return ready;
    }

    final surahs = {for (final verse in hafs) verse.surahNumber};
    if (_warmedPages.add(page)) {
      unawaited(
        MushafReader.warmAll(surahs, edition: edition).then((_) {
          if (!mounted) {
            return;
          }
          if (MushafReader.versesLikeSync(edition, hafs) != null) {
            setState(() {});
            return;
          }
          // It did not arrive. Let the leaf be tried again later — left in
          // the set for good, one dropped connection would pin it to Hafs
          // for the session — but not now, and without a rebuild. Redrawing
          // on a failure re-enters this method, which re-arms the fetch,
          // which fails, which redraws: offline, that is a request to the
          // provider as fast as the connection can refuse one.
          Future<void>.delayed(_editionRetryDelay, () {
            _warmedPages.remove(page);
          });
        }),
      );
    }
    return hafs;
  }

  /// How long a leaf that failed to fetch waits before it may be tried again.
  static const Duration _editionRetryDelay = Duration(seconds: 20);

  /// Leaves already asked for, so a rebuild does not re-request them.
  final Set<int> _warmedPages = <int>{};

  TapGestureRecognizer _recognizerFor(QuranVerse verse) {
    return _tapRecognizers.putIfAbsent(verse.key, () {
      return TapGestureRecognizer()
        ..onTap = () {
          // The page is being recited; a stray touch must not open anything.
          if (_recitation != null) {
            return;
          }
          // One tap selects, a second tap on the same verse opens its tools.
          if (_selectedKey == verse.key) {
            _openActions(verse);
          } else {
            setState(() => _selectedKey = verse.key);
            // Tapping a verse says "this is where I am" more clearly than
            // any scroll position does.
            _persistPosition(verse);
          }
        };
    });
  }

  /// One recognizer per marked word, kept like the verses' own.
  final Map<String, TapGestureRecognizer> _wordRecognizers = {};

  /// The word whose meaning is open, tinted while it is.
  String? _openWord;

  /// What this build marks; read once in [build], since the pages of the
  /// page view are laid out after it.
  WordMeanings _meanings = WordMeanings.empty;

  /// The meanings to mark on a page of the bundled Hafs text. They are placed
  /// in that text word by word, so no other reading and no translation can
  /// carry them.
  WordMeanings _wordMeanings(ReaderSettings settings) {
    if (!settings.showWordMeanings || settings.edition != MushafEdition.hafs) {
      return WordMeanings.empty;
    }
    return ref.watch(wordMeaningsProvider).value ?? WordMeanings.empty;
  }

  TapGestureRecognizer _wordRecognizerFor(
    WordMeaning meaning,
    QuranVerse verse,
  ) {
    return _wordRecognizers.putIfAbsent(meaning.id, () {
      return TapGestureRecognizer()
        ..onTapUp =
            (details) => _openMeaning(meaning, verse, details.globalPosition);
    });
  }

  Future<void> _openMeaning(
    WordMeaning meaning,
    QuranVerse verse,
    Offset at,
  ) async {
    if (_recitation != null) {
      return;
    }
    final settings = ref.read(readerSettingsProvider);
    setState(() => _openWord = meaning.id);
    await WordMeaningBubble.show(
      context,
      meaning: meaning,
      surahName: verse.surahNameAr,
      anchor: at,
      lineHeight: settings.fontSize * settings.lineHeight,
      onTafsir: () => TafsirSheet.show(context, verse),
    );
    if (mounted) {
      setState(() => _openWord = null);
    }
  }

  /// The surah the reader is on, for the list of its meanings.
  Future<void> _openMeaningsList() async {
    final meanings = await ref.read(wordMeaningsProvider.future);
    if (!mounted || _verses.isEmpty) {
      return;
    }
    final verse = _firstVisibleVerse() ?? _verses.first;
    await WordMeaningsSheet.show(
      context,
      surahNumber: verse.surahNumber,
      meanings: meanings,
    );
  }

  /// Saheeh International for every surah on this page. A juz crosses surahs,
  /// so each one is fetched on its own and kept.
  Future<void> _loadEnglish(List<QuranVerse> verses) async {
    if (!mounted || context.isAppRtl) {
      return;
    }
    if (ref.read(readerSettingsProvider).verseLanguage !=
        VerseLanguage.english) {
      return;
    }
    final surahs = verses.map((verse) => verse.surahNumber).toSet();
    final merged = <String, String>{};
    for (final surah in surahs) {
      final ayahs = await QuranEnglishTranslation().forSurah(surah);
      for (final entry in ayahs.entries) {
        merged['$surah:${entry.key}'] = entry.value;
      }
    }
    if (!mounted || merged.isEmpty) {
      return;
    }
    setState(() => _english = merged);
  }

  /// The number of each recited verse's first word, by verse key.
  Map<String, int> _recitedWordIndex(RecitationSession? session) {
    final progress = session?.progress;
    if (progress == null) {
      return const {};
    }
    final first = <String, int>{};
    for (var i = 0; i < progress.length; i++) {
      final at = progress.keyAt(i);
      if (at.word == 1) {
        first['${at.surah}:${at.ayah}'] = i;
      }
    }
    return first;
  }

  /// Turns verses into laid-out blocks: surah banners, basmalah, and justified
  /// text with tappable ayah spans. Shared by both view modes.
  List<Widget> _verseBlocks(
    List<QuranVerse> verses,
    ReaderSettings settings,
    ReaderPalette palette,
    Map<int, Set<int>> bookmarkedVerses,
    String? playingKey, {
    bool showBanners = true,
    bool showEnglish = false,
  }) {
    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    var currentSurah = -1;
    final playingInk = palette.playingInk;
    final useEnglish = showEnglish && _english.isNotEmpty;
    final scriptFamily =
        useEnglish ? AppTheme.fontFamily : settings.font.family;
    final scriptDirection = useEnglish ? TextDirection.ltr : TextDirection.rtl;

    // Where the recited words are in the paragraph being put together.
    final recitation = useEnglish ? null : _recitation;
    final recitedFrom = _recitedWordIndex(recitation);
    var recited = <RecitationWord>[];
    var length = 0;

    void flush() {
      if (spans.isEmpty) {
        return;
      }
      final paragraph = RichText(
        textAlign: TextAlign.justify,
        textDirection: scriptDirection,
        strutStyle: StrutStyle(
          fontSize: settings.fontSize,
          height: settings.lineHeight,
          forceStrutHeight: true,
          fontFamily: scriptFamily,
        ),
        text: TextSpan(
          style: TextStyle(
            fontFamily: scriptFamily,
            fontSize: settings.fontSize,
            height: settings.lineHeight,
            color: palette.text,
          ),
          children: List<InlineSpan>.from(spans),
        ),
      );
      blocks.add(
        recitation == null || recited.isEmpty
            ? paragraph
            : RecitationLayer(
              words: recited,
              session: recitation,
              concealed: _reciteConcealed,
              anchors: _anchors,
              ink: RecitationInk(
                paper: palette.surface,
                line: palette.text.withValues(alpha: 0.16),
                heard: context.tokens.brand,
                unsure: palette.accent,
                wrong: context.tokens.danger,
              ),
              child: paragraph,
            ),
      );
      spans = <InlineSpan>[];
      recited = [];
      length = 0;
    }

    void add(Iterable<InlineSpan> more) {
      for (final span in more) {
        spans.add(span);
        // A widget in the text takes the place of one character.
        length += span is TextSpan ? (span.text?.length ?? 0) : 1;
      }
    }

    for (final verse in verses) {
      if (verse.surahNumber != currentSurah) {
        flush();
        currentSurah = verse.surahNumber;
        if (showBanners || verse.isFirstOfSurah) {
          blocks.add(_surahBanner(verse, palette, settings));
          if (verse.isFirstOfSurah &&
              verse.surahNumber != 1 &&
              verse.surahNumber != 9) {
            blocks.add(_basmalah(settings, palette));
          }
        }
      }

      // Tints under the text would show through the covers' edges.
      final isSelected = _recitation == null && _selectedKey == verse.key;
      final isPlaying = playingKey == verse.key;
      // Bookmarks are stored in Hafs numbering so they survive a change of
      // reading; matched by the page's own number, a Warsh reader's saved
      // verses would all appear on the wrong ayat.
      // Bookmarks are stored in Hafs numbering so they survive a change of
      // reading; matched by the page's own number, a Warsh reader's saved
      // verses would all appear on the wrong ayat.
      final isBookmarked =
          _recitation == null &&
          (bookmarkedVerses[verse.surahNumber]?.any(verse.coversHafs) ?? false);
      final recognizer = _recognizerFor(verse);

      add([
        WidgetSpan(
          child: SizedBox(key: _verseKeys[verse.key], width: 0, height: 0),
        ),
      ]);
      final firstWord = recitedFrom[verse.key];
      if (firstWord != null) {
        recited.addAll(
          RecitationWord.of(verse.text, offset: length, firstIndex: firstWord),
        );
      }

      final background =
          isPlaying
              ? palette.highlight
              : isSelected
              // A step softer than the playing highlight. It used to set an
              // absolute 0.5 alpha, which made a mere selection three times
              // stronger than the verse being recited.
              ? palette.highlight.withValues(alpha: palette.highlight.a * 0.8)
              : isBookmarked
              // The quietest of the three: a saved place, not where the
              // reader is now. On the light pages 0.12 outweighed a
              // selection sitting right beside it.
              ? palette.accent.withValues(alpha: palette.isDark ? 0.10 : 0.08)
              : null;

      final translated = useEnglish ? _english[verse.key] : null;
      final body = translated ?? '${verse.text} ';
      final useTajweed = settings.showTajweed && translated == null;
      final verseStyle = TextStyle(
        color: isPlaying && !useTajweed ? playingInk : palette.text,
        backgroundColor: background,
      );

      // A recited verse keeps its tajweed colours: the reader is following
      // the voice to learn those rules, so the tint alone marks the verse. Its
      // other letters stay in the page's ink, because the playing gold would
      // read as the amber of a madd. Without tajweed the whole verse is inked.
      // English is a translation, so the tajweed colours do not apply.
      //
      // The runs are the same playing or not: changing them would change the
      // shape of the text, and the whole surah would be measured again each
      // time the voice moved on.
      final List<InlineSpan> runs;
      if (useTajweed) {
        runs = TajweedText.spansFor(
          text: body.endsWith(' ') ? body : '$body ',
          baseStyle: verseStyle,
          palette: TajweedPalette.forGround(isDark: palette.isDark),
          recognizer: recognizer,
        );
      } else {
        runs = [
          TextSpan(
            text: body.endsWith(' ') ? body : '$body ',
            style: verseStyle,
            recognizer: recognizer,
          ),
        ];
      }
      add(
        translated != null
            ? runs
            : WordMarks.apply(
              spans: runs,
              verseText: verse.text,
              meanings: _meanings.of(verse.surahNumber, verse.numberInSurah),
              gold: palette.accent,
              recognizerFor: (meaning) => _wordRecognizerFor(meaning, verse),
              openId: _openWord,
            ),
      );

      if (settings.showVerseNumbers) {
        add([
          TextSpan(
            // Unconditional: the verse marker sits inside the Mushaf's own
            // script, so it stays Arabic-Indic even when the interface is in
            // English.
            text: '﴿${toArabicDigits('${verse.numberInSurah}')}﴾ ',
            style: TextStyle(color: palette.accent),
            recognizer: recognizer,
          ),
        ]);
      }

      if (verse.isSajdah) {
        add([TextSpan(text: '۩ ', style: TextStyle(color: palette.accent))]);
      }
    }

    flush();
    return blocks;
  }

  /// The sheet the text sits on: calm, one soft step off the ground, and no
  /// shadow in the dark, where a shadow is only noise.
  BoxDecoration _paperDecoration(ReaderPalette palette, {bool framed = false}) {
    return BoxDecoration(
      color: palette.surface,
      borderRadius: AppRadii.lgAll,
      border:
          framed
              ? Border.all(color: palette.accent.withValues(alpha: 0.25))
              : null,
      boxShadow:
          palette.isDark
              ? null
              : [
                BoxShadow(
                  color: palette.text.withValues(alpha: 0.06),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
    );
  }

  /// Continuous scroll.
  Widget _readingView(
    ReaderSettings settings,
    ReaderPalette palette,
    Map<int, Set<int>> bookmarkedVerses,
    String? playingKey,
    double topInset,
  ) {
    final blocks = _verseBlocks(
      _verses,
      settings,
      palette,
      bookmarkedVerses,
      playingKey,
      showEnglish:
          !context.isAppRtl && settings.verseLanguage == VerseLanguage.english,
    );

    // A short Surah never scrolls, so its end is already on screen: look once
    // the page has been laid out rather than waiting for a scroll that will
    // not come.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkAtEnd();
    });

    final nextSurah = _nextSurahNumber;
    final swipeOn = settings.swipeToNextSurah && nextSurah != null;

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: SwipeToNextGesture(
        enabled: swipeOn,
        atEnd: _atEnd,
        progress: _swipePull,
        onCommit: _goToNextSurah,
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(
            settings.horizontalPadding,
            topInset + 12,
            settings.horizontalPadding,
            150,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: _paperDecoration(palette),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...blocks,
                    const SizedBox(height: 24),
                    _nextSurahButton(palette),
                  ],
                ),
              ),
              if (swipeOn)
                Center(
                  child: SwipeNextHint(
                    atEnd: _atEnd,
                    progress: _swipePull,
                    nextName: QuranLocalService.surahInfo(nextSurah).nameAr,
                    palette: palette,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The Surah after this one, when this page is a whole Surah that has one.
  int? get _nextSurahNumber {
    final current = widget.surahNumber;
    if (current == null || current >= QuranLocalService.surahCount) {
      return null;
    }
    return current + 1;
  }

  void _goToNextSurah() {
    final next = _nextSurahNumber;
    // A sideways pull that turned into a pinch is not a request to leave.
    if (next == null || _pinching) {
      _swipePull.value = 0;
      return;
    }
    Navigator.of(context).pushReplacement(
      slideInRoute<void>(
        context,
        // The same sitting, carried on: see the next-Surah button.
        (_) => SurahReaderPage(surahNumber: next, historyId: _historyId),
      ),
    );
  }

  /// Page by page, the way a printed Mushaf is read.
  Widget _pagesView(
    ReaderSettings settings,
    ReaderPalette palette,
    Map<int, Set<int>> bookmarkedVerses,
    String? playingKey,
    double topInset,
  ) {
    if (_pages.isEmpty) {
      return const SizedBox.shrink();
    }

    if (_pageController == null) {
      final initial = _pages.indexOf(_headerPage).clamp(0, _pages.length - 1);
      _pageController = PageController(initialPage: initial);
      _onLastPage.value = initial == _pages.length - 1;
    }

    final nextSurah = _nextSurahNumber;
    final swipeOn = settings.swipeToNextSurah && nextSurah != null;
    final lastPage = _pages.length - 1;

    // Arabic runs right to left, so the first page sits on the right and the
    // next one is reached by a swipe to the right, like turning a Mushaf. In
    // an Arabic app the page view is already laid out that way by the text
    // direction, and reversing it on top of that turned every swipe the wrong
    // way round: the pages went back, and the end of al-Baqarah led nowhere.
    // It is only reversed where the app reads left to right but the verses
    // do not.
    final versesRtl =
        context.isAppRtl || settings.verseLanguage != VerseLanguage.english;
    final layoutRtl = Directionality.of(context) == TextDirection.rtl;

    return OverscrollToNextSurah(
      enabled: swipeOn,
      atEnd: _onLastPage,
      progress: _swipePull,
      onCommit: _goToNextSurah,
      child: PageView.builder(
        controller: _pageController,
        reverse: versesRtl != layoutRtl,
        itemCount: _pages.length,
        onPageChanged: (index) {
          _onLastPage.value = index == lastPage;
          _onPageChanged(index);
        },
        itemBuilder: (context, index) {
          final page = _pages[index];
          final verses = _versesOnPage(page);
          final blocks = _verseBlocks(
            verses,
            settings,
            palette,
            bookmarkedVerses,
            playingKey,
            showEnglish:
                !context.isAppRtl &&
                settings.verseLanguage == VerseLanguage.english,
          );

          return SingleChildScrollView(
            controller: _leafControllers.putIfAbsent(
              page,
              () => ZoomScrollController(_zoomAnchor),
            ),
            padding: EdgeInsets.fromLTRB(
              settings.horizontalPadding,
              topInset + 8,
              settings.horizontalPadding,
              150,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: _paperDecoration(palette, framed: true),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...blocks,
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          '${context.tr('page_word')} ${_localizedNumber(page)}',
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // The last page says where it leads, and shows the pull.
                if (swipeOn && index == lastPage)
                  Center(
                    child: SwipeNextHint(
                      atEnd: _onLastPage,
                      progress: _swipePull,
                      nextName: QuranLocalService.surahInfo(nextSurah).nameAr,
                      palette: palette,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Page mode has no scroll listener, so the header and the log update here.
  void _onPageChanged(int index) {
    final page = _pages[index];
    final verses = _versesOnPage(page);
    if (verses.isEmpty) {
      return;
    }

    final first = verses.first;
    setState(() {
      _headerJuz = first.juz;
      _headerPage = first.page;
      _headerQuarter = first.hizbQuarter;
      _headerSurahName = first.surahNameAr;
    });

    _persistPosition(first);
  }

  /// The head of a surah: a Mushaf-style title in the page's colours, or — with
  /// the title style off — the plain arch it used to be.
  Widget _surahBanner(
    QuranVerse verse,
    ReaderPalette palette,
    ReaderSettings settings,
  ) {
    final surah = QuranLocalService.surahInfo(verse.surahNumber);

    final shape = MushafTitleShape.resolve(settings.titleStyle, settings.theme);
    if (shape != null) {
      // The surah's title, drawn in the page's own Mushaf-style shape and
      // colours: it changes with the page colour as well as with the choice in
      // the settings.
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: SurahTitle(
          shape: shape,
          palette: palette.ornament,
          name: verse.surahNameAr,
          subtitle:
              '${_localizedNumber(surah.versesCount)} '
              '${context.tr('verses')}',
          nameStyle: TextStyle(
            fontFamily: AppTheme.displayFontFamily,
            fontSize: 21,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
          subtitleStyle: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 11,
            color: palette.accent,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: SizedBox(
        height: 96,
        width: double.infinity,
        child: CustomPaint(
          painter: _SurahHeaderPainter(color: palette.accent),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                verse.surahNameAr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 22,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              Text(
                '${_localizedNumber(surah.versesCount)} '
                '${context.tr('verses')}',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11.5,
                  color: palette.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _basmalah(ReaderSettings settings, ReaderPalette palette) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20, top: 4),
      child: Text(
        'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: settings.font.family,
          fontSize: settings.fontSize * 0.9,
          color: palette.text,
        ),
      ),
    );
  }

  Widget _nextSurahButton(ReaderPalette palette) {
    final currentSurah = widget.surahNumber;
    if (currentSurah == null || currentSurah >= QuranLocalService.surahCount) {
      return const SizedBox.shrink();
    }

    return Center(
      // Flat, not refractive: it lives in the scrolling page.
      child: lg.InheritedGlassSurfaceStyle(
        surfaceStyle: lg.GlassSurfaceStyle.solid,
        child: AppGlassButton(
          style: AppButtonStyle.primary,
          icon: Icons.arrow_forward_ios_rounded,
          label: context.tr('next_surah'),
          // The same sitting, carried on: a khatmah read surah by surah is one
          // line in the history, and the pinned wird has to cross from
          // al-Baqarah into Al Imran with the reader.
          onPressed: _goToNextSurah,
        ),
      ),
    );
  }

  /// Step through the reading surfaces: paper, sepia, night, and back.
  ///
  /// A cycle rather than a menu. There are four, they are easy to tell apart
  /// on sight, and tapping until it looks right is faster than reading a list
  /// of names for colours.
  void _cycleReaderTheme() {
    const order = ReaderTheme.values;
    final current = ref.read(readerSettingsProvider).theme;
    final next = order[(order.indexOf(current) + 1) % order.length];
    ref.read(readerSettingsProvider.notifier).setTheme(next);
  }

  /// Step the script up, and wrap back to the smallest at the top.
  ///
  /// The pinch is the fine control; this is the one for a reader who does not
  /// know the pinch is there, or has one hand on a bus rail.
  void _stepFontSize() {
    const steps = [22.0, 26.0, 30.0, 34.0, 40.0, 46.0];
    final current = ref.read(readerSettingsProvider).fontSize;
    final next = steps.firstWhere(
      (size) => size > current + 0.5,
      orElse: () => steps.first,
    );
    ref.read(readerSettingsProvider.notifier).setFontSize(next);
    _onZoom(next);
  }

  /// The verse markers a pinch can hold on to: in page view, only those of
  /// the leaf being looked at.
  Iterable<GlobalKey> _markersOnScreen() {
    final pages = _pageController;
    final verses =
        ref.read(readerSettingsProvider).viewMode == ReaderViewMode.pages &&
                pages != null &&
                pages.hasClients
            ? _versesOnPage(_pages[pages.page!.round()])
            : _verses;
    return verses.map((verse) => _verseKeys[verse.key]).nonNulls;
  }

  void _onPinching(bool pinching) {
    _pinching = pinching;
    if (pinching) {
      _swipePull.value = 0;
    } else if (mounted &&
        ref.read(readerSettingsProvider).viewMode ==
            ReaderViewMode.continuous) {
      // The reflow moved the text without a scroll to report it.
      _onScroll();
    }
  }

  /// Show the size for a moment after a pinch, then let it fade.
  void _onZoom(double size) {
    final until = DateTime.now().add(const Duration(milliseconds: 900));
    setState(() => _zoomBadgeUntil = until);

    Future.delayed(const Duration(milliseconds: 950), () {
      if (!mounted) {
        return;
      }
      // Only the last pinch clears it: an earlier one whose timer fires while
      // the fingers are still moving would blink the badge off mid-gesture.
      if (_zoomBadgeUntil == until) {
        setState(() => _zoomBadgeUntil = null);
      }
    });
  }

  Widget _toolbar(ReaderPalette palette, QuranAudioState audio) {
    // A Builder, so the tokens and the glass tint are read from *inside* the
    // chrome theme (the page's own brightness), not from the page State above
    // it — otherwise a night page on a light app gets a pale capsule with pale
    // labels on it.
    return Builder(builder: (context) => _toolbarBody(context, palette, audio));
  }

  Widget _toolbarBody(
    BuildContext context,
    ReaderPalette palette,
    QuranAudioState audio,
  ) {
    final tokens = context.tokens;
    final glass = AppGlass.of(context);

    return lg.GlassContainer.card(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      shape: const lg.LiquidRoundedSuperellipse(borderRadius: 34),
      surfaceStyle:
          glass.isSolid
              ? lg.GlassSurfaceStyle.solid
              : lg.GlassSurfaceStyle.glass,
      color: glass.isSolid ? tokens.surfaceRaised : null,
      settings: glass.isSolid ? null : AppGlass.denseSettingsOf(context),
      // Eight bare glyphs in a row, every one of them explained by a tooltip
      // — and a tooltip on a phone needs a long press that nobody performs.
      // Five named buttons instead: the four adjustments and actions people
      // reach for while reading, and one honest "more" holding the rest. A
      // walkthrough once a month does not substitute for a word that is
      // always there.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ReaderQuickButton(
            label: context.tr('reader_paper'),
            icon: Icons.contrast_rounded,
            onTap: _cycleReaderTheme,
          ),
          _ReaderQuickButton(
            label: context.tr('show_tajweed'),
            icon: Icons.palette_outlined,
            active: ref.watch(readerSettingsProvider).showTajweed,
            onTap:
                () => ref
                    .read(readerSettingsProvider.notifier)
                    .setShowTajweed(
                      !ref.read(readerSettingsProvider).showTajweed,
                    ),
          ),
          _ReaderQuickButton(
            label: context.tr('text_size'),
            icon: Icons.format_size_rounded,
            onTap: _stepFontSize,
          ),
          _ReaderQuickButton(
            label: context.tr('listen'),
            icon:
                audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            active: audio.playing,
            busy: audio.loading,
            onTap: () {
              // Resume only what was paused in these verses. A queue that
              // ended, or one left over from another surah, is not what the
              // reader is asking to hear.
              final player = ref.read(quranAudioProvider.notifier);
              final pausedHere =
                  audio.hasQueue &&
                  !player.finished &&
                  _verses.any((verse) => verse.key == audio.currentKey);
              if (audio.playing || pausedHere) {
                player.toggle();
                return;
              }
              final start = _verses.firstWhere(
                (verse) => verse.key == _selectedKey,
                orElse: () => _verses.first,
              );
              _playFrom(start);
            },
          ),
          _ReaderQuickButton(
            label: context.tr('recite_short'),
            icon: Icons.mic_none_rounded,
            onTap:
                () => _startReciting(
                  _verses.firstWhere(
                    (verse) => verse.key == _selectedKey,
                    orElse: () => _firstVisibleVerse() ?? _verses.first,
                  ),
                ),
          ),
          lg.GlassMenu(
            menuWidth: 232,
            autoAdjustToScreen: true,
            menuPadding: const EdgeInsets.all(AppSpacing.md),
            // Glass, as before. Only the labels are set here: the menu opens in
            // the app's overlay, outside the chrome theme the toolbar is dressed
            // in, so the glass's own default labels followed the *app's*
            // brightness — white on a dark app over a pale Mushaf page, which
            // could not be read. `tokens` here are the page's, so the labels
            // are dark over a light page and light over a dark one.
            settings: glass.isSolid ? null : AppGlass.denseSettingsOf(context),
            opaqueColor: glass.isSolid ? tokens.surfaceRaised : null,
            menuSemanticLabel: context.tr('more_word'),
            items: [
              lg.GlassMenuItem(
                icon: Icon(Icons.bookmark_add_outlined, color: tokens.ink),
                title: context.tr('add_bookmark'),
                titleStyle: _menuTitleStyle(tokens),
                onTap: () {
                  final verse = _verses.firstWhere(
                    (item) => item.key == _selectedKey,
                    orElse: () => _firstVisibleVerse() ?? _verses.first,
                  );
                  _openActions(verse);
                },
              ),
              lg.GlassMenuItem(
                icon: Icon(Icons.auto_stories_outlined, color: tokens.ink),
                title: context.tr('word_meanings_surah'),
                titleStyle: _menuTitleStyle(tokens),
                onTap: _openMeaningsList,
              ),
              lg.GlassMenuItem(
                icon: Icon(Icons.graphic_eq_rounded, color: tokens.ink),
                title: context.tr('player'),
                titleStyle: _menuTitleStyle(tokens),
                onTap: () => PlayerSheet.show(this.context, _verses),
              ),
              lg.GlassMenuItem(
                icon: Icon(
                  _autoScrolling
                      ? Icons.pause_circle_outline_rounded
                      : Icons.swipe_vertical_rounded,
                  color: tokens.ink,
                ),
                title: context.tr(
                  _autoScrolling ? 'stop_scroll' : 'auto_scroll',
                ),
                titleStyle: _menuTitleStyle(tokens),
                isSelected: _autoScrolling,
                onTap: _toggleAutoScroll,
              ),
              lg.GlassMenuItem(
                icon: Icon(Icons.tune_rounded, color: tokens.ink),
                title: context.tr('reader_settings'),
                titleStyle: _menuTitleStyle(tokens),
                onTap: () => ReaderSettingsSheet.show(this.context),
              ),
            ],
            triggerBuilder:
                (context, toggle) => _ReaderQuickButton(
                  label: context.tr('more_word'),
                  icon: Icons.more_horiz_rounded,
                  active:
                      _autoScrolling ||
                      audio.isRepeatingRange ||
                      audio.hasSleepTimer,
                  onTap: toggle,
                ),
          ),
        ],
      ),
    );
  }

  TextStyle _menuTitleStyle(AppTokens tokens) =>
      TextStyle(fontSize: 17, fontWeight: FontWeight.w400, color: tokens.ink);

  /// What this reading session is: a surah, a juz, a hizb, or a page.
  String _pageTitle() {
    if (widget.juzNumber != null) {
      return '${context.tr('juz_word')} ${_localizedNumber(widget.juzNumber!)}';
    }
    if (widget.hizbNumber != null) {
      return '${context.tr('hizb_label')} '
          '${_localizedNumber(widget.hizbNumber!)}';
    }
    if (widget.pageNumber != null) {
      return '${context.tr('page_word')} '
          '${_localizedNumber(widget.pageNumber!)}';
    }
    return '${context.tr('surah_word')} $_headerSurahName';
  }

  /// `الحزب ٣` / `ربع الحزب ٣` … for the running header.
  String _hizbLabel(int quarter) {
    final hizb = ((quarter - 1) ~/ 4) + 1;
    final position = (quarter - 1) % 4;
    final label = switch (position) {
      1 => context.tr('quarter_hizb_label'),
      2 => context.tr('half_hizb_label'),
      3 => context.tr('three_quarters_hizb_label'),
      _ => context.tr('hizb_label'),
    };
    return '$label ${_localizedNumber(hizb)}';
  }

  String _localizedNumber(int value) => localizeDigits(context, '$value');
}

/// The header's one-press bookmark, showing whether [target] is saved.
class _BookmarkButton extends StatelessWidget {
  const _BookmarkButton({
    required this.target,
    required this.savedColor,
    required this.onPressed,
  });

  final ValueListenable<QuranVerse?> target;
  final Color savedColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<QuranVerse?>(
      valueListenable: target,
      builder:
          (context, verse, _) => Consumer(
            builder: (context, ref, _) {
              final saved =
                  verse != null &&
                  ref.watch(
                    bookmarksProvider.select(
                      (items) =>
                          items.value?.any(
                            (item) =>
                                item.surahNumber == verse.surahNumber &&
                                verse.coversHafs(item.verseNumber),
                          ) ??
                          false,
                    ),
                  );
              return AppIconButton(
                tooltip: context.tr(
                  saved ? 'reader_bookmark_remove' : 'reader_bookmark_save',
                ),
                icon:
                    saved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                color: saved ? savedColor : null,
                onPressed: onPressed,
              );
            },
          ),
    );
  }
}

/// Bookmark colour used by both the reader and the bookmarks list.
Color bookmarkTagColor(BookmarkTag tag, ColorScheme scheme) {
  switch (tag) {
    case BookmarkTag.favorite:
      return scheme.primary;
    case BookmarkTag.memorize:
      return scheme.secondary;
    case BookmarkTag.reflect:
      return scheme.tertiary;
    case BookmarkTag.review:
      return scheme.error;
  }
}

/// The ornament behind a surah's name: a pointed arch with a thin rule running
/// out to each side, the way a printed Mushaf marks the head of a chapter.
class _SurahHeaderPainter extends CustomPainter {
  const _SurahHeaderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Rect.fromLTWH(
      size.width * 0.16,
      2,
      size.width * 0.68,
      size.height - 4,
    );
    final arch = IslamicOrnaments.archPath(frame, pointPixels: 34);

    canvas
      ..drawPath(arch, Paint()..color = color.withValues(alpha: 0.07))
      ..drawPath(
        arch,
        Paint()
          ..color = color.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );

    final rule =
        Paint()
          ..color = color.withValues(alpha: 0.35)
          ..strokeWidth = 1;
    final middle = size.height / 2;
    canvas
      ..drawLine(Offset(0, middle), Offset(frame.left - 12, middle), rule)
      ..drawLine(
        Offset(frame.right + 12, middle),
        Offset(size.width, middle),
        rule,
      )
      ..drawCircle(Offset(frame.left - 20, middle), 2.5, Paint()..color = color)
      ..drawCircle(
        Offset(frame.right + 20, middle),
        2.5,
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(covariant _SurahHeaderPainter old) => old.color != color;
}

/// "This surah of the Warsh mushaf is not on the device yet."
///
/// The reading the reader chose could not be loaded, so Hafs is on screen.
/// That has to be stated. A page of one reading under the heading of another
/// is the failure this whole change is about, and it is invisible to anyone
/// who does not already know the text by heart.
class _EditionNotice extends StatelessWidget {
  const _EditionNotice({required this.palette, required this.edition});

  final ReaderPalette palette;
  final MushafEdition edition;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: palette.accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: palette.accent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              AppLocalizations.translate(
                Localizations.localeOf(context).languageCode,
                'mushaf_unavailable',
                replacements: {'riwaya': edition.nameAr},
              ),
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                color: palette.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gives the reader's chrome — the glass header and the floating toolbar — the
/// brightness of the page it floats over.
///
/// The reading surface has its own paper, sepia and night, independent of the
/// app's theme. Glass tinted for a light app over a night page (or the reverse)
/// reads as a pale slab on black, so the chrome borrows the page's brightness;
/// the sheets it opens keep the app's own.
class _ChromeTheme extends StatelessWidget {
  const _ChromeTheme({required this.palette, required this.child});

  final ReaderPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ambient = context.tokens;
    if (ambient.isDark == palette.isDark) {
      return child;
    }
    final tokens = palette.isDark ? AppTokens.dark : AppTokens.light;
    return Theme(
      data: theme.copyWith(
        brightness: palette.isDark ? Brightness.dark : Brightness.light,
        appBarTheme: theme.appBarTheme.copyWith(
          systemOverlayStyle: AppTheme.systemOverlay(
            dark: palette.isDark,
            ground: palette.background,
          ),
        ),
        colorScheme: tokens.toColorScheme(),
        extensions: [tokens],
      ),
      child: child,
    );
  }
}

/// Lifts its child a few pixels into place the first time it appears.
class _Rise extends StatelessWidget {
  const _Rise({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) || isRunningFlutterTest) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.slow,
      curve: AppMotion.enter,
      child: child,
      builder:
          (context, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * 18),
              child: child,
            ),
          ),
    );
  }
}

/// One control on the reader's bar: a glyph with its name under it.
///
/// A plain [IconButton] cannot show that a setting is on, and two of these
/// are toggles. The tinted ground is what says so. It sits inside the glass
/// capsule, so it is flat itself — glass in glass double-refracts.
class _ReaderQuickButton extends StatelessWidget {
  const _ReaderQuickButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  /// Shows a spinner where the glyph goes, without losing the name.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tint = active ? tokens.brand : tokens.ink;

    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: ExcludeSemantics(
        child: InkResponse(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          radius: 30,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.enter,
            constraints: const BoxConstraints(minWidth: 58, minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            decoration: BoxDecoration(
              color:
                  active
                      ? tokens.brand.withValues(
                        alpha: tokens.isDark ? 0.28 : 0.14,
                      )
                      : Colors.transparent,
              borderRadius: AppRadii.mdAll,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(
                    child:
                        busy
                            ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(tint),
                              ),
                            )
                            : Icon(icon, size: 22, color: tint),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: tint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
