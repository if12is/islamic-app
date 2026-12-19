import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    as lg
    show GlassSurfaceStyle, InheritedGlassSurfaceStyle;
import 'package:screenshot/screenshot.dart';

import '../localization/app_localizations.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../utils/app_logger.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_controls.dart';
import '../widgets/app_overlays.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/app_section.dart';
import '../widgets/glass_container.dart';
import 'share_background.dart';
import 'share_background_sheet.dart';
import 'share_capture.dart';
import 'share_options_sheet.dart';
import 'share_style.dart';

/// One picture a studio can export.
class ShareStudioCard {
  const ShareStudioCard({
    required this.fileName,
    required this.build,
    this.size,
    this.label,
  });

  /// `ayah_94_5.png`.
  final String fileName;

  /// The card at export size. Gets the studio's current style.
  final Widget Function(BuildContext context, ShareStyle style) build;

  /// Export size; null for a card whose height follows its content.
  final Size? size;

  /// Tab label when a studio holds several cards.
  final String? label;
}

/// The page every still-image surface shares: the card, big, with a strip of
/// controls under it. A surface supplies what is *on* the card; this supplies
/// how it looks, the picker, the options panel, and the share / save buttons.
class ShareStudio extends StatefulWidget {
  const ShareStudio({
    super.key,
    required this.titleKey,
    required this.style,
    required this.onStyleChanged,
    required this.options,
    required this.cards,
    this.chips = const [],
    this.header,
    this.allowClassic = false,
    this.layoutMatters = true,
    this.bottomNote,
    this.busy = false,
  });

  final String titleKey;
  final ShareStyle style;
  final ValueChanged<ShareStyle> onStyleChanged;
  final ShareOptions options;
  final List<ShareStudioCard> cards;

  /// Surface-specific chips placed before the shared ones.
  final List<Widget> chips;

  /// Something above the preview (a mode selector).
  final Widget? header;
  final bool allowClassic;
  final bool layoutMatters;
  final String? bottomNote;

  /// The surface is still preparing the card (a translation loading).
  final bool busy;

  @override
  State<ShareStudio> createState() => _ShareStudioState();
}

enum _Export { share, save }

class _ShareStudioState extends State<ShareStudio> {
  final GlobalKey _boundary = GlobalKey();
  int _card = 0;
  bool _busy = false;
  _Export? _active;

  // Pinch / drag on the picture.
  double _baseZoom = 1;

  ShareStyle get _style => widget.style;
  ShareStudioCard get _current =>
      widget.cards[math.min(_card, widget.cards.length - 1)];

