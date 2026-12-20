import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../utils/arabic_numerals.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_cards.dart';
import '../widgets/app_controls.dart';
import '../widgets/app_overlays.dart';
import '../widgets/app_section.dart';
import 'share_photos.dart';
import 'share_style.dart';

/// Which of the shared options a surface offers.
///
/// Every surface gets the same panel; what it has no use for is hidden rather
/// than disabled, so nobody hunts for a switch that does nothing.
class ShareOptions {
  const ShareOptions({
    this.ratios = ShareRatio.stills,
    this.layouts = ShareLayout.values,
    this.fonts = true,
    this.fontSize = true,
    this.translation = false,
    this.source = false,
    this.ornament = false,
    this.mark = true,
    this.count = false,
    this.westernDigits = false,
    this.extra = const [],
  });

  final List<ShareRatio> ratios;
  final List<ShareLayout> layouts;
  final bool fonts;
  final bool fontSize;
  final bool translation;
  final bool source;
  final bool ornament;
  final bool mark;
  final bool count;
  final bool westernDigits;

  /// Surface-specific controls, built with the style as it is now.
  final List<
    Widget Function(
      BuildContext context,
      ShareStyle style,
      ValueChanged<ShareStyle> change,
    )
  >
  extra;
}

/// The "how it looks" panel: layout, shape, type, legibility, photo and the
/// toggles. Changes apply live and are reported through [onChanged]; the sheet
/// has no Apply button because the card behind it already shows the result.
class ShareOptionsSheet {
  ShareOptionsSheet._();

  static Future<void> show(
    BuildContext context, {
    required ShareStyle Function() read,
    required ValueChanged<ShareStyle> onChanged,
    required ShareOptions options,
    bool layoutMatters = true,
  }) {
    return AppSheet.show<void>(
      context: context,
      title: context.tr('share_options'),
      builder:
          (sheetContext) => StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              void change(ShareStyle next) {
                onChanged(next);
                setSheetState(() {});
              }

              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.66,
                ),
                child: SingleChildScrollView(
                  child: ShareOptionsBody(
                    style: read(),
                    options: options,
                    onChanged: change,
                    layoutMatters: layoutMatters,
                  ),
                ),
              );
            },
          ),
    );
  }
}

class ShareOptionsBody extends StatelessWidget {
  const ShareOptionsBody({
    super.key,
    required this.style,
    required this.options,
    required this.onChanged,
    this.layoutMatters = true,
  });

  final ShareStyle style;
  final ShareOptions options;
  final ValueChanged<ShareStyle> onChanged;
  final bool layoutMatters;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isPhoto = style.background.isPhoto;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';

