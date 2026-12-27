import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide GlassContainer;

import '../localization/app_localizations.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../theme/slow_phone_glass.dart';
import 'app_glass_scope.dart';

/// How tall a sheet opens.
enum AppSheetSize {
  /// As tall as its content (capped at the full height). The default; best for
  /// pickers, confirmations and short forms.
  fitted,

  /// Opens half-height and drags up to full — long lists and editors.
  expandable,
}

/// The shared bottom sheet — a drop-in for `showModalBottomSheet`.
///
/// ```dart
/// final picked = await AppSheet.show<String>(
///   context: context,
///   title: context.tr('language'),
///   builder: (sheetContext) => Column(
///     mainAxisSize: MainAxisSize.min,
///     children: [
///       AppListTile(
///         title: 'Alafasy',
///         onTap: () => Navigator.pop(sheetContext, 'alafasy'),
///       ),
///     ],
///   ),
/// );
/// ```
///
/// Glass sheet with spring physics, a drag handle and a rounded superellipse
/// body. Its content is published as *solid* so buttons, switches and fields
/// inside render flat (no glass in glass). Return a value with
/// `Navigator.pop(sheetContext, value)`.
class AppSheet {
  AppSheet._();

  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    String? title,
    AppSheetSize size = AppSheetSize.fitted,
    bool solid = false,
    bool dismissible = true,
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(
      AppSpacing.page,
      AppSpacing.sm,
      AppSpacing.page,
      AppSpacing.xl,
    ),
  }) {
    final isSolid = solid || AppGlass.of(context).isSolid;
    final tokens = context.tokens;
    final fitted = size == AppSheetSize.fitted;

    return GlassModalSheet.show<T>(
      context: context,
      isDismissible: dismissible,
      surfaceStyle: isSolid ? GlassSurfaceStyle.solid : GlassSurfaceStyle.glass,
      expandedColor: tokens.surface,
      expandedDarkColor: tokens.surface,
      // A stronger cream / smoked-green tint than a bare glass control, so text
      // stays legible over whatever scrolls behind the sheet.
      settings: isSolid ? null : AppGlass.denseSettingsOf(context),
      detents:
          fitted
              ? const {GlassSheetDetent.fitted}
              : const {GlassSheetDetent.medium, GlassSheetDetent.large},
      builder:
          (sheetContext) => InheritedGlassSurfaceStyle(
            surfaceStyle: GlassSurfaceStyle.solid,
            child: Directionality(
              textDirection: Directionality.of(context),
              child: _SheetBody(
                title: title,
                fitted: fitted,
                padding: padding,
                child: builder(sheetContext),
              ),
            ),
          ),
    );
  }
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({
    required this.title,
    required this.fitted,
    required this.padding,
    required this.child,
  });

  final String? title;
  final bool fitted;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    final header =
        title == null
            ? const SizedBox(height: AppSpacing.md)
            : Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.lg + 6,
                AppSpacing.page,
                AppSpacing.sm,
              ),
              child: Text(
                title!,
                style: AppTextStyles.display(
                  context,
                  fontSize: 19,
                  color: tokens.ink,
                ),
              ),
            );

    final content = _ClearOfScreenBottom(
      padding: padding,
      measured: !fitted,
      child: child,
    );

    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: fitted ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          fitted ? Flexible(child: content) : Expanded(child: content),
        ],
      ),
    );
  }
}

/// Keeps a sheet's content clear of the keyboard and the system's gesture bar.
///
/// An expandable sheet at its full height reaches *below* the screen (the glass
/// sinks its bottom corners out of sight), so a fixed inset is not enough there:
/// [measured] asks how much of the content really is off the visible screen.
class _ClearOfScreenBottom extends StatefulWidget {
  const _ClearOfScreenBottom({
    required this.padding,
    required this.measured,
    required this.child,
  });

  final EdgeInsetsGeometry padding;
  final bool measured;
  final Widget child;

  @override
  State<_ClearOfScreenBottom> createState() => _ClearOfScreenBottomState();
}

class _ClearOfScreenBottomState extends State<_ClearOfScreenBottom> {
  double? _hidden;

  void _measure(double covered) {
    if (!mounted) {
      return;
    }
    // Against the sheet's own route, so its slide-in does not count.
    final route = ModalRoute.of(context)?.subtreeContext?.findRenderObject();
    final box = context.findRenderObject();
    if (route is! RenderBox || box is! RenderBox || !box.hasSize) {
      return;
    }
    final bottom =
        box.localToGlobal(Offset(0, box.size.height), ancestor: route).dy;
    final hidden = math.max(0.0, bottom - (route.size.height - covered));
    if (_hidden == null || (hidden - _hidden!).abs() > 0.5) {
      setState(() => _hidden = hidden);
    }
  }

