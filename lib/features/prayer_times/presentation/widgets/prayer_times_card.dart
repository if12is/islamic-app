import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';

/// Where a prayer is relative to now.
enum PrayerRowState { past, current, next, upcoming }

/// One line of the day's timetable.
class PrayerRowData {
  const PrayerRowData({
    required this.id,
    required this.name,
    required this.time,
    required this.icon,
    required this.state,
    this.tag,
  });

  final String id;
  final String name;
  final String time;
  final IconData icon;
  final PrayerRowState state;

  /// A seasonal note under the name — «إمساك», «الإفطار», «تكبير التشريق».
  final String? tag;
}

/// The five times, written out in one flat card.
///
/// The row for the prayer we are in is lifted on a brand wash, the next one
/// carries a gold marker, and what has passed is quietly ticked off. Rows
/// slide in one after another the first time the card appears.
class PrayerTimesCard extends StatefulWidget {
  const PrayerTimesCard({super.key, required this.rows});

  final List<PrayerRowData> rows;

  @override
  State<PrayerTimesCard> createState() => _PrayerTimesCardState();
}

class _PrayerTimesCardState extends State<PrayerTimesCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );

  @override
  void initState() {
    super.initState();
    _enter.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            _StaggerIn(
              animation: _enter,
              index: i,
              count: rows.length,
              child: _PrayerRow(data: rows[i]),
            ),
        ],
      ),
    );
  }
}

class _StaggerIn extends StatelessWidget {
  const _StaggerIn({
    required this.animation,
    required this.index,
    required this.count,
    required this.child,
  });

  final Animation<double> animation;
  final int index;
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final begin = (index / (count + 2)).clamp(0.0, 0.8);
    final curved = CurvedAnimation(
      parent: animation,
      curve: Interval(
        begin,
        (begin + 0.45).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.18),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.data});

  final PrayerRowData data;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final state = data.state;
    final current = state == PrayerRowState.current;
    final next = state == PrayerRowState.next;
    final past = state == PrayerRowState.past;

    final nameColour = past ? tokens.inkMuted : tokens.ink;
    final status = switch (state) {
      PrayerRowState.current => context.tr('current_prayer'),
      PrayerRowState.next => context.tr('prayer_next'),
      _ => null,
    };

    return MergeSemantics(
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.enter,
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color:
              current
                  ? tokens.brand.withValues(alpha: tokens.isDark ? 0.20 : 0.12)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color:
                current
                    ? tokens.brand.withValues(alpha: 0.35)
                    : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            AppIconTile(
              data.icon,
              role: AppIconRole.row,
              tone:
                  current
                      ? AppIconTone.brand
                      : next
                      ? AppIconTone.accent
                      : AppIconTone.neutral,
              selected: current,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    data.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body(
                      context,
                      fontSize: 16,
                      height: 1.4,
                      fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                      color: nameColour,
                    ),
                  ),
                  if (data.tag != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.gold.withValues(alpha: 0.22),
                          borderRadius: AppRadii.pillAll,
                        ),
                        child: Text(
                          data.tag!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption(
                            context,
                            fontSize: 11,
                            height: 1.4,
                            color: tokens.goldInk,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  if (status != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: current ? tokens.brand : tokens.gold,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption(
                              context,
                              fontSize: 12,
                              height: 1.3,
                              color: current ? tokens.brand : tokens.goldInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              data.time,
              style: AppTextStyles.display(
                context,
                fontSize: 17,
                color: past ? tokens.inkMuted : tokens.ink,
              ),
            ),
            SizedBox(
              width: 28,
              child: AnimatedSwitcher(
                duration: AppMotion.base,
                transitionBuilder:
                    (child, animation) => ScaleTransition(
                      scale: CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutBack,
                      ),
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                child:
                    past
                        ? Icon(
                          Icons.check_circle_rounded,
                          key: const ValueKey('done'),
                          size: 20,
                          color: tokens.brand.withValues(alpha: 0.65),
                        )
                        : const SizedBox(key: ValueKey('open'), width: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
