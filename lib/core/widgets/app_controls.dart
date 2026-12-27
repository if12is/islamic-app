import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_cards.dart';
import 'app_glass_scope.dart';
import 'app_icon_tile.dart';

/// A glass switch — a drop-in for `Switch` / `Switch.adaptive`.
///
/// ```dart
/// AppSwitch(value: _on, onChanged: (v) => setState(() => _on = v))
/// ```
///
/// At rest it is flat and costs nothing; the refractive lens appears only
/// under the finger. Safe inside an `AppCard` or an [AppSettingsSection].
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;

  /// `null` disables it.
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return GlassSwitch(
      value: value,
      onChanged: onChanged,
      useOwnLayer: true,
      activeColor: tokens.brand,
      semanticLabel: semanticLabel,
    );
  }
}

/// A glass slider — a drop-in for `Slider`.
///
/// ```dart
/// AppSlider(value: _size, min: 14, max: 32, onChanged: (v) => setState(() => _size = v))
/// ```
class AppSlider extends StatelessWidget {
  const AppSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.onChangeEnd,
    this.label,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;
  final int? divisions;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return GlassSlider(
      value: value.clamp(min, max),
      min: min,
      max: max,
      divisions: divisions,
      label: label,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
      useOwnLayer: true,
      activeColor: tokens.brand,
      inactiveColor: tokens.groundAlt,
    );
  }
}

/// A progress indicator in the glass style — a drop-in for
/// `CircularProgressIndicator` / `LinearProgressIndicator`.
///
/// ```dart
/// const AppProgress.circular()               // indeterminate spinner
/// AppProgress.linear(value: 0.4)             // determinate bar
/// ```
class AppProgress extends StatelessWidget {
  const AppProgress.circular({super.key, this.value, this.size = 22})
    : _linear = false,
      height = 4,
      minWidth = 200;

  const AppProgress.linear({
    super.key,
    this.value,
    this.height = 6,
    this.minWidth = 200,
  }) : _linear = true,
       size = 22;

  final double? value;
  final double size;
  final double height;
  final double minWidth;
  final bool _linear;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _linear
        ? GlassProgressIndicator.linear(
          value: value,
          height: height,
          minWidth: minWidth,
          color: tokens.brand,
          backgroundColor: tokens.groundAlt,
        )
        : GlassProgressIndicator.circular(
          value: value,
          size: size,
          color: tokens.brand,
        );
  }
}

/// Lets the glass below read the backdrop once between it rather than once
/// each, which is most of what a row of [AppChip]s costs while its page moves.
///
/// Only for surfaces that never overlap each other.
class AppGlassGroup extends StatelessWidget {
  const AppGlassGroup({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GlassBackdropGroup(child: child);
}

/// A selectable capsule — a drop-in for `FilterChip` / `ChoiceChip`.
///
/// ```dart
/// AppChip(label: 'Meccan', selected: _meccan, onChanged: (v) => setState(() => _meccan = v))
/// ```
///
/// Glass when it floats on the page, flat inside a card or sheet (it inherits
/// that automatically).
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final bool selected;

  /// `null` disables the chip.
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return GlassToggle.button(
      value: selected,
      onChanged: onChanged,
      label: label,
      icon: icon == null ? null : Icon(icon),
      activeColor: tokens.brand,
      foregroundColor: tokens.ink,
      activeForegroundColor:
          tokens.isDark ? tokens.ground : tokens.surfaceRaised,
      labelStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      minHeight: 36,
      surfaceStyle:
          AppGlass.of(context).isSolid ? GlassSurfaceStyle.solid : null,
    );
  }
}

/// A horizontal row of [AppChip]s that runs edge to edge.
///
/// Put it where no side padding surrounds it and pass the page's side padding
/// as [gutter]: the first and last chips line up with the page at rest, and the
/// row scrolls right up to both edges. Nothing is clipped, so a chip may stretch
/// while pressed, and the row is as tall as its chips at any text size. The chip
/// at [selectedIndex] is brought into view when the row opens and when the
/// choice changes.
class AppChipRow extends StatefulWidget {
  const AppChipRow({
    super.key,
    required this.children,
    required this.selectedIndex,
    this.gutter = AppSpacing.page,
  });

  final List<Widget> children;
  final int selectedIndex;
  final double gutter;

  @override
  State<AppChipRow> createState() => _AppChipRowState();
}

class _AppChipRowState extends State<AppChipRow> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _selected = GlobalKey();

  /// The reader has scrolled the row by hand since the choice last changed, so
  /// a rebuild must not pull it back.
  bool _dragged = false;

  @override
  void initState() {
    super.initState();
    _revealSelected();
  }

  @override
  void didUpdateWidget(AppChipRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _dragged = false;
      _revealSelected(animate: true);
    } else if (!_dragged) {
      // Chips can grow after the first frame (an icon arriving), pushing the
      // chosen one back out of sight.
      _revealSelected();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Bring the chosen chip into view, only if it is not already wholly inside the
  /// gutters: a chip under the finger must not move when it is tapped.
  void _revealSelected({bool animate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) {
        return;
      }
      final chip = _selected.currentContext?.findRenderObject();
      final row = context.findRenderObject();
      if (chip is! RenderBox || row is! RenderBox) {
        return;
      }
      final left = chip.localToGlobal(Offset.zero, ancestor: row).dx;
      final room = row.size.width - widget.gutter * 2;
      if (left >= widget.gutter - 0.5 &&
          left + chip.size.width <= widget.gutter + room + 0.5) {
        return;
      }
      final viewport = RenderAbstractViewport.of(chip);
      final position = _controller.position;
      // Centred; one too wide for that (very large text) shows from its start.
      final wanted =
          chip.size.width <= room
              ? viewport.getOffsetToReveal(chip, 0.5).offset
              : viewport.getOffsetToReveal(chip, 0).offset - widget.gutter;
      final target = wanted.clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (animate && !MediaQuery.disableAnimationsOf(context)) {
        position.animateTo(
          target,
          duration: AppMotion.base,
          curve: AppMotion.enter,
        );
      } else {
        position.jumpTo(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollStartNotification>(
      onNotification: (notification) {
        if (notification.dragDetails != null) {
          _dragged = true;
        }
        return false;
      },
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: EdgeInsets.symmetric(
          horizontal: widget.gutter,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            for (final (index, child) in widget.children.indexed) ...[
              if (index > 0) const SizedBox(width: AppSpacing.sm),
              index == widget.selectedIndex
                  ? KeyedSubtree(key: _selected, child: child)
                  : child,
            ],
          ],
        ),
      ),
    );
  }
}

