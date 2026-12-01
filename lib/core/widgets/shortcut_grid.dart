import 'package:flutter/material.dart';

import '../theme/app_density.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import 'app_cards.dart';
import 'app_icon_tile.dart';
import 'islamic_icon.dart';
import 'motif_icon.dart';
import 'staggered_entrance.dart';

/// One tile in a [ShortcutGrid].
class ShortcutItem {
  const ShortcutItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.motif,
    this.svg,
    this.badge,
    this.highlighted = false,
  });

  final IconData icon;

  /// A drawn Islamic symbol, used instead of [icon] when given.
  final Motif? motif;

  /// A bundled vector icon; takes priority over both of the above.
  final IslamicIcon? svg;
  final String label;
  final VoidCallback onTap;

  /// A tiny count or state shown on the tile ("3", "•").
  final String? badge;

  /// Draws the gold ring — used for the thing waiting to be resumed.
  final bool highlighted;
}

/// The shortcuts people reach for daily, all of them on screen at once.
///
/// This was a rail that scrolled sideways. Six shortcuts, four and a half of
/// them visible, the last one sliced off at the edge — and a sideways drag
/// inside a page that already drags downwards is close to the least discovered
/// gesture there is. Someone who does not know to swipe simply has four
/// shortcuts, and has no way of finding out otherwise.
///
/// A grid cannot hide anything. Three to a row, wrapping as many rows as it
/// takes, every tile the same size and nothing at the edge to suggest there is
/// more.
///
/// The tiles are flat frosted cards (they live in a scrolling page, so they
/// carry no glass layer): a tinted icon tile above a label, which sinks a
/// little under the finger. With [animate] they rise into place one after
/// another the first time the grid is built.
class ShortcutGrid extends StatelessWidget {
  const ShortcutGrid({
    super.key,
    required this.items,
    this.perRow = 3,
    this.animate = false,
    this.firstIndex = 0,
  });

  final List<ShortcutItem> items;

  /// How many tiles share a row before it wraps.
  final int perRow;

  /// Whether the tiles enter one after another when first built.
  final bool animate;

  /// Position of the first tile in the page's entrance sequence.
  final int firstIndex;

  static const double _gap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - _gap * (perRow - 1)) / perRow;

        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (var i = 0; i < items.length; i++)
              SizedBox(
                width: width,
                child: StaggeredEntrance(
                  enabled: animate,
                  index: firstIndex + (i ~/ perRow),
                  step: const Duration(milliseconds: 60),
                  lift: 14,
                  child: _Shortcut(item: items[i]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Shortcut extends StatefulWidget {
  const _Shortcut({required this.item});

  final ShortcutItem item;

  @override
  State<_Shortcut> createState() => _ShortcutState();
}

class _ShortcutState extends State<_Shortcut> {
  bool _pressed = false;

  Widget _glyph(
    BuildContext context,
    AppTokens tokens,
    double iconSize,
    AppIconRole role,
  ) {
    final item = widget.item;
    final tint = item.highlighted ? tokens.goldInk : tokens.brand;

    if (item.svg == null && item.motif == null) {
      return AppIconTile(
        item.icon,
        role: role,
        tone: item.highlighted ? AppIconTone.accent : AppIconTone.brand,
        selected: item.highlighted,
      );
    }

    final box = AppIconTile.boxFor(role);
    return Container(
      width: box,
      height: box,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: item.highlighted ? 0.22 : 0.11),
        borderRadius: BorderRadius.circular(box / 3),
      ),
      child:
          item.svg != null
              ? AppIcon(item.svg!, size: iconSize, color: tint)
              : SizedBox(
                width: iconSize + 2,
                height: iconSize + 2,
                child: CustomPaint(
                  painter: MotifPainter(motif: item.motif!, color: tint),
                ),
              ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final tokens = context.tokens;
    final density = AppDensity.of(context);
    final labelSize = density.shortcutLabelSize;

    return Semantics(
      button: true,
      label: item.badge == null ? item.label : '${item.label} — ${item.badge}',
      child: ExcludeSemantics(
        child: PressScale(
          pressed: _pressed,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadii.mdAll,
              boxShadow: AppShadows.soft(tokens.ink),
            ),
            // The frosted, translucent card of the glass language — the same
            // tint an AppCard uses, so the grid and the cards below it match.
            child: Material(
              color: tokens.surface.withValues(
                alpha: AppCard.surfaceOpacity(tokens),
              ),
              borderRadius: AppRadii.mdAll,
              child: InkWell(
                onTap: item.onTap,
                onHighlightChanged: (value) => setState(() => _pressed = value),
                borderRadius: AppRadii.mdAll,
                child: SizedBox(
                  // One height for every tile. Growing with the words is what
                  // made a 1-line "الزكاة" sit next to a taller "الورد اليومي".
                  height: density.shortcutTileHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.mdAll,
                      border: Border.all(
                        color:
                            item.highlighted
                                ? tokens.gold
                                : tokens.glassEdge.withValues(
                                  alpha: tokens.isDark ? 0.10 : 0.55,
                                ),
                        width: item.highlighted ? 1.4 : 1,
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical:
                            density.isTight ? AppSpacing.xs : AppSpacing.sm,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              _glyph(
                                context,
                                tokens,
                                density.shortcutIconSize,
                                density.isTight
                                    ? AppIconRole.row
                                    : AppIconRole.card,
                              ),
                              if (item.badge != null)
                                PositionedDirectional(
                                  end: -10,
                                  top: -6,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 20,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: tokens.gold,
                                      borderRadius: AppRadii.pillAll,
                                    ),
                                    child: Text(
                                      item.badge!,
                                      style: TextStyle(
                                        fontFamily: AppTextStyles.bodyFamily,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.onGold,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(
                            height:
                                density.isTight ? AppSpacing.xs : AppSpacing.sm,
                          ),
                          SizedBox(
                            height: density.shortcutLabelBoxHeight,
                            width: double.infinity,
                            child: Text(
                              item.label,
                              maxLines: AppDensity.shortcutLabelLines,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              strutStyle: StrutStyle(
                                fontSize: labelSize,
                                height: AppDensity.shortcutLabelHeight,
                                forceStrutHeight: true,
                              ),
                              style: AppTextStyles.body(
                                context,
                                fontSize: labelSize,
                                height: AppDensity.shortcutLabelHeight,
                                fontWeight: FontWeight.w600,
                                color: tokens.ink,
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
        ),
      ),
    );
  }
}
