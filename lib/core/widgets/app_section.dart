import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_glass_scope.dart';

/// A section title with an optional control on the far side.
///
/// Every list in the app is introduced the same way, so the eye learns where
/// to look once instead of on every screen.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTrailingTap,
    this.trailingLabel,
  });

  final String title;
  final String? subtitle;

  /// A control — usually a [PillSelector] — shown opposite the title.
  final Widget? trailing;

  /// A plain text action ("see all") used when [trailing] is absent.
  final String? trailingLabel;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // A text action belongs at the far edge of the row, not tucked
          // against the title — so the title takes every pixel it is not
          // using and pushes "see all" out to the margin. A pill selector is
          // different: it needs to share the width, so it stays Flexible.
          _TitleSlot(
            expand: trailing == null && trailingLabel != null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 19,
                    color: tokens.ink,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkFaint,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null)
            // Flexible, not raw: a horizontally scrolling child would
            // otherwise demand its whole intrinsic width from the row.
            Flexible(child: trailing!)
          else if (trailingLabel != null)
            TextButton(
              onPressed: onTrailingTap,
              style: TextButton.styleFrom(
                // Sit flush with the section's own margin rather than floating
                // a button's worth of padding in from it.
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(trailingLabel!),
            ),
        ],
      ),
    );
  }
}

/// Holds the title: greedy when a text action must be pushed to the edge,
/// content-sized when a control has to share the row.
class _TitleSlot extends StatelessWidget {
  const _TitleSlot({required this.expand, required this.child});

  final bool expand;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      expand ? Expanded(child: child) : Flexible(child: child);
}

/// One option in a [PillSelector].
class PillOption<T> {
  const PillOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;

  /// Shown above the label (the package's segment layout), so options with an
  /// icon make the control taller.
  final IconData? icon;
}

/// The filter / mode control: a glass track where the chosen option lifts as a
/// refractive lens that slides and jellies between options.
///
/// ```dart
/// PillSelector<int>(
///   value: _tab,
///   onChanged: (v) => setState(() => _tab = v),
///   options: [
///     PillOption(value: 0, label: context.tr('surahs_tab')),
///     PillOption(value: 1, label: context.tr('juz_tab')),
///   ],
/// )
/// ```
///
/// A drop-in for `SegmentedButton`. It sizes itself to its labels (equal-width
/// segments, like iOS), and switches to a horizontally scrolling track when the
/// labels do not fit the width it is given, so long filter sets never squeeze.
class PillSelector<T> extends StatelessWidget {
  const PillSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.compact = false,
    this.scrollable = true,
  });

  final List<PillOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool compact;

  /// Lets a long set of filters scroll instead of squeezing.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final solid = AppGlass.of(context).isSolid;
    final selectedIndex = options.indexWhere((o) => o.value == value);
    final hasIcons = options.any((o) => o.icon != null);
    final height = hasIcons ? 56.0 : (compact ? 36.0 : 42.0);
    final fontSize = compact ? 12.5 : 13.5;
    final labelPad = compact ? 12.0 : 16.0;

    final selectedStyle = TextStyle(
      fontFamily: AppTextStyles.bodyFamily,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      color: tokens.ink,
    );
    final unselectedStyle = selectedStyle.copyWith(
      fontWeight: FontWeight.w500,
      color: tokens.inkMuted,
    );

    final segments = [
      for (final option in options)
        GlassSegment(
          label: option.label,
          icon: option.icon == null ? null : Icon(option.icon),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Equal-width segments, as wide as the longest label needs.
        final scaler = MediaQuery.textScalerOf(context);
        final direction = Directionality.of(context);
        var longest = 0.0;
        for (final option in options) {
          final painter = TextPainter(
            text: TextSpan(text: option.label, style: selectedStyle),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          longest = math.max(longest, painter.width);
        }
        final segment = longest + labelPad * 2 + 4;
        final natural = segment * options.length + 4;
        final available = constraints.maxWidth;
        final fits = !available.isFinite || natural <= available;

        final Widget control;
        if (fits || !scrollable) {
          control = SizedBox(
            width: fits ? natural : available,
            child: GlassSegmentedControl(
              segments: segments,
              selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
              onSegmentSelected: (i) => onChanged(options[i].value),
              height: height,
              selectedTextStyle: selectedStyle,
              unselectedTextStyle: unselectedStyle,
              backgroundColor: tokens.groundAlt.withValues(alpha: 0.7),
              selectedIconColor: tokens.brand,
              unselectedIconColor: tokens.inkFaint,
              iconSize: 18,
              quality: solid ? GlassQuality.minimal : null,
            ),
          );
        } else {
          // The package's scrollable track keeps its lens in physical (left to
          // right) coordinates and does not mirror for Arabic, so in RTL it is
          // laid out left-to-right with the segments reversed — the first
          // option still ends up at the right edge, and the lens lands on the
          // option that is actually selected.
          final rtl = direction == TextDirection.rtl;
          final count = options.length;
          final shown = rtl ? segments.reversed.toList() : segments;
          final current = selectedIndex < 0 ? 0 : selectedIndex;
          control = SizedBox(
            width: available,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: GlassSegmentedControl.scrollable(
                segments: shown,
                selectedIndex: rtl ? count - 1 - current : current,
                onSegmentSelected:
                    (i) => onChanged(options[rtl ? count - 1 - i : i].value),
                height: height,
                labelPadding: EdgeInsets.symmetric(horizontal: labelPad),
                selectedTextStyle: selectedStyle,
                unselectedTextStyle: unselectedStyle,
                backgroundColor: tokens.groundAlt.withValues(alpha: 0.7),
                selectedIconColor: tokens.brand,
                unselectedIconColor: tokens.inkFaint,
                iconSize: 18,
                quality: solid ? GlassQuality.minimal : null,
              ),
            ),
          );
        }
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: control,
        );
      },
    );
  }
}