/// One row — a drop-in for `ListTile`.
///
/// Flat, so it is safe in any scrolling list; put several in an
/// [AppSettingsSection] for the grouped-card look.
///
/// ```dart
/// AppListTile(
///   icon: Icons.language_rounded,
///   title: context.tr('language'),
///   subtitle: 'العربية',
///   onTap: _pickLanguage,
/// )
/// ```
class AppListTile extends StatelessWidget {
  const AppListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.chevron = false,
    this.dense = false,
  });

  final String title;
  final String? subtitle;

  /// A tinted icon tile, in the shared icon style. Ignored when [leading] is
  /// given.
  final IconData? icon;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Paints the title in the danger colour (delete, sign out…).
  final bool destructive;

  /// Adds the trailing chevron that says "this opens something".
  final bool chevron;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    final leadWidget =
        leading ??
        (icon == null
            ? null
            : AppIconTile(
              icon!,
              role: AppIconRole.row,
              tone: destructive ? AppIconTone.danger : AppIconTone.neutral,
            ));

    return MergeSemantics(
      child: InkWell(
        onTap:
            onTap == null
                ? null
                : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: dense ? AppSpacing.sm + 2 : AppSpacing.md,
          ),
          child: Row(
            children: [
              if (leadWidget != null) ...[
                leadWidget,
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                        color: destructive ? tokens.danger : tokens.ink,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppTextStyles.caption(
                          context,
                          color: tokens.inkFaint,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.md),
                trailing!,
              ],
              if (chevron) ...[
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: tokens.inkFaint,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A row with a switch — a drop-in for `SwitchListTile`.
///
/// ```dart
/// AppSwitchTile(
///   title: context.tr('notifications'),
///   subtitle: context.tr('settings'),
///   value: _on,
///   onChanged: (v) => setState(() => _on = v),
/// )
/// ```
class AppSwitchTile extends StatelessWidget {
  const AppSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return AppListTile(
      title: title,
      subtitle: subtitle,
      icon: icon,
      leading: leading,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: AppSwitch(
        value: value,
        onChanged: onChanged,
        semanticLabel: title,
      ),
    );
  }
}

/// A grouped card of rows with hairline dividers — the inset-grouped list of
/// Settings.
///
/// ```dart
/// AppSettingsSection(
///   header: context.tr('appearance'),
///   children: [
///     AppSwitchTile(title: …, value: …, onChanged: …),
///     AppListTile(title: …, chevron: true, onTap: …),
///   ],
/// )
/// ```
///
/// Flat (an `AppCard`), so any number of them can share a screen for free.
class AppSettingsSection extends StatelessWidget {
  const AppSettingsSection({
    super.key,
    required this.children,
    this.header,
    this.footer,
  });

  final List<Widget> children;
  final String? header;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.lg,
                bottom: AppSpacing.sm,
              ),
              child: Text(
                header!,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12.5,
                  color: tokens.inkMuted,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: AppSpacing.lg,
                      endIndent: AppSpacing.lg,
                      color: tokens.line.withValues(alpha: 0.6),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.lg,
                end: AppSpacing.lg,
                top: AppSpacing.sm,
              ),
              child: Text(
                footer!,
                style: AppTextStyles.caption(context, color: tokens.inkFaint),
              ),
            ),
        ],
      ),
    );
  }
}

/// A glass text field — a drop-in for `TextField` in forms.
///
/// Flat inside cards and sheets (automatic), glass on the page platter.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.minLines,
    this.autofocus = false,
    this.obscureText = false,
    this.prefixIcon,
    this.enabled = true,
    this.focusNode,
    this.inputFormatters,
  });

  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int? maxLines;
  final int? minLines;
  final bool autofocus;
  final bool obscureText;
  final IconData? prefixIcon;
  final bool enabled;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return GlassTextField(
      controller: controller,
      focusNode: focusNode,
      placeholder: hintText,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLines: obscureText ? 1 : (maxLines ?? 6),
      minLines: minLines,
      autofocus: autofocus,
      obscureText: obscureText,
      enabled: enabled,
      inputFormatters: inputFormatters,
      prefixIcon:
          prefixIcon == null
              ? null
              : Icon(prefixIcon, size: 20, color: tokens.inkFaint),
      shape: const LiquidRoundedSuperellipse(borderRadius: 18),
      textStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontSize: 15,
        color: tokens.ink,
      ),
      placeholderStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontSize: 14.5,
        color: tokens.inkFaint,
      ),
      surfaceStyle:
          AppGlass.of(context).isSolid ? GlassSurfaceStyle.solid : null,
      color: AppGlass.of(context).isSolid ? tokens.surfaceRaised : null,
    );
  }
}
