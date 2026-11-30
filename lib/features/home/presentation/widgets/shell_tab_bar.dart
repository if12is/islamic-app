import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_glass_scope.dart';
import '../../../../core/widgets/now_playing_strip.dart';

/// One destination in the floating bar.
class ShellDestination {
  const ShellDestination({
    required this.tabIndex,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.semanticLabel,
  });

  /// Which tab this slot opens (the logical index `mainTabIndexProvider` uses).
  final int tabIndex;

  final IconData icon;
  final IconData selectedIcon;

  /// Short, because five of them share one capsule.
  final String label;

  /// The full name, when [label] is an abbreviation.
  final String? semanticLabel;
}

/// The home shell's floating bottom bar.
///
/// A glass capsule of icon + label tabs where the selected tab is a lifted
/// lens that slides and jellies between them, a separate round glass button at
/// the trailing end (search), and — only while audio is loaded — the
/// [MiniPlayer] capsule riding above.
///
/// Built on `GlassTabBar.minimizable`, so while the page scrolls **down** the
/// whole bar condenses into the selected tab's circle and the mini-player
/// tucks in beside it as a compact icon + play chip (the iOS 26
/// `tabBarMinimizeBehavior` + `tabViewBottomAccessory` pair); scrolling up, a
/// tab change, or reaching the top springs it back. The shell feeds the
/// [minimizeController] from a `NotificationListener` (see `HomePage`).
///
/// **RTL.** `.minimizable` pins its trailing button to the physical right edge,
/// which is the wrong side in Arabic. In RTL the bar is therefore laid out
/// left-to-right and mirrored as a whole with `Transform.flip`, and every piece
/// of content (tab glyphs, the search icon, the mini-player) is flipped back,
/// so the capsule sits on the right, the search button on the left, and nothing
/// reads mirrored. Hit-testing follows the transform.
///
/// Destinations are given in *logical* order; in Arabic the first is at the
/// right edge.
class ShellTabBar extends StatelessWidget {
  const ShellTabBar({
    super.key,
    required this.destinations,
    required this.selectedTab,
    required this.onSelected,
    required this.onSearch,
    required this.searchLabel,
    required this.minimizeController,
    this.showMiniPlayer = false,
  });

  final List<ShellDestination> destinations;

  /// The open tab, as a logical tab index (not a position in [destinations]).
  final int selectedTab;
  final ValueChanged<int> onSelected;
  final VoidCallback onSearch;
  final String searchLabel;

  /// Condenses the bar (and the mini-player with it) on scroll.
  final GlassTabBarMinimizeController minimizeController;

  /// Slides the mini-player in above the bar.
  final bool showMiniPlayer;

  @override
  Widget build(BuildContext context) {
    // The glyphs change with the condensed state (icon only in the circle), so
    // rebuild on it — it is a handful of widgets, only when it flips.
    return ListenableBuilder(
      listenable: minimizeController,
      builder: (context, _) => _bar(context, minimizeController.minimized),
    );
  }

  Widget _bar(BuildContext context, bool minimized) {
    final tokens = context.tokens;
    final direction = Directionality.of(context);
    final rtl = direction == TextDirection.rtl;
    final selectedPosition = destinations.indexWhere(
      (d) => d.tabIndex == selectedTab,
    );
    final solid = AppGlass.of(context).isSolid;

    /// Content must read the way the app reads: put the original direction back
    /// and undo the mirror the bar was laid out under.
    Widget restore(Widget child) => Directionality(
      textDirection: direction,
      child: rtl ? Transform.flip(flipX: true, child: child) : child,
    );

    Widget glyph(IconData icon, String label, Color colour, FontWeight weight) {
      // Condensed to one circle there is room for the icon alone — a label
      // squeezed into 50 px is neither legible nor calm. (The name stays in the
      // semantics, and the icons are the same ones the labelled bar showed.)
      if (minimized) {
        return restore(Icon(icon, size: 25, color: colour));
      }
      return restore(
        // Scale a long label down to the tab rather than letting it spill out.
        SizedBox(
          width: 46,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 23, color: colour),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTextStyles.bodyFamily,
                    fontSize: 10.5,
                    height: 1.2,
                    fontWeight: weight,
                    color: colour,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bar = GlassTabBar.minimizable(
      tabs: [
        for (final destination in destinations)
          GlassTab(
            icon: glyph(
              destination.icon,
              destination.label,
              tokens.inkMuted,
              FontWeight.w600,
            ),
            activeIcon: glyph(
              destination.selectedIcon,
              destination.label,
              tokens.brand,
              FontWeight.w700,
            ),
            semanticLabel: destination.semanticLabel ?? destination.label,
          ),
      ],
      selectedIndex: selectedPosition < 0 ? 0 : selectedPosition,
      onTabSelected: (position) => onSelected(destinations[position].tabIndex),
      minimizeController: minimizeController,
      onMinimizedTabTap: minimizeController.expand,
      trailingButton: GlassTabBarTrailingButton(
        icon: restore(const Icon(Icons.search_rounded)),
        label: searchLabel,
        onTap: onSearch,
      ),
      bottomAccessory:
          showMiniPlayer
              ? restore(const _AccessorySlot(child: MiniPlayer()))
              : null,
      bottomAccessoryEnabled: showMiniPlayer,
      bottomAccessoryHeight: MiniPlayer.height,
      bottomAccessorySpacing: 8,
      horizontalPadding: 16,
      quality: solid ? GlassQuality.minimal : null,
    );

    if (!rtl) {
      return bar;
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Transform.flip(flipX: true, child: bar),
    );
  }
}

/// Expanded, the accessory spans the bar with the bar's own gutter; inline
/// (condensed bar) the package already sizes it to the gap, so no padding.
class _AccessorySlot extends StatelessWidget {
  const _AccessorySlot({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inline =
        GlassTabBarAccessoryPlacementScope.of(context) ==
        GlassTabBarAccessoryPlacement.inline;
    return inline
        ? child
        : Padding(
          padding: const EdgeInsets.symmetric(horizontal: 21),
          child: child,
        );
  }
}
