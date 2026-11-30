import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../domain/entities/passage_progress.dart';

/// The passage being recited, word by word.
///
/// With [concealed] on (the Tarteel-style mode) every word is a soft pill that
/// keeps the width of the word it hides, so the layout never jumps; a word
/// appears only as the engine confirms it. With it off the whole text is
/// visible and merely coloured by status. Either way the status vocabulary is
/// the one [PassageProgress] defines — nothing here changes its thresholds.
class TilawaPassageView extends StatelessWidget {
  const TilawaPassageView({
    super.key,
    required this.progress,
    required this.concealed,
    required this.hint,
    this.fontSize = 24,
    this.verseKeys,
  });

  final PassageProgress progress;

  /// Hide words until they are recited.
  final bool concealed;

  /// Show the first letter inside a hidden word's pill.
  final bool hint;
  final double fontSize;

  /// Lets the page scroll the verse the reciter is at into view.
  final Map<int, GlobalKey>? verseKeys;

  @override
  Widget build(BuildContext context) {
    // Group the flat word list by ayah, in order.
    final ayahs = <int, List<int>>{};
    for (var i = 0; i < progress.length; i++) {
      ayahs.putIfAbsent(progress.keyAt(i).ayah, () => []).add(i);
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in ayahs.entries)
            Padding(
              key: verseKeys?.putIfAbsent(entry.key, GlobalKey.new),
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 7,
                runSpacing: 2,
                children: [
                  for (final index in entry.value)
                    TilawaWord(
                      key: ValueKey(index),
                      text: progress.textAt(index),
                      status: progress.statusAt(index),
                      concealed: concealed,
                      hint: hint,
                      fontSize: fontSize,
                    ),
                  _AyahMark(number: entry.key, fontSize: fontSize),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AyahMark extends StatelessWidget {
  const _AyahMark({required this.number, required this.fontSize});

  final int number;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        '﴿${toArabicDigits('$number')}﴾',
        textDirection: TextDirection.rtl,
        style: AppTextStyles.quran(
          context,
          fontSize: fontSize * 0.82,
          height: 1.75,
          color: context.tokens.goldInk,
        ),
      ),
    );
  }
}

/// The first letter of a word with its marks, e.g. `بِ` — what a hint shows.
String firstLetterOf(String word) {
  final runes = word.runes.toList();
  final buffer = StringBuffer();
  var started = false;
  for (final rune in runes) {
    final isMark =
        (rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        (rune >= 0x06D6 && rune <= 0x06ED);
    if (!started) {
      // Skip leading decoration until the first real letter.
      if (isMark) {
        continue;
      }
      started = true;
      buffer.writeCharCode(rune);
      continue;
    }
    if (isMark) {
      buffer.writeCharCode(rune);
    } else {
      break;
    }
  }
  return buffer.toString();
}

/// One word: a placeholder pill, a faint preview, or the revealed text.
class TilawaWord extends StatefulWidget {
  const TilawaWord({
    super.key,
    required this.text,
    required this.status,
    required this.concealed,
    required this.hint,
    this.fontSize = 24,
    this.plain = false,
    this.hiddenLabel,
  });

  final String text;
  final WordStatus status;
  final bool concealed;
  final bool hint;
  final double fontSize;

  /// A revealed word with no status colouring: ink on the page, no wash. For
  /// screens (memorisation review) that only need the pill-and-reveal.
  final bool plain;

  /// Spoken in place of a hidden word; defaults to the shared string.
  final String? hiddenLabel;

  @override
  State<TilawaWord> createState() => _TilawaWordState();
}

class _TilawaWordState extends State<TilawaWord> with TickerProviderStateMixin {
  late final AnimationController _reveal;
  AnimationController? _shake;

  /// Whether the text itself is on show (as opposed to a pill).
  bool get _shown =>
      !widget.concealed ||
      widget.status == WordStatus.recited ||
      widget.status == WordStatus.wrong;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: _shown ? 1 : 0,
    );
    _lastTarget = _reveal.value;
  }

  double _lastTarget = 0;