  @override
  Widget build(BuildContext context) {
    final covered = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    Widget padded(double bottom) => Padding(
      padding: widget.padding.add(EdgeInsets.only(bottom: bottom)),
      // Spent here, so nothing inside adds it a second time.
      child: MediaQuery.removeViewPadding(
        context: context,
        removeBottom: true,
        child: widget.child,
      ),
    );

    if (!widget.measured) {
      return padded(covered);
    }
    // Rebuilt whenever the sheet changes height, which is whenever it moves.
    return LayoutBuilder(
      builder: (_, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _measure(covered));
        return padded(_hidden ?? covered);
      },
    );
  }
}

/// One button in an [AppDialog].
class AppDialogAction<T> {
  const AppDialogAction({
    required this.label,
    this.value,
    this.onPressed,
    this.isPrimary = false,
    this.isDestructive = false,
  });

  final String label;

  /// What the dialog's future resolves to when this is pressed.
  final T? value;

  /// Runs after the dialog has closed.
  final VoidCallback? onPressed;

  /// The default action — filled with the brand colour, bound to Enter.
  /// At most one per dialog.
  final bool isPrimary;
  final bool isDestructive;
}

/// The shared alert/confirm dialog — a drop-in for `showDialog` +
/// `AlertDialog`.
///
/// ```dart
/// final ok = await AppDialog.confirm(
///   context: context,
///   title: context.tr('delete'),
///   message: context.tr('undo'),
///   confirmLabel: context.tr('delete'),
///   destructive: true,
/// );
/// ```
class AppDialog {
  AppDialog._();

  /// A dialog with any actions. Buttons close the dialog by themselves.
  static Future<T?> show<T>({
    required BuildContext context,
    required List<AppDialogAction<T>> actions,
    String? title,
    String? message,
    Widget? content,
    bool barrierDismissible = true,
  }) {
    final tokens = context.tokens;
    return GlassDialog.show<T>(
      context: context,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drawn here: the package sets its own title and message in the
          // phone's font, not the app's.
          if (title != null)
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.display(
                context,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: tokens.ink,
              ),
            ),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                context,
                fontSize: 14.5,
                color: tokens.inkMuted,
              ),
            ),
          ],
          if (content != null) ...[
            const SizedBox(height: AppSpacing.sm),
            content,
          ],
        ],
      ),
      barrierDismissible: barrierDismissible,
      settings:
          AppGlass.of(context).isSolid
              ? null
              : AppGlass.denseSettingsOf(context),
      actionTextStyle: TextStyle(
        fontFamily: AppTextStyles.bodyFamily,
        fontWeight: FontWeight.w600,
        fontSize: 16,
      ),
      actions: [
        for (final action in actions)
          GlassDialogAction(
            label: action.label,
            isPrimary: action.isPrimary,
            isDestructive: action.isDestructive,
            tintColor:
                action.isPrimary && !action.isDestructive ? tokens.brand : null,
            onPressed: () {
              Navigator.of(context).pop<T>(action.value);
              action.onPressed?.call();
            },
          ),
      ],
    );
  }

  /// Cancel / confirm. Resolves `true` only when confirmed.
  static Future<bool> confirm({
    required BuildContext context,
    required String title,
    String? message,
    String? confirmLabel,
    String? cancelLabel,
    bool destructive = false,
  }) async {
    final result = await show<bool>(
      context: context,
      title: title,
      message: message,
      actions: [
        AppDialogAction<bool>(
          label: cancelLabel ?? context.tr('cancel'),
          value: false,
        ),
        AppDialogAction<bool>(
          label: confirmLabel ?? context.tr('ok'),
          value: true,
          isPrimary: true,
          isDestructive: destructive,
        ),
      ],
    );
    return result ?? false;
  }

  /// A single "OK" for information.
  static Future<void> alert({
    required BuildContext context,
    required String title,
    String? message,
    String? okLabel,
  }) async {
    await show<void>(
      context: context,
      title: title,
      message: message,
      actions: [
        AppDialogAction<void>(
          label: okLabel ?? context.tr('ok'),
          isPrimary: true,
        ),
      ],
    );
  }
}

/// What a toast is about; picks its accent.
enum AppToastType { success, info, warning, error, neutral }

/// A short message that floats over the page — a drop-in for
/// `ScaffoldMessenger…showSnackBar`.
///
/// ```dart
/// AppToast.show(context, context.tr('copied'));
/// AppToast.show(
///   context,
///   context.tr('delete'),
///   type: AppToastType.warning,
///   actionLabel: context.tr('undo'),
///   onAction: _undo,
/// );
/// ```
class AppToast {
  AppToast._();

