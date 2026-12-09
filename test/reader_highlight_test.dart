import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/features/quran/presentation/providers/reader_settings_provider.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  final hi = x > y ? x : y, lo = x > y ? y : x;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  testWidgets('the verse being recited stays readable on every page colour', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );

    for (final theme in ReaderTheme.values) {
      final palette = ReaderSettings.paletteOf(theme, context);
      final ground = Color.alphaBlend(palette.highlight, palette.background);

      expect(
        _contrast(palette.playingInk, ground),
        greaterThanOrEqualTo(4.5),
        reason: '${theme.name}: the playing verse is too faint',
      );
      // The tint must not hide the page: ordinary text keeps a wide margin on
      // top of it.
      expect(
        _contrast(palette.text, ground),
        greaterThanOrEqualTo(7),
        reason: '${theme.name}: the highlight is too heavy for the text',
      );
      // And it must still be visible against the page it sits on.
      expect(
        _contrast(ground, palette.background),
        greaterThan(1.03),
        reason: '${theme.name}: the highlight has all but disappeared',
      );
    }
  });
}