  void _startShake() {
    final controller =
        _shake ??= AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 620),
        );
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return;
    }
    controller.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant TilawaWord oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final target = _shown ? 1.0 : 0.0;
    if (target != _lastTarget) {
      _lastTarget = target;
      if (reduce) {
        _reveal.value = target;
      } else {
        _reveal.animateTo(
          target,
          duration: Duration(milliseconds: _shown ? 520 : 260),
          curve: Curves.easeOutCubic,
        );
      }
    }
    if (widget.status == WordStatus.wrong &&
        oldWidget.status != WordStatus.wrong) {
      _startShake();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    _shake?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final status = widget.status;
    final concealed = widget.concealed;

    final textColor = switch (status) {
      _ when widget.plain => tokens.ink,
      WordStatus.wrong => tokens.danger,
      WordStatus.unverified when !concealed => tokens.goldInk,
      WordStatus.pending when !concealed => tokens.inkMuted,
      _ => tokens.ink,
    };
    final style = AppTextStyles.quran(
      context,
      fontSize: widget.fontSize,
      height: 1.75,
      color: textColor,
    );

    final faint = concealed && status == WordStatus.tentative;
    final unheard = status == WordStatus.unverified;

    // The invisible word that gives the cell its width.
    final sizer = Text(
      widget.text,
      textDirection: TextDirection.rtl,
      style: style,
    );
    final firstLetter = widget.hint ? firstLetterOf(widget.text) : '';

    final cell = AnimatedBuilder(
      animation: Listenable.merge([_reveal, if (_shake != null) _shake!]),
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_reveal.value);
        final shake = _shake;
        final dx =
            shake == null || !shake.isAnimating
                ? 0.0
                : math.sin(shake.value * math.pi * 6) * (1 - shake.value) * 5.0;

        Widget text = sizer;
        if (t < 1 && t > 0) {
          text = ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: (1 - t) * 5,
              sigmaY: (1 - t) * 5,
              tileMode: TileMode.decal,
            ),
            child: sizer,
          );
        }

        return Transform.translate(
          offset: Offset(dx, 0),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Placeholder pill — fades out as the word is revealed.
              if (t < 1)
                Positioned.fill(
                  child: Opacity(
                    opacity: 1 - t,
                    child: _Pill(
                      unheard: unheard,
                      faint: faint,
                      letter: firstLetter,
                      style: style,
                    ),
                  ),
                ),
              // Recited / wrong wash behind the revealed text.
              if (t > 0 && concealed && !widget.plain)
                Positioned.fill(
                  child: Opacity(
                    opacity: t,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: switch (status) {
                            WordStatus.wrong => tokens.danger.withValues(
                              alpha: 0.14,
                            ),
                            _ => tokens.brand.withValues(alpha: 0.09),
                          },
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
              if (!concealed && !widget.plain)
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: switch (status) {
                          WordStatus.wrong => tokens.danger.withValues(
                            alpha: 0.16,
                          ),
                          WordStatus.recited => tokens.brand.withValues(
                            alpha: 0.12,
                          ),
                          WordStatus.tentative => tokens.brand.withValues(
                            alpha: 0.05,
                          ),
                          WordStatus.unverified => tokens.gold.withValues(
                            alpha: 0.16,
                          ),
                          WordStatus.pending => Colors.transparent,
                        },
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              // The word itself. A tentative word is only a faint ghost.
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: faint ? 0.26 : 0),
                duration: AppMotion.base,
                builder:
                    (context, ghost, child) => Opacity(
                      opacity: math.max(t, ghost).clamp(0.0, 1.0),
                      child: child,
                    ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: text,
                ),
              ),
            ],
          ),
        );
      },
    );

    final hiddenForReader = !_shown;
    return Semantics(
      container: true,
      label:
          hiddenForReader
              ? (widget.hiddenLabel ?? context.tr('recite_x_word_hidden'))
              : widget.text,
      child: ExcludeSemantics(
        child: _DashedUnderline(
          show: unheard && widget.status == WordStatus.unverified,
          color: tokens.gold,
          child: cell,
        ),
      ),
    );
  }
}

/// The placeholder: flat frosted capsule, the size of the word it hides.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.unheard,
    required this.faint,
    required this.letter,
    required this.style,
  });

  final bool unheard;
  final bool faint;
  final String letter;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final fill =
        unheard
            ? tokens.gold.withValues(alpha: tokens.isDark ? 0.22 : 0.26)
            : tokens.ink.withValues(alpha: tokens.isDark ? 0.16 : 0.085);
    final edge = unheard ? tokens.gold : tokens.glassEdge;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          // A soft sheen from the top, so the capsule reads as frosted rather
          // than as a grey bar.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(
                tokens.surfaceRaised.withValues(
                  alpha: tokens.isDark ? 0.10 : 0.55,
                ),
                fill,
              ),
              fill,
            ],
          ),
          border: Border.all(
            color: edge.withValues(alpha: unheard ? 0.55 : 0.5),
            width: 0.8,
          ),
        ),
        child:
            letter.isEmpty
                ? null
                : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 9),
                    child: Text(
                      letter,
                      textDirection: TextDirection.rtl,
                      style: style.copyWith(
                        fontSize: (style.fontSize ?? 24) * 0.72,
                        height: 1.2,
                        color: tokens.inkMuted.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ),
      ),
    );
  }
}

/// A dashed amber line under a word the reciter went past without being heard.
class _DashedUnderline extends StatelessWidget {
  const _DashedUnderline({
    required this.show,
    required this.color,
    required this.child,
  });

  final bool show;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: show ? 1 : 0),
      duration: AppMotion.base,
      child: child,
      builder:
          (context, t, child) => CustomPaint(
            foregroundPainter:
                t == 0 ? null : _DashPainter(color: color, progress: t),
            child: child,
          ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter({required this.color, required this.progress});

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color.withValues(alpha: 0.9 * progress)
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round;
    final y = size.height - 4;
    const dash = 5.0;
    const gap = 4.0;
    // Drawn from the right: Arabic starts there.
    var x = size.width - 6;
    while (x > 6) {
      final end = math.max(6.0, x - dash);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x -= dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) =>
      old.color != color || old.progress != progress;
}
