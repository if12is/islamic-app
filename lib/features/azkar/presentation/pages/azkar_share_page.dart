import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../domain/azkar_share_set.dart';
import '../widgets/azkar_motion.dart';
import '../widgets/azkar_share_card.dart';

/// Pick a design, see the card, then share or save the PNG.
class AzkarSharePage extends StatefulWidget {
  const AzkarSharePage({super.key, required this.set});

  /// What goes on the card: a title and the lines, in order.
  final AzkarShareSet set;

  @override
  State<AzkarSharePage> createState() => _AzkarSharePageState();
}

enum _ShareAction { share, save }

class _AzkarSharePageState extends State<AzkarSharePage>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  AzkarShareDesign _design = AzkarShareDesign.mist;
  bool _busy = false;
  _ShareAction? _active;

  /// A small settle each time the design changes: the preview dips and
  /// springs back. It lives outside the capture boundary, so it never touches
  /// the exported picture.
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _choose(AzkarShareDesign design) {
    if (design == _design) {
      return;
    }
    setState(() => _design = design);
    if (azkarMotionOf(context)) {
      _settle.forward(from: 0);
    }
  }

  String get _fileName {
    final kind = widget.set.period?.name ?? 'dua';
    return 'azkar_${kind}_${_design.name}.png';
  }

  Future<void> _share() async {
    final bytes = await _capture(_ShareAction.share);
    if (bytes == null || !mounted) {
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'image/png', name: _fileName),
          ],
          fileNameOverrides: [_fileName],
        ),
      );
    } catch (error, stack) {
      AppLogger.error('Could not share the azkar card', error, stack);
      _showKey('share_failed');
    }
  }

  Future<void> _save() async {
    final bytes = await _capture(_ShareAction.save);
    if (bytes == null || !mounted) {
      return;
    }
    try {
      final directory = await _saveDirectory();
      final folder = Directory('${directory.path}/azkar_cards');
      await folder.create(recursive: true);
      final file = File('${folder.path}/$_fileName');
      await file.writeAsBytes(bytes, flush: true);
      AppLogger.info('Saved azkar card to ${file.path}');
      if (!mounted) {
        return;
      }
      _showKey('azkar_share_saved');
    } catch (error, stack) {
      AppLogger.error('Could not save the azkar card', error, stack);
      if (!mounted) {
        return;
      }
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(bytes, mimeType: 'image/png', name: _fileName),
            ],
            fileNameOverrides: [_fileName],
          ),
        );
      } catch (shareError, shareStack) {
        AppLogger.error(
          'Could not share the azkar card',
          shareError,
          shareStack,
        );
        _showKey('share_failed');
      }
    }
  }

  Future<Directory> _saveDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) {
        return downloads;
      }
    } catch (error) {
      AppLogger.warning('Downloads folder is not available: $error');
    }
    return getApplicationDocumentsDirectory();
  }

  Future<ui.Image?> _raster() async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        _boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      return null;
    }
    return boundary.toImage(pixelRatio: 1);
  }

  Future<Uint8List?> _capture(_ShareAction action) async {
    if (_busy) {
      return null;
    }
    setState(() {
      _busy = true;
      _active = action;
    });
    try {
      final image = await _raster();
      if (image == null) {
        _showKey('share_failed');
        return null;
      }
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = data?.buffer.asUint8List();
      if (bytes == null || bytes.isEmpty) {
        _showKey('share_failed');
        return null;
      }
      return bytes;
    } catch (error, stack) {
      AppLogger.error('Could not draw the azkar card', error, stack);
      _showKey('share_failed');
      return null;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _active = null;
        });
      }
    }
  }

  void _showKey(String key) {
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      context.tr(key),
      type:
          key == 'azkar_share_saved'
              ? AppToastType.success
              : AppToastType.error,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AppScaffold(
      title: 'azkar_share_title',
      showBack: true,
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.sm,
          AppSpacing.page,
          AppSpacing.lg + bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.xs,
                bottom: AppSpacing.sm,
              ),
              child: Text(
                context.tr('choose_card_style'),
                style: AppTextStyles.caption(
                  context,
                  color: tokens.inkMuted,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Row(
              children: [
                for (final design in AzkarShareDesign.values) ...[
                  if (design != AzkarShareDesign.values.first)
                    const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _DesignTile(
                      design: design,
                      selected: design == _design,
                      onTap: _busy ? null : () => _choose(design),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: Center(
                child: AnimatedBuilder(
                  animation: _settle,
                  builder: (context, child) {
                    final t = Curves.easeOutBack.transform(_settle.value);
                    return Transform.scale(
                      scale: _settle.isAnimating ? 0.955 + 0.045 * t : 1,
                      child: child,
                    );
                  },
                  child: AspectRatio(
                    aspectRatio: AzkarShareCard.width / AzkarShareCard.height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        boxShadow: AppShadows.lift(tokens.ink),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: RepaintBoundary(
                            key: _boundaryKey,
                            child: AzkarShareCard(
                              set: widget.set,
                              design: _design,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.sm,
                bottom: AppSpacing.md,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.photo_size_select_actual_outlined,
                    size: 15,
                    color: tokens.inkMuted,
                  ),
                  const SizedBox(width: AppSpacing.xs + 2),
                  Flexible(
                    child: Text(
                      context.tr('azkar_share_size'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: AppGlassButton(
                    expand: true,
                    style: AppButtonStyle.primary,
                    icon: Icons.ios_share_rounded,
                    label: context.tr('share_image'),
                    loading: _active == _ShareAction.share,
                    onPressed: _busy ? null : _share,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppGlassButton(
                    expand: true,
                    icon: Icons.download_rounded,
                    label: context.tr('azkar_share_save'),
                    loading: _active == _ShareAction.save,
                    onPressed: _busy ? null : _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One card style, as a thumbnail you can judge by looking: its paper, its
/// accent, and its name. The chosen one is ringed in the brand colour.
class _DesignTile extends StatelessWidget {
  const _DesignTile({
    required this.design,
    required this.selected,
    required this.onTap,
  });

  final AzkarShareDesign design;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final palette = switch (design) {
      AzkarShareDesign.mist => AzkarSharePalette.mist,
      AzkarShareDesign.garden => AzkarSharePalette.garden,
      AzkarShareDesign.night => AzkarSharePalette.night,
      AzkarShareDesign.parchment => AzkarSharePalette.parchment,
    };
    final label = switch (design) {
      AzkarShareDesign.mist => context.tr('azkar_share_mist'),
      AzkarShareDesign.garden => context.tr('azkar_share_garden'),
      AzkarShareDesign.night => context.tr('card_style_night'),
      AzkarShareDesign.parchment => context.tr('card_style_parchment'),
    };

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SpringPress(
        enabled: onTap != null,
        pressedScale: 0.95,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color:
                selected
                    ? tokens.brand.withValues(alpha: 0.13)
                    : tokens.surface.withValues(alpha: 0.82),
            borderRadius: AppRadii.mdAll,
            border: Border.all(
              color:
                  selected
                      ? tokens.brand
                      : tokens.glassEdge.withValues(
                        alpha: tokens.isDark ? 0.10 : 0.55,
                      ),
              width: selected ? 2 : 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: AppRadii.mdAll,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Swatch(design: design, palette: palette),
                      const SizedBox(height: AppSpacing.sm - 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: AppTextStyles.caption(
                            context,
                            fontSize: 12.5,
                            color: selected ? tokens.brand : tokens.ink,
                          ).copyWith(
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.design, required this.palette});

  final AzkarShareDesign design;
  final AzkarSharePalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 54,
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              design == AzkarShareDesign.parchment
                  ? palette.accent
                  : palette.ink.withValues(alpha: 0.2),
        ),
      ),
      child: switch (design) {
        AzkarShareDesign.mist => Center(
          child: Container(
            width: 20,
            height: 7,
            decoration: BoxDecoration(
              color: palette.badge,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
        AzkarShareDesign.garden => Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(width: 5, color: palette.accent),
        ),
        AzkarShareDesign.night => Center(
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: palette.accent),
            ),
          ),
        ),
        AzkarShareDesign.parchment => const SizedBox.shrink(),
      },
    );
  }
}
