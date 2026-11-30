import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../data/services/quran_local_service.dart';

/// "Which verse is this?": the verses the engine has placed the reciter at,
/// newest first. A new verse slides in at the top and its text comes into
/// focus; the one before it settles back.
class TilawaIdentifyView extends StatelessWidget {
  const TilawaIdentifyView({
    super.key,
    required this.trail,
    required this.listening,
    required this.onOpen,
  });

  /// `(surah, ayah)`, oldest first.
  final List<(int, int)> trail;
  final bool listening;
  final void Function(int surah, int ayah) onOpen;

  @override
  Widget build(BuildContext context) {
    if (trail.isEmpty) {
      return _Waiting(listening: listening);
    }
    final newestFirst = trail.reversed.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < newestFirst.length; i++)
          _VerseEntrance(
            key: ValueKey('${newestFirst[i].$1}:${newestFirst[i].$2}'),
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _VerseCard(
                surahNumber: newestFirst[i].$1,
                ayah: newestFirst[i].$2,
                current: i == 0,
                onTap: () => onOpen(newestFirst[i].$1, newestFirst[i].$2),
              ),
            ),
          ),
      ],
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.listening});

  final bool listening;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: Column(
        children: [
          AppIconTile(
            listening ? Icons.graphic_eq_rounded : Icons.travel_explore_rounded,
            role: AppIconRole.feature,
            selected: listening,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            listening
                ? context.tr('recite_finding')
                : context.tr('recite_identify_hint'),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              context,
              fontSize: 14.5,
              color: tokens.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Slides a new verse card in and eases its text into focus.
class _VerseEntrance extends StatefulWidget {
  const _VerseEntrance({super.key, required this.child});

  final Widget child;

  @override
  State<_VerseEntrance> createState() => _VerseEntranceState();
}

class _VerseEntranceState extends State<_VerseEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return SizeTransition(
      sizeFactor: curve,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: curve,
        child: AnimatedBuilder(
          animation: curve,
          builder: (context, child) {
            final blur = (1 - curve.value) * 6;
            if (blur < 0.05) {
              return child!;
            }
            return ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: blur,
                sigmaY: blur,
                tileMode: TileMode.decal,
              ),
              child: child,
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}

class _VerseCard extends StatelessWidget {
  const _VerseCard({
    required this.surahNumber,
    required this.ayah,
    required this.current,
    required this.onTap,
  });

  final int surahNumber;
  final int ayah;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final verse = QuranLocalService.verse(surahNumber, ayah);
    final surah = QuranLocalService.surahInfo(surahNumber);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: current ? 1 : 0),
      duration: AppMotion.slow,
      curve: AppMotion.enter,
      builder: (context, t, child) {
        return Opacity(
          opacity: 0.62 + 0.38 * t,
          child: AppCard(
            accent:
                t < 0.02
                    ? null
                    : tokens.brand.withValues(
                      alpha: (tokens.isDark ? 0.20 : 0.11) * t,
                    ),
            onTap: onTap,
            child: child!,
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.gold.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Text(
                    localizeDigits(context, '$surahNumber:$ayah'),
                    style: AppTextStyles.display(
                      context,
                      fontSize: 13,
                      color: tokens.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${context.tr('surah_word')} ${surah.nameAr}',
                  style: AppTextStyles.display(context, fontSize: 15),
                ),
              ),
              if (current)
                Text(
                  context.tr('recite_position'),
                  style: AppTextStyles.caption(
                    context,
                    fontSize: 11.5,
                    color: tokens.brand,
                  ),
                ),
              const SizedBox(width: 4),
              Icon(
                context.isAppRtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                size: 20,
                color: tokens.inkFaint,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            verse.text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.quran(context, fontSize: 21, height: 1.9),
          ),
        ],
      ),
    );
  }
}
