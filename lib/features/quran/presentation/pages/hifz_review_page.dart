import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../data/services/mushaf_reader.dart';
import '../../data/services/quran_local_service.dart';
import '../../domain/entities/hifz_item.dart';
import '../providers/hifz_provider.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/reader_settings_provider.dart';
import '../widgets/hifz_grade_tile.dart';
import '../widgets/hifz_progress_ring.dart';
import '../widgets/hifz_verse_view.dart';
import '../controllers/recitation_session.dart';
import 'surah_reader_page.dart';

/// Works through the passages due today, one at a time.
///
/// The text starts hidden; you recall it, reveal what you missed, then grade
/// yourself. The grade decides when the passage comes back.
class HifzReviewPage extends ConsumerStatefulWidget {
  const HifzReviewPage({super.key, required this.items});

  final List<HifzItem> items;

  @override
  ConsumerState<HifzReviewPage> createState() => _HifzReviewPageState();
}

class _HifzReviewPageState extends ConsumerState<HifzReviewPage> {
  int _index = 0;
  HifzMask _mask = HifzMask.firstLetters;

  /// The grades given so far, for the closing tally.
  final List<HifzGrade> _given = [];
  bool _finished = false;

  HifzItem get _current => widget.items[_index];

  bool get _isLast => _index >= widget.items.length - 1;

  @override
  void initState() {
    super.initState();
    _warm();
  }

  /// Fetch the passage in the chosen reading, then redraw.
  ///
  /// Memorising is the one place where reciting from the wrong text is worst:
  /// it is not a moment's confusion but something learnt by heart wrong.
  Future<void> _warm() async {
    await MushafReader.warm(_current.surahNumber);
    if (mounted) {
      setState(() {});
    }
  }

  List<QuranVerse> get _verses => MushafReader.rangeOf(
    _current.surahNumber,
    _current.fromAyah,
    _current.toAyah,
  );