  void _toast(String key, {AppToastType type = AppToastType.error}) {
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      context.tr(key),
      type: type,
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _pickBackground() async {
    final chosen = await ShareBackgroundSheet.show(
      context,
      current: _style.background,
      allowClassic: widget.allowClassic,
    );
    if (chosen != null) {
      widget.onStyleChanged(_style.withBackground(chosen));
    }
  }

  Future<void> _openOptions() => ShareOptionsSheet.show(
    context,
    read: () => widget.style,
    onChanged: widget.onStyleChanged,
    options: widget.options,
    layoutMatters: widget.layoutMatters,
  );

  Future<void> _pickLayout() async {
    final chosen = await _choose<ShareLayout>(
      titleKey: 'share_layout',
      options: [
        for (final layout in widget.options.layouts)
          (layout, context.tr(layout.labelKey)),
      ],
      selected: _style.layout,
    );
    if (chosen != null) {
      widget.onStyleChanged(_style.copyWith(layout: chosen));
    }
  }

  Future<void> _pickRatio() async {
    final chosen = await _choose<ShareRatio>(
      titleKey: 'share_ratio',
      options: [
        for (final ratio in widget.options.ratios)
          (ratio, '${ratio.label} · ${ratio.width}×${ratio.height}'),
      ],
      selected: _style.ratio,
    );
    if (chosen != null) {
      widget.onStyleChanged(_style.copyWith(ratio: chosen));
    }
  }

  Future<T?> _choose<T>({
    required String titleKey,
    required List<(T, String)> options,
    required T selected,
  }) {
    return AppSheet.show<T>(
      context: context,
      title: context.tr(titleKey),
      builder:
          (sheetContext) => AppSettingsSection(
            children: [
              for (final (value, label) in options)
                AppListTile(
                  title: label,
                  trailing:
                      value == selected
                          ? Icon(
                            Icons.check_rounded,
                            color: sheetContext.tokens.brand,
                          )
                          : null,
                  onTap: () => Navigator.of(sheetContext).pop(value),
                ),
            ],
          ),
    );
  }

  // ----------------------------------------------------------------- export

  Future<Map<String, Uint8List>?> _render() async {
    final cards = widget.cards;
    if (cards.length == 1) {
      // A photograph that is still decoding would be drawn as its flat
      // average colour; wait for it, and for the frame that shows it.
      final photo = _style.background.photo;
      if (photo != null && mounted) {
        await ShareCapture.precachePhoto(context, photo.image);
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      final bytes = await ShareCapture.png(_boundary);
      return bytes == null ? null : {cards.first.fileName: bytes};
    }
    // Several pictures: draw each off-screen at its own size.
    final out = <String, Uint8List>{};
    final photo = _style.background.photo;
    if (photo != null && mounted) {
      await ShareCapture.precachePhoto(context, photo.image);
    }
    for (final card in cards) {
      final size = card.size;
      if (size == null || !mounted) {
        return null;
      }
      final bytes = await ScreenshotController().captureFromWidget(
        Builder(builder: (context) => card.build(context, _style)),
        targetSize: size,
        pixelRatio: 1,
        delay: const Duration(milliseconds: 160),
      );
      out[card.fileName] = bytes;
    }
    return out;
  }

  Future<void> _export(_Export action) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _active = action;
    });
    try {
      final files = await _render();
      if (files == null || files.isEmpty) {
        _toast('share_failed');
        return;
      }
      if (action == _Export.share) {
        final ok =
            files.length == 1
                ? await ShareCapture.shareImage(
                  files.values.first,
                  files.keys.first,
                )
                : await ShareCapture.shareImages(files);
        if (!ok) {
          _toast('share_failed');
        }
      } else {
        var saved = true;
        for (final entry in files.entries) {
          saved =
              await ShareCapture.save(entry.value, entry.key) != null && saved;
        }
        if (saved) {
          _toast('azkar_share_saved', type: AppToastType.success);
        } else if (mounted) {
          // No writable folder (some Android versions): hand it to the share
          // sheet instead, so the picture is never lost.
          await ShareCapture.shareImages(files);
        }
      }
    } catch (error, stack) {
      AppLogger.error('Share export failed', error, stack);
      _toast('share_failed');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _active = null;
        });
      }
    }
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final card = _current;
    final style = _style;
    final scrolls = card.size == null;

    Widget preview;
    final cardWidget = RepaintBoundary(
      key: _boundary,
      child: card.build(context, style),
    );
    if (scrolls) {
      preview = SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.page,
          vertical: AppSpacing.sm,
        ),
        child: ClipRRect(
          borderRadius: AppRadii.mdAll,
          child: FittedBox(fit: BoxFit.fitWidth, child: cardWidget),
        ),
      );
    } else {
      final size = card.size!;
      preview = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.page,
          vertical: AppSpacing.sm,
        ),
        child: Center(
          child: AspectRatio(
            aspectRatio: size.width / size.height,
            child: LayoutBuilder(
              builder:
                  (context, constraints) => GestureDetector(
                    onScaleStart: (_) => _baseZoom = style.photoZoom,
                    onScaleUpdate:
                        style.background.isPhoto
                            ? (d) {
                              final w = math.max(1.0, constraints.maxWidth);
                              final h = math.max(1.0, constraints.maxHeight);
                              widget.onStyleChanged(
                                style.copyWith(
                                  photoX: (style.photoX -
                                          d.focalPointDelta.dx / w * 2)
                                      .clamp(-1.0, 1.0),
                                  photoY: (style.photoY -
                                          d.focalPointDelta.dy / h * 2)
                                      .clamp(-1.0, 1.0),
                                  photoZoom: (_baseZoom * d.scale).clamp(
                                    1.0,
                                    ShareStyle.maxZoom,
                                  ),
                                ),
                              );
                            }
                            : null,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        boxShadow: AppShadows.lift(tokens.ink),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: cardWidget,
                        ),
                      ),
                    ),
                  ),
            ),
          ),
        ),
      );
    }

    return AppScaffold(
      title: widget.titleKey,
      showBack: true,
      body: Column(
        children: [
          if (widget.header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.xs,
                AppSpacing.page,
                0,
              ),
              child: widget.header,
            ),
          if (widget.cards.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.xs,
                AppSpacing.page,
                0,
              ),
              child: PillSelector<int>(
                compact: true,
                value: _card,
                onChanged: (v) => setState(() => _card = v),
                options: [
                  for (var i = 0; i < widget.cards.length; i++)
                    PillOption(
                      value: i,
                      label: widget.cards[i].label ?? '${i + 1}',
                    ),
                ],
              ),
            ),
          Expanded(child: preview),
          if (style.background.isPhoto && !scrolls)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                context.tr('share_drag_hint'),
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ),
          if (widget.bottomNote != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: Text(
                widget.bottomNote!,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ),
          _controls(tokens),
        ],
      ),
    );
  }

  Widget _controls(AppTokens tokens) {
    final busy = _busy || widget.busy;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        MediaQuery.paddingOf(context).bottom + AppSpacing.md,
      ),
      child: GlassContainer(
        borderRadius: AppRadii.xl,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: lg.InheritedGlassSurfaceStyle(
          surfaceStyle: lg.GlassSurfaceStyle.solid,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ...widget.chips,
                    ShareControlChip(
                      icon: Icons.wallpaper_rounded,
                      label: context.tr('share_background'),
                      leading: _BackgroundDot(background: _style.background),
                      onTap: busy ? null : _pickBackground,
                    ),
                    if (widget.layoutMatters &&
                        widget.options.layouts.length > 1)
                      ShareControlChip(
                        icon: Icons.view_agenda_outlined,
                        label: context.tr(_style.layout.labelKey),
                        onTap: busy ? null : _pickLayout,
                      ),
                    if (widget.options.ratios.length > 1)
                      ShareControlChip(
                        icon: Icons.aspect_ratio_rounded,
                        label: _style.ratio.label,
                        onTap: busy ? null : _pickRatio,
                      ),
                    ShareControlChip(
                      icon: Icons.tune_rounded,
                      label: context.tr('share_options'),
                      onTap: busy ? null : _openOptions,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: AppGlassButton(
                      expand: true,
                      style: AppButtonStyle.primary,
                      icon: Icons.ios_share_rounded,
                      label: context.tr('share_image'),
                      loading: _active == _Export.share,
                      onPressed: busy ? null : () => _export(_Export.share),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: AppGlassButton(
                      expand: true,
                      icon: Icons.download_rounded,
                      label: context.tr('azkar_share_save'),
                      loading: _active == _Export.save,
                      onPressed: busy ? null : () => _export(_Export.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small dot showing the current background inside the chip.
class _BackgroundDot extends StatelessWidget {
  const _BackgroundDot({required this.background});

  final ShareBackground background;

  @override
  Widget build(BuildContext context) {
    final photo = background.photo;
    final simple = background.simple;
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: photo?.averageColour ?? simple?.swatch,
        gradient:
            background.kind == ShareBackgroundKind.pattern
                ? LinearGradient(
                  colors: [context.tokens.brand, context.tokens.gold],
                )
                : null,
        border: Border.all(
          color: context.tokens.inkFaint.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

/// One pill in a studio's control strip.
class ShareControlChip extends StatelessWidget {
  const ShareControlChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.leading,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: Material(
        color: tokens.groundAlt.withValues(alpha: 0.9),
        borderRadius: AppRadii.pillAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.pillAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  leading ?? Icon(icon, size: 17, color: tokens.inkMuted),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.ink,
                    ).copyWith(fontWeight: FontWeight.w600),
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
