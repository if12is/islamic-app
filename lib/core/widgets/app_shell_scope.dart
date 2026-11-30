import 'package:flutter/widgets.dart';

/// What the home shell tells the pages that live inside its tabs.
///
/// A tab page is an ordinary `AppScaffold`, but it sits *under* the shell's
/// floating chrome (the tab bar and, while audio plays, the mini-player). Two
/// things follow from that, and this scope carries both so no page has to
/// know about the shell:
///
///  * the shell already paints the one living background, so the page must not
///    paint a second (opaque) one over it — [providesBackdrop];
///  * the scrollable has to clear the mini-player that is only sometimes
///    there — [extraBottomInset], read by `AppScaffold.scrollPaddingOf`.
///
/// A page pushed over the shell (settings, a reader…) is outside this scope and
/// gets its own background and the default clearance.
class AppShellScope extends InheritedWidget {
  const AppShellScope({
    super.key,
    this.providesBackdrop = true,
    this.extraBottomInset = 0,
    required super.child,
  });

  /// The shell paints the page background; tab pages stay transparent.
  final bool providesBackdrop;

  /// Extra room at the foot of a scrollable, on top of
  /// `AppSpacing.navClearance` — the mini-player's height while it is shown.
  final double extraBottomInset;

  static AppShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppShellScope>();

  @override
  bool updateShouldNotify(AppShellScope oldWidget) =>
      oldWidget.providesBackdrop != providesBackdrop ||
      oldWidget.extraBottomInset != extraBottomInset;
}
