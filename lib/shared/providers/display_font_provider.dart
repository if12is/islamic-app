import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_logger.dart';
import 'app_providers.dart';

/// The face titles and Surah names are set in. Body text, the Mushaf and the
/// share cards' thin naskh are not affected.
enum DisplayFont {
  /// Rounded, calm, and the default.
  elMessiri('el_messiri', 'ElMessiri'),

  /// The Kufic face the app shipped with.
  reemKufi('reem_kufi', 'ReemKufi'),

  /// Ruqaa handwriting: the most decorative of the three.
  arefRuqaa('aref_ruqaa', 'ArefRuqaa');

  const DisplayFont(this.id, this.family);

  /// Stored rather than the index, so reordering cannot change anyone's choice.
  final String id;

  /// The family name declared in pubspec.yaml.
  final String family;

  /// The translation key naming the face in the picker.
  String get labelKey => 'display_font_$id';

  static const DisplayFont defaultFont = DisplayFont.elMessiri;

  static DisplayFont fromId(String? id) => DisplayFont.values.firstWhere(
    (font) => font.id == id,
    orElse: () => defaultFont,
  );
}

class DisplayFontNotifier extends Notifier<DisplayFont> {
  @override
  DisplayFont build() {
    final font = DisplayFont.fromId(
      appPreferences.getString(AppConstants.displayFontKey),
    );
    AppTheme.displayFontFamily = font.family;
    return font;
  }

  Future<void> set(DisplayFont font) async {
    if (font == state) return;
    AppTheme.displayFontFamily = font.family;
    state = font;
    await appPreferences.setString(AppConstants.displayFontKey, font.id);
    AppLogger.info('Display font set to ${font.id}');
    _repaintEverything();
  }

  /// Many styles name the family directly rather than through the theme, and
  /// a widget that was built with the old name has no reason to build again.
  /// Marking every element dirty is what a hot reload does: state, scroll
  /// positions and the navigation stack all survive it.
  void _repaintEverything() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element element) {
        element.markNeedsBuild();
        element.visitChildren(mark);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(mark);
    });
  }
}

final displayFontProvider = NotifierProvider<DisplayFontNotifier, DisplayFont>(
  DisplayFontNotifier.new,
);
