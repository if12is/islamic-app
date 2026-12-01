import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassSurfaceStyle, InheritedGlassSurfaceStyle;

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../quran/data/services/mushaf_reader.dart';
import '../../../quran/presentation/providers/quran_audio_provider.dart';
import '../../../quran/presentation/providers/reader_settings_provider.dart';
import '../../domain/ruqyah_passages.dart';
import '../widgets/azkar_motion.dart';

/// The ruqyah, read straight through without stopping.
///
/// The point of this screen is that it does not need touching once it starts:
/// someone reading over a sick person, or over themselves at night, should not
/// have to tap between surahs. So it is one queue, with a repeat count and a
/// verse that lights as it is recited.
class RuqyahPage extends ConsumerStatefulWidget {
  const RuqyahPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const RuqyahPage()));
  }

  @override
  ConsumerState<RuqyahPage> createState() => _RuqyahPageState();
}

class _RuqyahPageState extends ConsumerState<RuqyahPage> {
  static const List<int> _repeatChoices = [1, 3, 7, 0];

  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _verseKeys = {};

  /// Reading the longer set as well as the narrated one.
  bool _includeChosen = false;
  int _repeat = 3;
  String? _lastFollowed;

  @override
  void initState() {
    super.initState();
    _warm();
  }

  /// Fetch the passages in the chosen reading before they are recited.
  ///
  /// The ruqyah is read aloud from this screen while the recitation plays, so
  /// Hafs on the page with a Warsh voice in the ear is worse here than
  /// anywhere else — and its passages include al-Baqarah 285-286, exactly
  /// where the two readings stop counting alike.
  Future<void> _warm() async {
    await MushafReader.warmAll({
      for (final passage in RuqyahPassages.all) passage.surahNumber,
    });
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<RuqyahPassage> get _passages =>
      _includeChosen ? RuqyahPassages.all : RuqyahPassages.narrated;

  Future<void> _start() async {
    final verses = RuqyahPassages.versesOf(_passages);
    final code = ref.read(readerSettingsProvider).reciterCode;

    await ref
        .read(quranAudioProvider.notifier)
        .playRange(
          verses,
          fromIndex: 0,
          toIndex: verses.length - 1,
          repeatCount: _repeat,
          reciterCode: code,
        );
  }

  /// Bring the verse being recited into view, once per verse.
  void _follow(String? key) {
    if (key == null || key == _lastFollowed) {
      return;
    }
    _lastFollowed = key;

    final target = _verseKeys[key]?.currentContext;
    if (target == null) {
      return;
    }
    Scrollable.ensureVisible(
      target,
      duration: AppMotion.slow,
      curve: AppMotion.enter,
      alignment: 0.3,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final audio = ref.watch(quranAudioProvider);
    final controller = ref.read(quranAudioProvider.notifier);
    final settings = ref.watch(readerSettingsProvider);

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _follow(audio.currentKey),
    );

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return AppScaffold(
      title: 'ruqyah',
      showBack: true,
      body: Stack(
        children: [
          ListView(
            controller: _scroll,
            // Room under the list for the floating controls.
            padding: AppScaffold.scrollPaddingOf(
              context,
            ).copyWith(bottom: 190 + bottomInset),
            children: [
              StaggerIn(index: 0, child: _intro(tokens)),
              const SizedBox(height: AppSpacing.lg),
              for (var i = 0; i < _passages.length; i++) ...[
                StaggerIn(
                  index: i + 1,
                  child: _passageCard(_passages[i], tokens, audio, settings),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ],
          ),
          PositionedDirectional(
            start: AppSpacing.page,
            end: AppSpacing.page,
            bottom: bottomInset + AppSpacing.md,
            child: _controls(tokens, audio, controller),
          ),
        ],
      ),
    );
  }

  Widget _intro(AppTokens tokens) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppIconTile(
                      Icons.shield_outlined,
                      role: AppIconRole.card,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        context.tr('ruqyah'),
                        style: AppTextStyles.display(
                          context,
                          fontSize: 18,
                          color: tokens.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  context.tr('ruqyah_note'),
                  style: AppTextStyles.caption(context, color: tokens.inkMuted),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            indent: AppSpacing.lg,
            endIndent: AppSpacing.lg,
            color: tokens.line.withValues(alpha: 0.6),
          ),
          AppSwitchTile(
            title: context.tr('ruqyah_include_chosen'),
            subtitle: context.tr('ruqyah_include_chosen_desc'),
            value: _includeChosen,
            onChanged: (value) => setState(() => _includeChosen = value),
          ),
        ],
      ),
    );
  }

