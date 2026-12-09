import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/utils/test_environment.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import 'hifz_progress_ring.dart';

/// A short slide-and-fade entrance, for cards that appear mid-session.
class TilawaEntrance extends StatefulWidget {
  const TilawaEntrance({super.key, required this.child, this.delay = 0});

  final Widget child;

  /// Milliseconds before it starts; staggers a group.
  final int delay;

  @override
  State<TilawaEntrance> createState() => _TilawaEntranceState();
}

class _TilawaEntranceState extends State<TilawaEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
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
      _controller.value = 1;
    } else if (widget.delay == 0) {
      _controller.forward();
    } else {
      Future<void>.delayed(Duration(milliseconds: widget.delay), () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _controller, curve: AppMotion.enter);
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curve),
        child: widget.child,
      ),
    );
  }
}

/// "Preparing the listener…" — the model is loading from disk.
class TilawaLoadingCard extends StatelessWidget {
  const TilawaLoadingCard({super.key, required this.fraction});

  /// 0..1, or 0 while unknown (shows an indeterminate ring).
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return AppCard(
      child: Row(
        children: [
          HifzProgressRing(
            size: 46,
            strokeWidth: 4,
            value: fraction > 0 ? fraction : 0.18,
            child: Icon(
              Icons.graphic_eq_rounded,
              size: 20,
              color: tokens.brand,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Text(
              context.tr('recite_loading'),
              style: AppTextStyles.display(context, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

/// The one-time download: full or lite, then fully offline.
class TilawaDownloadCard extends StatelessWidget {
  const TilawaDownloadCard({
    super.key,
    required this.downloading,
    required this.fraction,
    required this.fullSize,
    required this.liteSize,
    required this.onFull,
    required this.onLite,
    required this.onCancel,
  });

  final bool downloading;
  final double fraction;
  final String fullSize;
  final String liteSize;
  final VoidCallback onFull;
  final VoidCallback onLite;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final percent = (fraction * 100).round();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.cloud_download_outlined,
                role: AppIconRole.card,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('recite_download_title'),
                      style: AppTextStyles.display(context, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('recite_x_download_once'),
                      style: AppTextStyles.caption(context, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            context.tr('recite_download_desc'),
            style: AppTextStyles.caption(context),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (downloading)
            Row(
              children: [
                HifzProgressRing(
                  size: 64,
                  strokeWidth: 5,
                  value: fraction,
                  child: Text(
                    localizeDigits(context, '$percent%'),
                    style: AppTextStyles.display(context, fontSize: 14),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Text(
                    context.tr('recite_x_downloading'),
                    style: AppTextStyles.caption(context),
                  ),
                ),
                AppGlassButton(
                  label: context.tr('recite_download_cancel'),
                  style: AppButtonStyle.quiet,
                  onPressed: onCancel,
                ),
              ],
            )
          else ...[
            // The light model first. On a mid-range phone the full one cannot
            // keep up with speech (it falls seconds behind and the page
            // stutters), so it is offered, not recommended.
            _TierOption(
              recommended: true,
              title: context.tr('recite_x_tier_lite'),
              detail: context.tr('recite_x_tier_lite_desc'),
              size: liteSize,
              onTap: onLite,
            ),
            const SizedBox(height: AppSpacing.sm),
            _TierOption(
              recommended: false,
              title: context.tr('recite_x_tier_full'),
              detail: context.tr('recite_x_tier_full_desc'),
              size: fullSize,
              onTap: onFull,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: tokens.inkFaint,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.tr('recite_privacy'),
                    style: AppTextStyles.caption(context, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TierOption extends StatelessWidget {
  const _TierOption({
    required this.recommended,
    required this.title,
    required this.detail,
    required this.size,
    required this.onTap,
  });

  final bool recommended;
  final String title;
  final String detail;
  final String size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tint = recommended ? tokens.brand : tokens.ink;
    return Semantics(
      button: true,
      label: '$title · $size',
      child: Material(
        color: tint.withValues(alpha: recommended ? 0.10 : 0.05),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.sm + 4),
          side: BorderSide(
            color:
                recommended ? tokens.brand.withValues(alpha: 0.5) : tokens.line,
            width: recommended ? 1.2 : 0.8,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.download_rounded,
                    size: 22,
                    color: recommended ? tokens.brand : tokens.inkMuted,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              title,
                              style: AppTextStyles.display(
                                context,
                                fontSize: 15,
                              ),
                            ),
                            if (recommended)
                              _Badge(label: context.tr('recite_x_recommended')),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail,
                          style: AppTextStyles.caption(context, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    size,
                    textDirection: TextDirection.ltr,
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 12.5,
                      color: tokens.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.gold,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppTextStyles.bodyFamily,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: tokens.onGold,
          ),
        ),
      ),
    );
  }
}

/// Something went wrong: a calm message, the engine's own words one tap away,
/// and a way forward.
class TilawaErrorCard extends StatefulWidget {
  const TilawaErrorCard({
    super.key,
    required this.messageKey,
    this.detail,
    this.onRetry,
  });

  final String messageKey;

  /// The engine's detail line (`stage · Name: message`), for bug reports.
  final String? detail;
  final VoidCallback? onRetry;

  @override
  State<TilawaErrorCard> createState() => _TilawaErrorCardState();
}

class _TilawaErrorCardState extends State<TilawaErrorCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final detail = widget.detail;

    return AppCard(
      accent: tokens.danger.withValues(alpha: tokens.isDark ? 0.16 : 0.09),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppIconTile(
                Icons.mic_off_rounded,
                role: AppIconRole.card,
                tone: AppIconTone.danger,
                selected: true,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    context.tr(widget.messageKey),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 15,
                      color: tokens.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (widget.onRetry != null || detail != null) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (widget.onRetry != null)
                  AppGlassButton(
                    label: context.tr('recite_retry'),
                    icon: Icons.refresh_rounded,
                    style: AppButtonStyle.primary,
                    onPressed: widget.onRetry,
                  ),
                if (detail != null)
                  AppGlassButton(
                    label: context.tr('recite_x_details'),
                    icon:
                        _open
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                    style: AppButtonStyle.quiet,
                    onPressed: () => setState(() => _open = !_open),
                  ),
              ],
            ),
          ],
          if (detail != null)
            AnimatedSize(
              duration: AppMotion.base,
              curve: AppMotion.enter,
              alignment: Alignment.topCenter,
              child:
                  _open
                      ? Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: tokens.ink.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: SelectableText(
                                    detail,
                                    textDirection: TextDirection.ltr,
                                    style: AppTextStyles.caption(
                                      context,
                                      fontSize: 11.5,
                                      color: tokens.inkMuted,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: context.tr('recite_x_copy'),
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  icon: Icon(
                                    Icons.copy_rounded,
                                    size: 18,
                                    color: tokens.inkMuted,
                                  ),
                                  onPressed: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: detail),
                                    );
                                    if (context.mounted) {
                                      AppToast.show(
                                        context,
                                        context.tr('copied'),
                                        type: AppToastType.success,
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                      : const SizedBox(width: double.infinity),
            ),
        ],
      ),
    );
  }
}

/// While listening: a calm pulse, the words reached so far, and the engine's
/// delay behind real time.
class TilawaStatusCard extends StatelessWidget {
  const TilawaStatusCard({
    super.key,
    required this.listening,
    required this.reached,
    required this.total,
    required this.lagMs,
    required this.lagHigh,
    this.showProgress = true,
  });

  final bool listening;
  final int reached;
  final int total;

  /// Smoothed engine lag, or null when nothing has been measured.
  final int? lagMs;
  final bool lagHigh;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final value = total == 0 ? 0.0 : (reached / total).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Pulse(active: listening),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  listening
                      ? context.tr('recite_listening')
                      : context.tr('recite_x_idle'),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 14.5,
                    color: listening ? tokens.brand : tokens.inkMuted,
                  ),
                ),
              ),
              if (listening && lagMs != null)
                _LagChip(ms: lagMs!, high: lagHigh),
            ],
          ),
          if (showProgress) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: value),
                    duration: AppMotion.base,
                    curve: AppMotion.enter,
                    builder:
                        (context, v, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          child: LinearProgressIndicator(
                            value: v,
                            minHeight: 6,
                            color: tokens.brand,
                            backgroundColor: tokens.ink.withValues(alpha: 0.08),
                          ),
                        ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  localizeDigits(context, '$reached/$total'),
                  style: AppTextStyles.caption(
                    context,
                    fontSize: 12.5,
                    color: tokens.ink,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.active});

  final bool active;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _Pulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    // Perpetual animation stands down under reduce-motion and `flutter test`.
    final animate =
        widget.active &&
        !isRunningFlutterTest &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate) {
      if (!_c.isAnimating) {
        _c.repeat(reverse: true);
      }
    } else {
      _c.stop();
      _c.value = 0.4;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colour = widget.active ? tokens.brand : tokens.inkFaint;
    return AnimatedBuilder(
      animation: _c,
      builder:
          (context, _) => SizedBox(
            width: 22,
            height: 22,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.active)
                  Container(
                    width: 10 + 12 * _c.value,
                    height: 10 + 12 * _c.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colour.withValues(alpha: 0.22 * (1 - _c.value)),
                    ),
                  ),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colour,
                  ),
                ),
              ],
            ),
          ),
    );
  }
}

