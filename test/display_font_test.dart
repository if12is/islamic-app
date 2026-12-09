import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/app_text_styles.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/shared/providers/display_font_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> boot(Map<String, Object> stored) async {
    SharedPreferences.setMockInitialValues(stored);
    await initializeThemeProvider();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  test('El Messiri is the default title face', () async {
    final container = await boot({});
    expect(container.read(displayFontProvider), DisplayFont.elMessiri);
    expect(AppTheme.displayFontFamily, 'ElMessiri');
    expect(AppTextStyles.displayFamily, 'ElMessiri');
  });

  test('an unknown stored value falls back to the default', () async {
    final container = await boot({AppConstants.displayFontKey: 'nope'});
    expect(container.read(displayFontProvider), DisplayFont.defaultFont);
  });

  test('the choice is stored and applied to the theme', () async {
    final container = await boot({});
    container.read(displayFontProvider);
    await container
        .read(displayFontProvider.notifier)
        .set(DisplayFont.reemKufi);
    expect(AppTheme.displayFontFamily, 'ReemKufi');
    expect(
      appPreferences.getString(AppConstants.displayFontKey),
      DisplayFont.reemKufi.id,
    );

    final again = await boot({AppConstants.displayFontKey: 'aref_ruqaa'});
    expect(again.read(displayFontProvider), DisplayFont.arefRuqaa);
    expect(AppTheme.displayFontFamily, 'ArefRuqaa');
  });

  test('every face has a unique id and family', () {
    expect(DisplayFont.values.map((f) => f.id).toSet().length, 3);
    expect(DisplayFont.values.map((f) => f.family).toSet().length, 3);
  });
}
