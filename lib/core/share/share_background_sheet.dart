import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_overlays.dart';
import '../widgets/app_section.dart';
import 'share_background.dart';
import 'share_painters.dart';
import 'share_palette.dart';
import 'share_photos.dart';

/// The one background picker every sharing surface opens: photographs, plain
/// colours and patterns, each as a thumbnail you judge by looking.
class ShareBackgroundSheet {
  ShareBackgroundSheet._();

  /// Returns the chosen background, or null if the sheet was dismissed.
  ///
  /// [allowClassic] adds the imsakiya's old arch-and-lanterns ground.
  static Future<ShareBackground?> show(
    BuildContext context, {
    required ShareBackground current,
    bool allowClassic = false,
  }) {
    return AppSheet.show<ShareBackground>(
      context: context,
      title: context.tr('share_background'),
      builder:
          (sheetContext) => ShareBackgroundPicker(
            current: current,
            allowClassic: allowClassic,
            onPicked: (value) => Navigator.of(sheetContext).pop(value),
          ),
    );
  }
}

/// The picker's body: three tabs over a thumbnail grid.
class ShareBackgroundPicker extends StatefulWidget {
  const ShareBackgroundPicker({
    super.key,
    required this.current,
    required this.onPicked,
    this.allowClassic = false,
  });

  final ShareBackground current;
  final ValueChanged<ShareBackground> onPicked;
  final bool allowClassic;

  @override
  State<ShareBackgroundPicker> createState() => _ShareBackgroundPickerState();
}

class _ShareBackgroundPickerState extends State<ShareBackgroundPicker> {
  late int _tab = switch (widget.current.kind) {
    ShareBackgroundKind.photo => 0,
    ShareBackgroundKind.simple => 1,
    ShareBackgroundKind.pattern => 2,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PillSelector<int>(
          value: _tab,
          onChanged: (value) => setState(() => _tab = value),
          options: [
            PillOption(value: 0, label: context.tr('share_tab_photos')),
            PillOption(value: 1, label: context.tr('share_tab_simple')),
            PillOption(value: 2, label: context.tr('share_tab_patterns')),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.58,
          ),
          child: SingleChildScrollView(
            child: switch (_tab) {
              0 => _photos(context),
              1 => _simples(context),
              _ => _patterns(context),
            },
          ),
        ),
      ],
    );
  }

  int _columns(double width) => width >= 420 ? 5 : (width >= 300 ? 4 : 3);

  Widget _photos(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columns(constraints.maxWidth);
        const gap = AppSpacing.sm;
        final tile = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final group in SharePhotoGroup.values)
              if (SharePhotos.all.any((p) => p.group == group)) ...[
                Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.sm,
                    bottom: AppSpacing.xs,
                  ),
                  child: Text(
                    context.tr(group.labelKey),
                    style: AppTextStyles.caption(
                      context,
                      color: context.tokens.inkMuted,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final photo in SharePhotos.all.where(
                      (p) => p.group == group,
                    ))
                      _Thumb(
                        width: tile,
                        height: tile * 1.3,
                        selected:
                            widget.current == ShareBackground.photo(photo.code),
                        label: photo.name(arabic),
                        onTap:
                            () => widget.onPicked(
                              ShareBackground.photo(photo.code),
                            ),
                        child: Image.asset(
                          photo.asset,
                          fit: BoxFit.cover,
                          cacheWidth: 240,
                          gaplessPlayback: true,
                          errorBuilder:
                              (_, _, _) =>
                                  ColoredBox(color: photo.averageColour),
                        ),
                      ),
                  ],
                ),
              ],
          ],
        );
      },
    );
  }

  Widget _simples(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columns(constraints.maxWidth);
        const gap = AppSpacing.sm;
        final tile = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final simple in kShareSimples)
              _Thumb(
                width: tile,
                height: tile * 1.3,
                selected: widget.current == ShareBackground.simple(simple.id),
                label: simple.name(arabic),
                onTap: () => widget.onPicked(ShareBackground.simple(simple.id)),
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: simple.gradient),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _patterns(BuildContext context) {
    final patterns = [
      for (final p in SharePattern.values)
        if (p != SharePattern.classic) p,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.sm;
        final columns = ShareColorway.values.length;
        final tile = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final pattern in patterns) ...[
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.xs,
                ),
                child: Text(
                  context.tr(pattern.labelKey),
                  style: AppTextStyles.caption(
                    context,
                    color: context.tokens.inkMuted,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Row(
                children: [
                  for (final colourway in ShareColorway.values) ...[
                    if (colourway != ShareColorway.values.first)
                      const SizedBox(width: gap),
                    _Thumb(
                      width: tile,
                      height: tile,
                      selected:
                          widget.current ==
                          ShareBackground.pattern(pattern, colourway),
                      label: context.tr(colourway.labelKey),
                      onTap:
                          () => widget.onPicked(
                            ShareBackground.pattern(pattern, colourway),
                          ),
                      child: SharePatternSwatch(
                        pattern: pattern,
                        colourway: colourway,
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (widget.allowClassic) ...[
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.xs,
                ),
                child: Text(
                  context.tr(SharePattern.classic.labelKey),
                  style: AppTextStyles.caption(
                    context,
                    color: context.tokens.inkMuted,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              _Thumb(
                width: tile,
                height: tile * 1.3,
                selected:
                    widget.current ==
                    const ShareBackground.pattern(
                      SharePattern.classic,
                      ShareColorway.ivory,
                    ),
                label: context.tr('share_pattern_classic_short'),
                onTap:
                    () => widget.onPicked(
                      const ShareBackground.pattern(
                        SharePattern.classic,
                        ShareColorway.ivory,
                      ),
                    ),
                child: const FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: 540,
                    height: 700,
                    child: CustomPaint(painter: ShareClassicPainter()),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A pattern over its colourway, for a thumbnail.
class SharePatternSwatch extends StatelessWidget {
  const SharePatternSwatch({
    super.key,
    required this.pattern,
    required this.colourway,
  });

  final SharePattern pattern;
  final ShareColorway colourway;

  @override
  Widget build(BuildContext context) {
    final style = ShareColorwayStyle.of(colourway);
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: 540,
        height: 540,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: style.gradient),
          child: CustomPaint(
            painter: SharePatternPainter(
              pattern: pattern,
              stroke: style.stroke,
              // Thumbnails are small: a stronger line than the card's own.
              opacity: (style.opacity * 1.8).clamp(0.0, 1.0),
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.width,
    required this.height,
    required this.selected,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final double width;
  final double height;
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox(
        width: width,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.sm + 2),
                  border: Border.all(
                    color: selected ? tokens.brand : Colors.transparent,
                    width: 3,
                  ),
                ),
                padding: const EdgeInsets.all(2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.sm - 2),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      child,
                      if (selected)
                        Align(
                          alignment: AlignmentDirectional.topEnd,
                          child: Container(
                            margin: const EdgeInsets.all(4),
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: tokens.brand,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 11,
                  color: selected ? tokens.brand : tokens.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
