import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/share/share_style.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/presentation/widgets/azkar_share_card.dart';

/// A long list of azkar must spread across the card, with smaller type, and
/// not be drawn large and shrunk whole into a narrow column in the middle.
/// (The test font is far wider than the Arabic faces, so the bar is low: the
/// old card measured about a tenth of the width here.)
void main() {
  for (final ratio in ShareRatio.values) {
    testWidgets('the morning list fills the ${ratio.name} card width', (
      tester,
    ) async {
      final canvas = ratio.size;
      tester.view.physicalSize = canvas;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final style = ShareSurface.azkar.defaults.copyWith(ratio: ratio);
      final set = AzkarShareSet.period(AzkarSharePeriod.morning);
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: AzkarShareCard(set: set, style: style),
          ),
        ),
      );
      await tester.pump();

      final first = find.text(set.items.first.text);
      expect(first, findsOneWidget);
      final rect = tester.getRect(first);
      expect(
        rect.width,
        greaterThan(canvas.width * 0.35),
        reason: 'the text column is ${rect.width} of ${canvas.width}',
      );
    });
  }
}
