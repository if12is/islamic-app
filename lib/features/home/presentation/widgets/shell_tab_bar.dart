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
/// [MiniPlayer] capsule riding above. It condenses to the selected tab's
/// circle while the page scrolls down (`GlassTabBar.minimizable`) and the
/// player tucks in beside it.
///
/// Destinations are given in *logical* order; the package lays them out in the
/// reading direction, so in Arabic the first is at the right edge.
class ShellTabBar extends StatelessWidget {
  const ShellTabBar({
    super.key,
    required this.destinations,
    required this.selectedTab,
    required this.onSelected,
    required this.minimizeController,
    required this.onSearch,
    required this.searchLabel,
    this.showMiniPlayer = false,
  });

  final List<ShellDestination> destinations;

  /// The open tab, as a logical tab index (not a position in [destinations]).
  final int selectedTab;
  final ValueChanged<int> onSelected;
  final GlassTabBarMinimizeController minimizeController;
  final VoidCallback onSearch;
  final String searchLabel;

  /// Slides the mini-player in above the bar.
  final bool showMiniPlayer;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final selectedPosition = destinations.indexWhere(
      (d) => d.tabIndex == selectedTab,
    );
    final solid = AppGlass.of(context).isSolid;

    return GlassTabBar.minimizable(
      tabs: [
        for (final destination in destinations)
          GlassTab(
            icon: Icon(destination.icon),
            activeIcon: Icon(destination.selectedIcon),
            label: destination.label,
            semanticLabel: destination.semanticLabel ?? destination.label,
          ),
      ],
      selectedIndex: selectedPosition < 0 ? 0 : selectedPosition,
      onTabSelected: (position) => onSelected(destinations[position].tabIndex),
      minimizeController: minimizeController,
      onMinimizedTabTap: minimizeController.expand,
      trailingButton: GlassTabBarTrailingButton(
        icon: const Icon(Icons.search_rounded),
        label: searchLabel,
        onTap: onSearch,
      ),
      bottomAccessory: showMiniPlayer
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 21),
              child: MiniPlayer(),
            )
          : null,
      bottomAccessoryEnabled: showMiniPlayer,
      bottomAccessoryHeight: MiniPlayer.height,
      bottomAccessorySpacing: 8,
      // The brand green is the selected state; the muted ink is everything else.
      selectedIconColor: tokens.brand,
      selectedLabelColor: tokens.brand,
      unselectedIconColor: tokens.inkMuted,
      unselectedLabelColor: tokens.inkMuted,
      labelFontSize: 10.5,
      iconSize: 23,
      selectedLabelStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
      ),
      horizontalPadding: 16,
      quality: solid ? GlassQuality.minimal : null,
    );
  }
}