/// New-code alias for [PillSelector]: the shared glass segmented control.
typedef AppSegmentedControl<T> = PillSelector<T>;

/// New-code alias for [PillOption].
typedef AppSegment<T> = PillOption<T>;

/// A single sentence telling the user what to do next.
///
/// Used where a number alone is not an instruction — the compass being the
/// clearest case: "257°" means nothing, "turn 135° left" means everything.
class HintPill extends StatelessWidget {
  const HintPill({
    super.key,
    required this.text,
    this.icon,
    this.tone = HintTone.neutral,
  });

  final String text;
  final IconData? icon;
  final HintTone tone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    final (background, foreground) = switch (tone) {
      HintTone.neutral => (tokens.surface, tokens.inkMuted),
      HintTone.accent => (
        tokens.gold.withValues(alpha: 0.16),
        tokens.isDark ? tokens.goldBright : tokens.gold,
      ),
      HintTone.success => (tokens.brand.withValues(alpha: 0.16), tokens.brand),
    };

    return AnimatedContainer(
      duration: AppMotion.base,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadii.pillAll,
        boxShadow:
            tone == HintTone.neutral ? AppShadows.soft(tokens.ink) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: AppSpacing.sm),
          ],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTextStyles.bodyFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum HintTone { neutral, accent, success }

/// A borderless icon action, for rows of verse tools.
///
/// Two things here are about the hand rather than the eye.
///
/// The box is never smaller than [minTarget] however small the glyph inside
/// it is. Drawn from the icon outwards it came to 34 by 34 — and on the surah
/// rows it sat directly beside a 48px button of a different function, one of
/// which starts a recitation. A target under 48 is measured against a steady
/// adult finger; it is not the finger this app is most often used by.
///
/// And the tint was `inkFaint`, the colour of secondary *text*. These are live
/// controls, not footnotes, so they take the colour of muted ink instead: a
/// button that reads as a caption gets treated as one.
class GhostIconButton extends StatelessWidget {
  const GhostIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.active = false,
    this.size = 18,
    this.color,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool active;
  final double size;

  /// The glyph's colour when it is not [active]; for a button lying on a photo,
  /// where the theme's muted ink would vanish.
  final Color? color;

  /// The smallest a touch target may be, in either direction.
  static const double minTarget = 48;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    final button = Material(
      color: Colors.transparent,
      child: InkResponse(
        onTap: onTap,
        radius: minTarget / 2,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: minTarget,
            minHeight: minTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Icon(
                icon,
                size: size,
                color: active ? tokens.brand : (color ?? tokens.inkMuted),
              ),
            ),
          ),
        ),
      ),
    );

    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
