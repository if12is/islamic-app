import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../../broadcasts/presentation/widgets/azkar_shelf.dart';
import '../../data/azkar_progress_store.dart';
import '../../data/models/azkar_models.dart';
import '../../data/tasbeeh_link.dart';
import '../../domain/azkar_source.dart';
import '../../domain/azkar_share_copy.dart';
import '../providers/azkar_sources_provider.dart';
import '../widgets/azkar_motion.dart';
import '../widgets/zekr_card.dart';
import 'azkar_share_compose_page.dart';

class AzkarDetailsPage extends StatefulWidget {
  final AzkarCategory category;

  const AzkarDetailsPage({super.key, required this.category});

  @override
  State<AzkarDetailsPage> createState() => _AzkarDetailsPageState();
}

class _AzkarDetailsPageState extends State<AzkarDetailsPage> {
  Map<int, int> _counts = {};
  bool _isLoading = true;
  SharedPreferences? _prefs;

  /// One key per card, so finishing a dhikr can bring the next one into view.
  late final List<GlobalKey> _cardKeys = List.generate(
    widget.category.azkar.length,
    (_) => GlobalKey(),
  );

  @override
  void initState() {
    super.initState();
    _initAndLoadProgress();
    AzkarProgressStore.markOpened(widget.category.id);
  }