  Future<void> _grade(HifzGrade grade) async {
    await ref.read(hifzProvider.notifier).grade(_current, grade);

    if (!mounted) {
      return;
    }
    _given.add(grade);
    if (_isLast) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _mask = HifzMask.firstLetters;
    });
    // The next passage can be in a different surah, which may not be fetched.
    await _warm();
  }

  Future<void> _listen() async {
    final settings = ref.read(readerSettingsProvider);
    await ref
        .read(quranAudioProvider.notifier)
        .playRange(
          _verses,
          fromIndex: 0,
          toIndex: _verses.length - 1,
          repeatCount: 3,
          reciterCode: settings.reciterCode,
        );
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) {
      return _finishedView(context);
    }
    final tokens = context.tokens;
    final surah = QuranLocalService.surahInfo(_current.surahNumber);
    final total = widget.items.length;

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        '${context.tr('hifz_review')} '
        '${localizeDigits(context, '${_index + 1}/$total')}',
        style: AppTextStyles.display(context, fontSize: 17),
      ),
      actions: [
        AppIconButton(
          tooltip: context.tr('listen'),
          icon: Icons.headphones_rounded,
          onPressed: _listen,
        ),
        AppIconButton(
          tooltip: context.tr('recite_title'),
          icon: Icons.mic_none_rounded,
          onPressed:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder:
                      (_) => SurahReaderPage(
                        surahNumber: _current.surahNumber,
                        initialVerse: _current.fromAyah,
                        recite: RecitationPassage(
                          _current.surahNumber,
                          _current.fromAyah,
                          _current.toAyah,
                        ),
                      ),
                ),
              ),
        ),
      ],
      body: Builder(
        builder: (context) {
          return ListView(
            padding: AppScaffold.scrollPaddingOf(context),
            children: [
              _stepper(tokens, total),
              const SizedBox(height: AppSpacing.lg),
              AnimatedSwitcher(
                duration: AppMotion.slow,
                switchInCurve: AppMotion.enter,
                switchOutCurve: AppMotion.exit,
                transitionBuilder:
                    (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(context.isAppRtl ? -0.08 : 0.08, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                child: Column(
                  key: ValueKey(_index),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${context.tr('surah_word')} ${surah.nameAr}',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.display(context, fontSize: 22),
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tokens.gold.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          child: Text(
                            localizeDigits(
                              context,
                              '${_current.fromAyah} – ${_current.toAyah}',
                            ),
                            style: AppTextStyles.caption(
                              context,
                              fontSize: 12.5,
                              color: tokens.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Center(
                      child: PillSelector<HifzMask>(
                        compact: true,
                        scrollable: false,
                        value: _mask,
                        onChanged: (value) => setState(() => _mask = value),
                        options: [
                          PillOption(
                            value: HifzMask.hidden,
                            label: context.tr('hifz_mask_hidden'),
                          ),
                          PillOption(
                            value: HifzMask.firstLetters,
                            label: context.tr('hifz_mask_letters'),
                          ),
                          PillOption(
                            value: HifzMask.none,
                            label: context.tr('hifz_mask_none'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      context.tr('hifz_tap_word'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption(context, fontSize: 12),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.lg,
                      ),
                      child: HifzVerseView(verses: _verses, mask: _mask),
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: AppMotion.base,
                curve: AppMotion.enter,
                alignment: Alignment.topCenter,
                child:
                    _mask == HifzMask.none
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: Center(
                            child: AppGlassButton(
                              label: context.tr('hifz_x_reveal'),
                              icon: Icons.visibility_rounded,
                              onPressed:
                                  () => setState(() => _mask = HifzMask.none),
                            ),
                          ),
                        ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                context.tr('hifz_how_was_it'),
                textAlign: TextAlign.center,
                style: AppTextStyles.body(context, fontSize: 15),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: HifzGradeTile(
                      label: context.tr('hifz_grade_again'),
                      caption: _after(context, HifzGrade.again),
                      color: tokens.danger,
                      icon: Icons.replay_rounded,
                      onTap: () => _grade(HifzGrade.again),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: HifzGradeTile(
                      label: context.tr('hifz_grade_good'),
                      caption: _after(context, HifzGrade.good),
                      color: tokens.brand,
                      icon: Icons.check_rounded,
                      onTap: () => _grade(HifzGrade.good),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: HifzGradeTile(
                      label: context.tr('hifz_grade_easy'),
                      caption: _after(context, HifzGrade.easy),
                      color: tokens.goldInk,
                      icon: Icons.bolt_rounded,
                      onTap: () => _grade(HifzGrade.easy),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// A row of dots, one per passage: done, current, to come.
  Widget _stepper(AppTokens tokens, int total) {
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.base,
              curve: AppMotion.enter,
              height: 5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                color:
                    i < _index
                        ? tokens.brand
                        : i == _index
                        ? tokens.brand.withValues(alpha: 0.45)
                        : tokens.ink.withValues(alpha: 0.10),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// When each grade brings the passage back, so the choice is not a guess.
  String _after(BuildContext context, HifzGrade grade) {
    final next = _current.review(grade).dueDate;
    final now = DateTime.now();
    final days =
        DateTime(
          next.year,
          next.month,
          next.day,
        ).difference(DateTime(now.year, now.month, now.day)).inDays;
    if (days <= 1) {
      return context.tr('hifz_x_tomorrow');
    }
    return context
        .tr('hifz_x_in_days')
        .replaceAll('{n}', localizeDigits(context, '$days'));
  }

  Widget _finishedView(BuildContext context) {
    final tokens = context.tokens;
    int count(HifzGrade g) => _given.where((x) => x == g).length;

    Widget chip(Color colour, String label, int n) => DecoratedBox(
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Text(
          '$label · ${localizeDigits(context, '$n')}',
          style: AppTextStyles.caption(context, color: tokens.ink),
        ),
      ),
    );

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.tr('hifz_review'),
        style: AppTextStyles.display(context, fontSize: 17),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HifzProgressRing(
                size: 128,
                strokeWidth: 8,
                value: 1,
                duration: const Duration(milliseconds: 1100),
                child: Icon(Icons.check_rounded, size: 54, color: tokens.brand),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                context.tr('hifz_x_done_title'),
                textAlign: TextAlign.center,
                style: AppTextStyles.display(context, fontSize: 22),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                context
                    .tr('hifz_x_done_body')
                    .replaceAll(
                      '{n}',
                      localizeDigits(context, '${_given.length}'),
                    ),
                textAlign: TextAlign.center,
                style: AppTextStyles.body(context, color: tokens.inkMuted),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                alignment: WrapAlignment.center,
                children: [
                  chip(
                    tokens.danger,
                    context.tr('hifz_grade_again'),
                    count(HifzGrade.again),
                  ),
                  chip(
                    tokens.brand,
                    context.tr('hifz_grade_good'),
                    count(HifzGrade.good),
                  ),
                  chip(
                    tokens.gold,
                    context.tr('hifz_grade_easy'),
                    count(HifzGrade.easy),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppGlassButton(
                label: context.tr('done'),
                style: AppButtonStyle.primary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
