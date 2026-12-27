import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/widgets/ambient_clock.dart';
import 'package:islamic_app/core/widgets/app_scaffold.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';

void main() {
  final clock = AmbientClock.instance;

  Widget app({bool ticking = true}) => MaterialApp(
    theme: AppTheme.from(AppTokens.light),
    builder: (context, child) => AmbientScrollGate(child: child!),
    home: TickerMode(
      enabled: ticking,
      child: MeshBackground(
        animated: true,
        child: ListView(
          children: [
            for (var i = 0; i < 40; i++) const SizedBox(height: 80),
          ],
        ),
      ),
    ),
  );

  Future<double> movedIn(WidgetTester tester, Duration time) async {
    final before = clock.seconds;
    for (var t = Duration.zero; t < time; t += AmbientClock.frame) {
      await tester.pump(AmbientClock.frame);
    }
    return clock.seconds - before;
  }

  testWidgets('moves at its own pace, not once a vsync', (tester) async {
    await tester.pumpWidget(app());
    var beats = 0;
    void count() => beats++;
    clock.addListener(count);
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(microseconds: 8333));
    }
    clock.removeListener(count);
    expect(beats, inInclusiveRange(18, 21));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('holds still during a scroll and resumes after', (tester) async {
    await tester.pumpWidget(app());
    expect(await movedIn(tester, const Duration(seconds: 1)), greaterThan(.9));

    final gesture = await tester.startGesture(const Offset(400, 500));
    await gesture.moveBy(const Offset(0, -60));
    final before = clock.seconds;
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(AmbientClock.frame);
    }
    expect(clock.seconds, before);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(await movedIn(tester, const Duration(seconds: 1)), greaterThan(.5));
  });

  testWidgets('stops behind the notification shade', (tester) async {
    await tester.pumpWidget(app());
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    expect(clock.isRunning, isFalse);
    expect(await movedIn(tester, const Duration(seconds: 1)), 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(clock.isRunning, isTrue);
  });

  testWidgets('runs no timer for a covered page', (tester) async {
    await tester.pumpWidget(app());
    expect(clock.isRunning, isTrue);
    await tester.pumpWidget(app(ticking: false));
    expect(clock.isRunning, isFalse);
  });
}
