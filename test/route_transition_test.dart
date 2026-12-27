import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/ambient_clock.dart';
import 'package:islamic_app/core/widgets/app_scaffold.dart';
import 'package:islamic_app/core/widgets/route_rest.dart';

void main() {
  final clock = AmbientClock.instance;
  const step = Duration(milliseconds: 50);
  late GlobalKey<NavigatorState> navigator;

  Widget page() => const MeshBackground(
    animated: true,
    child: SizedBox.expand(key: ValueKey('page')),
  );

  Widget app({Widget? home}) {
    navigator = GlobalKey<NavigatorState>();
    return MaterialApp(
      navigatorKey: navigator,
      theme: AppTheme.from(AppTokens.light),
      home: home ?? page(),
    );
  }

  Future<void> push(WidgetTester tester, {Widget? child}) async {
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => child ?? page()),
    );
    await tester.pump();
  }

  /// How far the ambient motion got while [frames] went by.
  Future<double> movedIn(WidgetTester tester, int frames) async {
    final before = clock.seconds;
    for (var i = 0; i < frames; i++) {
      await tester.pump(step);
    }
    return clock.seconds - before;
  }

  /// How often a backdrop was repainted while [body] ran.
  Future<int> washes(Future<void> Function() body) async {
    var count = 0;
    debugOnProfilePaint = (object) {
      if (object is RenderCustomPaint &&
          '${object.painter.runtimeType}' == '_MeshPainter') {
        count++;
      }
    };
    await body();
    debugOnProfilePaint = null;
    return count;
  }

  // The clock never lets the tester settle, so time is stepped past instead.
  Future<void> finish(WidgetTester tester) => movedIn(tester, 20);

  testWidgets('rests during a push and a pop and resumes after', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(await movedIn(tester, 10), greaterThan(.4));

    await push(tester);
    expect(await movedIn(tester, 8), 0);
    await finish(tester);
    expect(clock.isHeld, isFalse);
    expect(await movedIn(tester, 10), greaterThan(.4));

    navigator.currentState!.pop();
    await tester.pump();
    expect(await movedIn(tester, 6), 0);
    await finish(tester);
    expect(clock.isHeld, isFalse);
    expect(await movedIn(tester, 10), greaterThan(.4));
  });

  testWidgets('does not redraw a backdrop while the page slides', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await movedIn(tester, 10);
    await push(tester);
    await tester.pump(const Duration(milliseconds: 1));

    // The page that is arriving is painted once; after that nothing changes.
    await tester.pump(step);
    final during = await washes(() => movedIn(tester, 7).then((_) {}));
    expect(during, 0);

    await finish(tester);
    final after = await washes(() => movedIn(tester, 7).then((_) {}));
    expect(after, greaterThan(3));
  });

  testWidgets('an arriving page already wears the current pose', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await movedIn(tester, 100);
    await push(tester);

    final paints = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
        .map((paint) => paint.painter)
        .where((painter) => '${painter.runtimeType}' == '_MeshPainter');
    final poses = {
      for (final painter in paints)
        ((painter! as dynamic).clock as ValueNotifier<double>).value,
    };
    expect(poses, hasLength(1));
    await finish(tester);
  });

  testWidgets('rests while a finger drags the page back, then resumes', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await push(tester);
    await finish(tester);

    // Dragged a little and let go: the swipe is cancelled.
    final gesture = await tester.startGesture(const Offset(5, 300));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();
    expect(navigator.currentState!.userGestureInProgress, isTrue);
    expect(await movedIn(tester, 8), 0);

    // All the way back, finger still down.
    await gesture.moveBy(const Offset(-200, 0));
    expect(await movedIn(tester, 8), 0);

    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await finish(tester);
    expect(navigator.currentState!.canPop(), isTrue);
    expect(clock.isHeld, isFalse);
    expect(await movedIn(tester, 10), greaterThan(.4));

    // Carried through: the page goes and nothing stays held.
    final away = await tester.startGesture(const Offset(5, 300));
    await away.moveBy(const Offset(40, 0));
    await away.moveBy(const Offset(600, 0));
    await away.up();
    await finish(tester);
    expect(navigator.currentState!.canPop(), isFalse);
    expect(clock.isHeld, isFalse);
  });

  testWidgets('a second push during the first keeps it resting', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await push(tester);
    await movedIn(tester, 6);
    await push(tester);
    // Past the end of the first slide, short of the end of the second.
    expect(await movedIn(tester, 7), 0);
    await finish(tester);
    expect(clock.isHeld, isFalse);

    navigator.currentState!
      ..pop()
      ..pop();
    await tester.pump();
    await finish(tester);
    expect(clock.isHeld, isFalse);
  });

  testWidgets('a page knows while it is arriving', (tester) async {
    final seen = <bool>[];
    Widget probe() => Builder(
      builder: (context) {
        seen.add(RouteRest.isArriving(context));
        return const SizedBox.expand();
      },
    );
    await tester.pumpWidget(app(home: probe()));
    expect(seen, [false]);

    seen.clear();
    await push(tester, child: probe());
    expect(seen.first, isTrue);
    await tester.pumpAndSettle();
  });
}
