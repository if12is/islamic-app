import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../data/services/quran_local_service.dart';
import '../providers/hifz_provider.dart';
import '../widgets/hifz_progress_ring.dart';

/// "Finish the verse": one verse is shown, four continuations are offered.
///
/// Questions are drawn from what the reader is memorising when there is
/// anything in the list, and from short surahs otherwise — so the quiz is
/// useful on day one and sharper later.
class HifzQuizPage extends ConsumerStatefulWidget {
  const HifzQuizPage({super.key});

  @override
  ConsumerState<HifzQuizPage> createState() => _HifzQuizPageState();
}

class _HifzQuizPageState extends ConsumerState<HifzQuizPage> {
  static const int _questionCount = 10;

  final math.Random _random = math.Random();

  late List<_Question> _questions;
  int _index = 0;
  int _score = 0;
  int? _chosen;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _questions = _buildQuestions();
  }

  List<_Question> _buildQuestions() {
    final pool = <QuranVerse>[];

    for (final item in ref.read(hifzProvider).value ?? const []) {
      for (var ayah = item.fromAyah; ayah < item.toAyah; ayah++) {
        pool.add(QuranLocalService.verse(item.surahNumber, ayah));
      }
    }

    // Fall back to the last juz: short verses everyone half-knows.
    if (pool.length < 4) {
      for (var surah = 100; surah <= 114; surah++) {
        final verses = QuranLocalService.versesOfSurah(surah);
        for (var i = 0; i < verses.length - 1; i++) {
          pool.add(verses[i]);
        }
      }
    }

    pool.shuffle(_random);
    final chosen = pool.take(_questionCount).toList();

    return [
      for (final verse in chosen)
        _Question(
          prompt: verse,
          answer: QuranLocalService.verse(
            verse.surahNumber,
            verse.numberInSurah + 1,
          ),
          options: _optionsFor(verse),
        ),
    ];
  }

  /// The true continuation plus three plausible decoys.
  List<QuranVerse> _optionsFor(QuranVerse verse) {
    final answer = QuranLocalService.verse(
      verse.surahNumber,
      verse.numberInSurah + 1,
    );

    final decoys = <QuranVerse>{};
    var guard = 0;
    while (decoys.length < 3 && guard < 60) {
      guard++;
      final candidate = QuranLocalService.verseByGlobalNumber(
        1 + _random.nextInt(QuranLocalService.verseCount),
      );
      if (candidate.key != answer.key && candidate.key != verse.key) {
        decoys.add(candidate);
      }
    }

    final options = [answer, ...decoys]..shuffle(_random);
    return options;
  }

  void _choose(int optionIndex) {
    if (_chosen != null) {
      return;
    }

    final question = _questions[_index];
    final isCorrect = question.options[optionIndex].key == question.answer.key;

    setState(() {
      _chosen = optionIndex;
      if (isCorrect) {
        _score++;
      }
    });
  }

  void _next() {
    // The end of a round shows the result first; "play again" comes back here
    // and restarts with a fresh set of questions, as it always did.
    if (_finished) {
      setState(() {
        _questions = _buildQuestions();
        _index = 0;
        _score = 0;
        _chosen = null;
        _finished = false;
      });
      return;
    }
    if (_index >= _questions.length - 1) {
      setState(() => _finished = true);
      return;
    }

    setState(() {
      _index++;
      _chosen = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    final title = Text(
      context.tr('hifz_quiz'),
      style: AppTextStyles.display(context, fontSize: 18),
    );

    if (_questions.isEmpty) {
      return AppScaffold(
        showBack: true,
        titleWidget: title,
        body: Center(
          child: Text(
            context.tr('hifz_empty'),
            style: AppTextStyles.body(context, color: tokens.inkMuted),
          ),
        ),
      );
    }

    if (_finished) {
      return AppScaffold(
        showBack: true,
        titleWidget: title,
        body: _result(context),
      );
    }

    final question = _questions[_index];
    final answered = _chosen != null;

    return AppScaffold(
      showBack: true,
      titleWidget: title,
      body: Builder(
        builder: (context) {
          return ListView(
            padding: AppScaffold.scrollPaddingOf(context),
            children: [
              Row(
                children: [
                  HifzProgressRing(
                    size: 44,
                    strokeWidth: 4.5,
                    value: (_index + (answered ? 1 : 0)) / _questions.length,
                    child: Text(
                      localizeDigits(context, '${_index + 1}'),
                      style: AppTextStyles.display(context, fontSize: 14),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      localizeDigits(
                        context,
                        '${_index + 1}/${_questions.length}',
                      ),
                      style: AppTextStyles.caption(context),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.gold.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Text(
                        '${context.tr('quiz_score')}: '
                        '${localizeDigits(context, '$_score')}',
                        style: AppTextStyles.display(
                          context,
                          fontSize: 14,
                          color: tokens.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
                          begin: Offset(context.isAppRtl ? -0.06 : 0.06, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                child: Column(
                  key: ValueKey(_index),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      corners: true,
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        children: [
                          Text(
                            context.tr('quiz_prompt'),
                            style: AppTextStyles.caption(context),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            question.prompt.text,
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: AppTextStyles.quran(
                              context,
                              fontSize: 23,
                              height: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    for (var i = 0; i < question.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _OptionTile(
                          letter: _letters[i],
                          text: question.options[i].text,
                          state: _stateOf(question, i),
                          onTap: () => _choose(i),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AnimatedSize(
                duration: AppMotion.base,
                curve: AppMotion.enter,
                alignment: Alignment.topCenter,
                child:
                    answered
                        ? AppGlassButton(
                          label:
                              _index >= _questions.length - 1
                                  ? context.tr('hifz_x_quiz_see_result')
                                  : context.tr('quiz_next'),
                          icon:
                              context.isAppRtl
                                  ? Icons.arrow_back_rounded
                                  : Icons.arrow_forward_rounded,
                          style: AppButtonStyle.primary,
                          expand: true,
                          onPressed: _next,
                        )
                        : const SizedBox(width: double.infinity),
              ),
            ],
          );
        },
      ),
    );
  }

  static const List<String> _letters = ['أ', 'ب', 'ج', 'د'];

  _OptionState _stateOf(_Question question, int index) {
    final chosen = _chosen;
    if (chosen == null) {
      return _OptionState.idle;
    }
    final isAnswer = question.options[index].key == question.answer.key;
    if (isAnswer) {
      return _OptionState.correct;
    }
    return chosen == index ? _OptionState.wrong : _OptionState.dimmed;
  }

  Widget _result(BuildContext context) {
    final tokens = context.tokens;
    final total = _questions.length;
    final ratio = total == 0 ? 0.0 : _score / total;
    final messageKey =
        ratio >= 0.8
            ? 'hifz_x_quiz_msg_high'
            : ratio >= 0.5
            ? 'hifz_x_quiz_msg_mid'
            : 'hifz_x_quiz_msg_low';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HifzProgressRing(
              size: 140,
              strokeWidth: 9,
              value: ratio,
              duration: const Duration(milliseconds: 1100),
              color: ratio >= 0.5 ? tokens.brand : tokens.goldInk,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    localizeDigits(context, '$_score'),
                    style: AppTextStyles.display(
                      context,
                      fontSize: 38,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    localizeDigits(context, '/$total'),
                    style: AppTextStyles.caption(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              context.tr('hifz_x_quiz_done'),
              style: AppTextStyles.display(context, fontSize: 22),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              context.tr(messageKey),
              textAlign: TextAlign.center,
              style: AppTextStyles.body(context, color: tokens.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppGlassButton(
              label: context.tr('quiz_restart'),
              icon: Icons.replay_rounded,
              style: AppButtonStyle.primary,
              onPressed: _next,
            ),
          ],
        ),
      ),
    );
  }
}

enum _OptionState { idle, correct, wrong, dimmed }

/// One continuation: a flat tile that settles into green (right), red with a
/// small shake (wrong) or fades back (not chosen).
class _OptionTile extends StatefulWidget {
  const _OptionTile({
    required this.letter,
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String letter;
  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  State<_OptionTile> createState() => _OptionTileState();
}

class _OptionTileState extends State<_OptionTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(covariant _OptionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state == _OptionState.wrong &&
        oldWidget.state != _OptionState.wrong &&
        !MediaQuery.disableAnimationsOf(context)) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final state = widget.state;
    final colour = switch (state) {
      _OptionState.correct => tokens.brand,
      _OptionState.wrong => tokens.danger,
      _ => tokens.ink,
    };
    final washed = state == _OptionState.correct || state == _OptionState.wrong;

    return AnimatedBuilder(
      animation: _shake,
      builder:
          (context, child) => Transform.translate(
            offset: Offset(
              math.sin(_shake.value * math.pi * 6) * (1 - _shake.value) * 6,
              0,
            ),
            child: child,
          ),
      child: AnimatedOpacity(
        duration: AppMotion.base,
        opacity: state == _OptionState.dimmed ? 0.5 : 1,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.enter,
          decoration: BoxDecoration(
            color:
                washed
                    ? colour.withValues(alpha: 0.14)
                    : tokens.surface.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: washed ? colour : tokens.glassEdge.withValues(alpha: 0.6),
              width: washed ? 1.4 : 0.8,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.md),
              onTap: state == _OptionState.idle ? widget.onTap : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: AppMotion.base,
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colour.withValues(alpha: washed ? 0.9 : 0.09),
                      ),
                      child:
                          washed
                              ? Icon(
                                state == _OptionState.correct
                                    ? Icons.check_rounded
                                    : Icons.close_rounded,
                                size: 18,
                                color:
                                    tokens.isDark
                                        ? tokens.ground
                                        : tokens.surfaceRaised,
                              )
                              : Text(
                                widget.letter,
                                style: AppTextStyles.display(
                                  context,
                                  fontSize: 14,
                                  color: tokens.inkMuted,
                                ),
                              ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        widget.text,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: AppTextStyles.quran(
                          context,
                          fontSize: 19,
                          height: 1.9,
                        ),
                      ),
                    ),
                    const SizedBox(width: 30 + AppSpacing.md),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Question {
  const _Question({
    required this.prompt,
    required this.answer,
    required this.options,
  });

  final QuranVerse prompt;
  final QuranVerse answer;
  final List<QuranVerse> options;
}