class _LagChip extends StatelessWidget {
  const _LagChip({required this.ms, required this.high});

  final int ms;
  final bool high;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final seconds = (ms / 1000).toStringAsFixed(1);
    final colour = high ? tokens.goldInk : tokens.inkMuted;
    return Semantics(
      label: context
          .tr('recite_x_lag')
          .replaceAll('{s}', localizeDigits(context, seconds)),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: (high ? tokens.gold : tokens.ink).withValues(
              alpha: high ? 0.2 : 0.07,
            ),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.speed_rounded, size: 14, color: colour),
                const SizedBox(width: 4),
                Text(
                  context
                      .tr('recite_x_lag')
                      .replaceAll('{s}', localizeDigits(context, seconds)),
                  style: AppTextStyles.caption(
                    context,
                    fontSize: 11.5,
                    color: colour,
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

/// The phone is struggling to keep up: suggest the Lite model. Never switches
/// by itself.
class TilawaLiteHint extends StatelessWidget {
  const TilawaLiteHint({
    super.key,
    required this.onSwitch,
    required this.onDismiss,
  });

  final VoidCallback onSwitch;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return AppCard(
      accent: tokens.gold.withValues(alpha: tokens.isDark ? 0.18 : 0.22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppIconTile(
                Icons.speed_rounded,
                role: AppIconRole.row,
                tone: AppIconTone.accent,
                selected: true,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('recite_x_lag_title'),
                      style: AppTextStyles.display(context, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('recite_x_lag_body'),
                      style: AppTextStyles.caption(
                        context,
                        fontSize: 12.5,
                        color: tokens.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              AppGlassButton(
                label: context.tr('recite_x_not_now'),
                style: AppButtonStyle.quiet,
                onPressed: onDismiss,
              ),
              AppGlassButton(
                label: context.tr('recite_x_use_lite'),
                icon: Icons.bolt_rounded,
                style: AppButtonStyle.primary,
                onPressed: onSwitch,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