    Widget heading(String key) => Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.xs,
        top: AppSpacing.md,
        bottom: AppSpacing.sm,
      ),
      child: Text(
        context.tr(key),
        style: AppTextStyles.caption(
          context,
          color: tokens.inkMuted,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );

    String percent(double value) {
      final text = '${(value * 100).round()}%';
      return arabic ? toArabicDigits(text) : text;
    }

    Widget sliderRow({
      required String labelKey,
      required String display,
      required double value,
      required double min,
      required double max,
      required ValueChanged<double> onSlide,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Text(
                context.tr(labelKey),
                style: AppTextStyles.body(
                  context,
                  fontSize: 13.5,
                  color: tokens.ink,
                ),
              ),
            ),
            Expanded(
              child: AppSlider(
                value: value,
                min: min,
                max: max,
                onChanged: onSlide,
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                display,
                textAlign: TextAlign.end,
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ),
          ],
        ),
      );
    }

    Widget toggle(String key, bool value, ShareStyle Function(bool) apply) {
      return AppSwitchTile(
        title: context.tr(key),
        value: value,
        onChanged: (v) => onChanged(apply(v)),
      );
    }

    final toggles = <Widget>[
      if (options.translation)
        toggle(
          'share_show_translation',
          style.showTranslation,
          (v) => style.copyWith(showTranslation: v),
        ),
      if (options.source)
        toggle(
          'share_show_source',
          style.showSource,
          (v) => style.copyWith(showSource: v),
        ),
      if (options.ornament)
        toggle(
          'share_show_ornament',
          style.showOrnament,
          (v) => style.copyWith(showOrnament: v),
        ),
      if (options.count)
        toggle(
          'share_show_count',
          style.showCount,
          (v) => style.copyWith(showCount: v),
        ),
      if (options.mark)
        toggle(
          'share_show_mark',
          style.showMark,
          (v) => style.copyWith(showMark: v),
        ),
      if (options.westernDigits)
        toggle(
          'share_western_digits',
          style.westernDigits,
          (v) => style.copyWith(westernDigits: v),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final build in options.extra) build(context, style, onChanged),
        if (layoutMatters && options.layouts.length > 1) ...[
          heading('share_layout'),
          PillSelector<ShareLayout>(
            value: style.layout,
            onChanged: (v) => onChanged(style.copyWith(layout: v)),
            options: [
              for (final layout in options.layouts)
                PillOption(value: layout, label: context.tr(layout.labelKey)),
            ],
          ),
        ],
        if (options.ratios.length > 1) ...[
          heading('share_ratio'),
          PillSelector<ShareRatio>(
            value:
                options.ratios.contains(style.ratio)
                    ? style.ratio
                    : options.ratios.first,
            onChanged: (v) => onChanged(style.copyWith(ratio: v)),
            options: [
              for (final ratio in options.ratios)
                PillOption(value: ratio, label: ratio.label),
            ],
          ),
        ],
        if (options.fonts) ...[
          heading('share_font'),
          PillSelector<ShareFont>(
            value: style.font,
            onChanged: (v) => onChanged(style.copyWith(font: v)),
            options: [
              for (final font in ShareFont.values)
                PillOption(value: font, label: context.tr(font.labelKey)),
            ],
          ),
        ],
        if (options.fontSize) ...[
          heading('share_text_size'),
          AppSettingsSection(
            children: [
              AppSwitchTile(
                title: context.tr('share_size_auto'),
                value: style.fontSize == null,
                onChanged:
                    (auto) => onChanged(
                      auto
                          ? style.copyWith(autoFontSize: true)
                          : style.copyWith(fontSize: 64),
                    ),
              ),
            ],
          ),
          if (style.fontSize != null)
            sliderRow(
              labelKey: 'share_text_size',
              display: '${style.fontSize!.round()}',
              value: style.fontSize!,
              min: ShareStyle.minFontSize,
              max: ShareStyle.maxFontSize,
              onSlide: (v) => onChanged(style.copyWith(fontSize: v)),
            ),
        ],
        heading('share_text_colour'),
        PillSelector<int>(
          value: style.ink == null ? 0 : (style.ink!.index + 1),
          onChanged:
              (v) => onChanged(
                v == 0
                    ? style.copyWith(autoInk: true)
                    : style.copyWith(ink: ShareInk.values[v - 1]),
              ),
          options: [
            PillOption(value: 0, label: context.tr('share_auto')),
            PillOption(value: 1, label: context.tr('share_ink_light')),
            PillOption(value: 2, label: context.tr('share_ink_dark')),
          ],
        ),
        if (isPhoto) ...[
          heading('share_photo'),
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              children: [
                sliderRow(
                  labelKey: 'share_scrim',
                  display:
                      style.scrim == 1
                          ? context.tr('share_auto')
                          : percent(style.scrim),
                  value: style.scrim,
                  min: 0,
                  max: ShareStyle.maxScrim,
                  onSlide:
                      (v) => onChanged(
                        style.copyWith(scrim: (v - 1).abs() < 0.04 ? 1 : v),
                      ),
                ),
                sliderRow(
                  labelKey: 'share_blur',
                  display: style.blur.round().toString(),
                  value: style.blur,
                  min: 0,
                  max: ShareStyle.maxBlur,
                  onSlide: (v) => onChanged(style.copyWith(blur: v)),
                ),
                sliderRow(
                  labelKey: 'share_zoom',
                  display: '×${style.photoZoom.toStringAsFixed(1)}',
                  value: style.photoZoom,
                  min: 1,
                  max: ShareStyle.maxZoom,
                  onSlide: (v) => onChanged(style.copyWith(photoZoom: v)),
                ),
                sliderRow(
                  labelKey: 'share_pos_x',
                  display: '',
                  value: style.photoX,
                  min: -1,
                  max: 1,
                  onSlide: (v) => onChanged(style.copyWith(photoX: v)),
                ),
                sliderRow(
                  labelKey: 'share_pos_y',
                  display: '',
                  value: style.photoY,
                  min: -1,
                  max: 1,
                  onSlide: (v) => onChanged(style.copyWith(photoY: v)),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppGlassButton(
                    style: AppButtonStyle.quiet,
                    icon: Icons.center_focus_strong_rounded,
                    label: context.tr('share_photo_reset'),
                    onPressed:
                        () => onChanged(
                          style.copyWith(
                            photoX: 0,
                            photoY: 0,
                            photoZoom: 1,
                            blur: 0,
                            scrim: 1,
                          ),
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (toggles.isNotEmpty) ...[
          heading('share_show'),
          AppSettingsSection(children: toggles),
        ],
      ],
    );
  }
}