  /// Returns a callback that dismisses it early.
  static VoidCallback show(
    BuildContext context,
    String message, {
    AppToastType type = AppToastType.neutral,
    IconData? icon,
    Duration duration = const Duration(seconds: 3),
    String? actionLabel,
    VoidCallback? onAction,
    bool atBottom = false,
  }) {
    return GlassToast.show(
      context,
      message: message,
      type: switch (type) {
        AppToastType.success => GlassToastType.success,
        AppToastType.info => GlassToastType.info,
        AppToastType.warning => GlassToastType.warning,
        AppToastType.error => GlassToastType.error,
        AppToastType.neutral => GlassToastType.neutral,
      },
      icon: icon == null ? null : Icon(icon),
      settings:
          AppGlass.of(context).isSolid
              ? null
              : AppGlass.denseSettingsOf(context),
      position: atBottom ? GlassToastPosition.bottom : GlassToastPosition.top,
      duration: duration,
      action:
          actionLabel == null || onAction == null
              ? null
              : GlassToastAction(label: actionLabel, onPressed: onAction),
    );
  }
}

/// One row of an [AppMenuButton].
class AppMenuItem {
  const AppMenuItem({
    required this.label,
    required this.onTap,
    this.icon,
    this.destructive = false,
    this.selected = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool destructive;

  /// Shows a check — for "current choice" rows.
  final bool selected;
}

/// A button that opens a glass pull-down menu — a drop-in for
/// `PopupMenuButton`.
///
/// ```dart
/// AppMenuButton(
///   tooltip: context.tr('more'),
///   items: [
///     AppMenuItem(label: context.tr('copied'), icon: Icons.copy_rounded, onTap: _copy),
///     AppMenuItem(label: context.tr('delete'), icon: Icons.delete_outline, destructive: true, onTap: _delete),
///   ],
/// )
/// ```
class AppMenuButton extends StatefulWidget {
  const AppMenuButton({
    super.key,
    required this.items,
    this.icon = Icons.more_horiz_rounded,
    this.label,
    this.tooltip,
    this.width = 240,
  });

  final List<AppMenuItem> items;
  final IconData icon;

  /// Shows a labelled capsule trigger instead of a round icon.
  final String? label;
  final String? tooltip;
  final double width;

  @override
  State<AppMenuButton> createState() => _AppMenuButtonState();
}

class _AppMenuButtonState extends State<AppMenuButton> {
  final GlassMenuController _menu = GlassMenuController();
  late final _MenuPopEntry _popEntry = _MenuPopEntry(_menu);
  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _route) {
      _route?.unregisterPopEntry(_popEntry);
      _route = route?..registerPopEntry(_popEntry);
    }
  }

  @override
  void dispose() {
    _route?.unregisterPopEntry(_popEntry);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: SlowPhoneGlass.lightened,
    builder: (context, lightened, _) => _button(context, lightened),
  );

  Widget _button(BuildContext context, bool lightened) {
    final tokens = context.tokens;
    return GlassPullDownButton(
      controller: _menu,
      icon: Icon(widget.icon, size: 21, color: tokens.ink),
      label: widget.label,
      semanticLabel: widget.tooltip,
      menuWidth: widget.width,
      buttonHeight: 44,
      // Lightened glass hardly blurs what is behind the menu, and its rows
      // would be read through the text of the page.
      settings: lightened ? AppGlass.denseSettingsOf(context) : null,
      items: [
        for (final item in widget.items)
          GlassMenuItem(
            title: item.label,
            icon:
                item.icon == null
                    ? null
                    : Icon(
                      item.icon,
                      color: item.destructive ? tokens.danger : tokens.ink,
                    ),
            // The label follows the same tokens as the icon beside it. Left to
            // the glass, it follows the brightness of the overlay the menu
            // opens in, which is the *app's*, not the page it was opened
            // from: a light page under a dark app gave white labels on a
            // pale panel.
            titleStyle: TextStyle(
              color: item.destructive ? tokens.danger : tokens.ink,
              fontSize: 17,
              fontWeight: FontWeight.w400,
            ),
            isDestructive: item.destructive,
            isSelected: item.selected,
            semanticsSelected: item.selected,
            trailing:
                item.selected
                    ? Icon(Icons.check_rounded, size: 18, color: tokens.brand)
                    : null,
            onTap: item.onTap,
          ),
      ],
    );
  }
}

/// Lets the system back button close an open menu instead of the page under
/// it. The menu is drawn in an overlay, not a route, so back does not see it.
class _MenuPopEntry extends PopEntry<Object?> {
  _MenuPopEntry(this._menu) : canPopNotifier = _MenuClosed(_menu);

  final GlassMenuController _menu;

  @override
  final ValueListenable<bool> canPopNotifier;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop && _menu.isOpen) {
      _menu.close();
    }
  }
}

/// Asked at the moment of the press: the menu does not announce its opening.
class _MenuClosed implements ValueListenable<bool> {
  const _MenuClosed(this._menu);

  final GlassMenuController _menu;

  @override
  bool get value => !_menu.isOpen;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