  /// Today's counts, from the store the daily wird card reads too, so both
  /// agree on when azkar reset — and on what the misbaha already counted.
  Future<void> _initAndLoadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    final counts = AzkarProgressStore.countsToday(prefs, widget.category.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _counts = counts;
      _isLoading = false;
    });
  }

  Future<void> _saveProgressData() async {
    final prefs = _prefs;
    if (prefs == null) return;

    // Through the store, so the daily wird and the misbaha hear about it.
    await AzkarProgressStore.saveCounts(
      prefs,
      widget.category.id,
      Map<int, int>.from(_counts),
    );
  }

  bool get _allDone => widget.category.azkar.every(
    (zekr) => (_counts[zekr.id] ?? 0) >= zekr.targetCount,
  );

  Future<void> _increment(int index) async {
    final zekr = widget.category.azkar[index];
    if ((_counts[zekr.id] ?? 0) < zekr.targetCount) {
      HapticFeedback.lightImpact();
      final wasAllDone = _allDone;
      setState(() {
        _counts[zekr.id] = (_counts[zekr.id] ?? 0) + 1;
      });
      final finished = (_counts[zekr.id] ?? 0) >= zekr.targetCount;
      if (finished) {
        // A heavier tap for the last one of a dhikr: the ring has closed.
        HapticFeedback.mediumImpact();
        if (!wasAllDone && _allDone) {
          _celebrate();
        } else {
          _revealNext(index);
        }
      }
      await _saveProgressData();
      // The wird's سبحان الله is the misbaha's سبحان الله: one count, two
      // places to see it.
      final prefs = _prefs;
      if (prefs != null) {
        await TasbeehLink.onWirdCount(prefs, widget.category.id, zekr);
      }
    }
  }

  /// Every dhikr of the chapter is done.
  void _celebrate() {
    HapticFeedback.heavyImpact();
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      context.tr('azkar_all_done'),
      type: AppToastType.success,
      icon: Icons.check_circle_rounded,
    );
  }

  /// After a short beat — long enough to see the ring close — bring the next
  /// unfinished dhikr up under the thumb.
  void _revealNext(int doneIndex) {
    if (!azkarMotionOf(context)) {
      return;
    }
    Future<void>.delayed(const Duration(milliseconds: 620), () {
      if (!mounted) {
        return;
      }
      final azkar = widget.category.azkar;
      for (var i = doneIndex + 1; i < azkar.length; i++) {
        if ((_counts[azkar[i].id] ?? 0) >= azkar[i].targetCount) {
          continue;
        }
        final target = _cardKeys[i].currentContext;
        if (target != null && target.mounted) {
          Scrollable.ensureVisible(
            target,
            duration: AppMotion.slow,
            curve: Curves.easeInOutCubic,
            alignment: 0.04,
          );
        }
        return;
      }
    });
  }

  void _reset(ZekrItem zekr) {
    HapticFeedback.mediumImpact();
    setState(() {
      _counts[zekr.id] = 0;
    });
    _saveProgressData();
  }

  Future<void> _resetAll() async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: context.tr('azkar_reset_all_title'),
      message: context.tr('azkar_reset_all_body'),
      confirmLabel: context.tr('reset'),
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _counts.clear();
    });
    _saveProgressData();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AppScaffold(
        showBack: true,
        body: Center(child: CustomLoader()),
      );
    }

    final tokens = context.tokens;
    final category = widget.category;
    final period = AzkarShareCopy.fromCategory(
      id: category.id,
      nameAr: category.nameAr,
    );

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.isAppRtl
            ? category.nameAr
            : (category.nameEn.isNotEmpty ? category.nameEn : category.nameAr),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.display(context, fontSize: 18, color: tokens.ink),
      ),
      actions: [
        if (period != null)
          AppIconButton(
            tooltip: context.tr('azkar_share_open'),
            icon: Icons.ios_share_rounded,
            onPressed:
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AzkarShareComposePage(period: period),
                  ),
                ),
          ),
        AppIconButton(
          icon: Icons.refresh_rounded,
          onPressed: _resetAll,
          tooltip: context.tr('reset_all'),
        ),
      ],
      body: ListView(
        padding: AppScaffold.scrollPaddingOf(context),
        children: [
          StaggerIn(
            index: 0,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _SessionSummary(
                category: category,
                counts: _counts,
                allDone: _allDone,
                // Morning and evening only: the sets there are recordings of.
                onListen:
                    period == null
                        ? null
                        : () => showAzkarRecordings(context, period),
              ),
            ),
          ),
          for (var index = 0; index < category.azkar.length; index++)
            StaggerIn(
              key: _cardKeys[index],
              index: index + 1,
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Consumer(
                  builder: (context, ref, _) {
                    final zekr = category.azkar[index];
                    // Loading or failed: the card is simply without the line.
                    final sources =
                        ref.watch(azkarSourcesProvider).asData?.value ??
                        AzkarSources.empty;
                    return ZekrCard(
                      index: index + 1,
                      zekr: zekr,
                      source: sources.of(
                        category.id,
                        zekr.id,
                        zekr.textAr,
                        zekr.targetCount,
                      ),
                      count: _counts[zekr.id] ?? 0,
                      onTap: () => _increment(index),
                      onReset: () => _reset(zekr),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Where today's session stands: how many are finished, and a bar that fills
/// by the count (so a thirty-three that is halfway shows as halfway).
class _SessionSummary extends StatelessWidget {
  const _SessionSummary({
    required this.category,
    required this.counts,
    required this.allDone,
    this.onListen,
  });

  final VoidCallback? onListen;
  final AzkarCategory category;
  final Map<int, int> counts;
  final bool allDone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final azkar = category.azkar;

    var done = 0;
    var counted = 0;
    var total = 0;
    for (final zekr in azkar) {
      final count = counts[zekr.id] ?? 0;
      if (count >= zekr.targetCount) {
        done++;
      }
      counted += count.clamp(0, zekr.targetCount);
      total += zekr.targetCount;
    }
    final fraction = total == 0 ? 0.0 : counted / total;
    final language = Localizations.localeOf(context).languageCode;

    final headline =
        allDone
            ? context.tr('azkar_all_done')
            : AppLocalizations.translate(
              language,
              'azkar_done_of',
              replacements: {
                'done': localizeDigits(context, '$done'),
                'total': localizeDigits(context, '${azkar.length}'),
              },
            );

    return AppCard(
      accent: allDone ? tokens.gold.withValues(alpha: 0.18) : null,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: AppMotion.base,
            child: AppIconTile(
              allDone ? Icons.check_rounded : Icons.auto_stories_outlined,
              key: ValueKey(allDone),
              role: AppIconRole.card,
              tone: allDone ? AppIconTone.accent : AppIconTone.brand,
              selected: allDone,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 15.5,
                    color: tokens.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _Bar(fraction: fraction, complete: allDone),
              ],
            ),
          ),
          if (onListen != null) ...[
            const SizedBox(width: AppSpacing.sm),
            GhostIconButton(
              tooltip: context.tr('azkar_audio_listen'),
              icon: Icons.headphones_rounded,
              active: true,
              onTap: onListen,
            ),
          ],
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.fraction, required this.complete});

  final double fraction;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: SizedBox(
        height: 8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: tokens.ink.withValues(alpha: 0.09)),
            TweenAnimationBuilder<double>(
              tween: Tween(end: fraction.clamp(0.0, 1.0)),
              duration: AppMotion.slow,
              curve: Curves.easeOutCubic,
              builder:
                  (context, value, _) => FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: value,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: AppRadii.pillAll,
                        gradient: LinearGradient(
                          colors:
                              complete
                                  ? [tokens.gold, tokens.goldBright]
                                  : [tokens.brandDeep, tokens.brand],
                        ),
                      ),
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