  Widget _passageCard(
    RuqyahPassage passage,
    AppTokens tokens,
    QuranAudioState audio,
    ReaderSettings settings,
  ) {
    final verses = passage.verses;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  passage.titleAr,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 15,
                    color: tokens.brand,
                  ),
                ),
              ),
              // Say which footing each passage stands on, in the list, not in
              // a note at the bottom nobody scrolls to.
              _basisChip(passage.basis, tokens),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (final verse in verses)
            Padding(
              key: _verseKeys.putIfAbsent(verse.key, GlobalKey.new),
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AnimatedContainer(
                duration: AppMotion.base,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color:
                      audio.currentKey == verse.key
                          ? tokens.gold.withValues(alpha: 0.16)
                          : Colors.transparent,
                  borderRadius: AppRadii.smAll,
                ),
                child: Text(
                  '${verse.text} ﴿${toArabicDigits('${verse.numberInSurah}')}﴾',
                  textAlign: TextAlign.justify,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: settings.font.family,
                    fontSize: settings.fontSize * 0.72,
                    height: settings.lineHeight,
                    color: tokens.ink,
                  ),
                ),
              ),
            ),
          if (passage.noteAr.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              passage.noteAr,
              textDirection: TextDirection.rtl,
              style: AppTextStyles.caption(context, color: tokens.inkFaint),
            ),
          ],
        ],
      ),
    );
  }

  Widget _basisChip(RuqyahBasis basis, AppTokens tokens) {
    final narrated = basis == RuqyahBasis.narrated;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: (narrated ? tokens.brand : tokens.gold).withValues(alpha: 0.14),
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        context.tr(narrated ? 'ruqyah_narrated' : 'ruqyah_chosen'),
        style: AppTextStyles.caption(
          context,
          color: narrated ? tokens.brand : tokens.goldInk,
          fontSize: 11.5,
        ),
      ),
    );
  }

  Widget _controls(
    AppTokens tokens,
    QuranAudioState audio,
    QuranAudioController controller,
  ) {
    final playing = audio.playing;

    // A floating glass bar. What sits in it is flat (it inherits the solid
    // surface), so there is glass in exactly one place.
    return GlassContainer(
      borderRadius: AppRadii.lg,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: InheritedGlassSurfaceStyle(
        surfaceStyle: GlassSurfaceStyle.solid,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  context.tr('ruqyah_repeat'),
                  style: AppTextStyles.caption(
                    context,
                    color: tokens.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: PillSelector<int>(
                    compact: true,
                    value: _repeat,
                    onChanged: (value) => setState(() => _repeat = value),
                    options: [
                      for (final count in _repeatChoices)
                        PillOption(
                          value: count,
                          label:
                              count == 0
                                  ? context.tr('repeat_endless')
                                  : '${localizeDigits(context, '$count')}×',
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppGlassButton(
                    expand: true,
                    style: AppButtonStyle.primary,
                    icon:
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                    label: context.tr(playing ? 'pause' : 'ruqyah_start'),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      if (audio.hasQueue) {
                        controller.toggle();
                      } else {
                        _start();
                      }
                    },
                  ),
                ),
                if (audio.hasQueue) ...[
                  const SizedBox(width: AppSpacing.sm),
                  AppIconButton(
                    tooltip: context.tr('stop'),
                    onPressed: controller.stop,
                    icon: Icons.stop_rounded,
                    flat: true,
                  ),
                ],
              ],
            ),
            if (audio.isRepeatingRange)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  '${localizeDigits(context, '${audio.repeatsDone}')}/'
                  '${localizeDigits(context, '${audio.repeatTarget}')}',
                  style: AppTextStyles.caption(context, color: tokens.goldInk),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
