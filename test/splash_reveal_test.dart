import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/fajr_mark.dart';
import 'package:islamic_app/features/onboarding/presentation/widgets/splash_reveal.dart';

/// The opening animation: its numbers, and the cover that draws them.
void main() {
  group('SplashTimeline', () {
    test('the whole reveal fits the ~1.4–1.8 s brief', () {
      expect(
        SplashTimeline.duration.inMilliseconds,
        inInclusiveRange(1400, 1800),
      );
    });

    test('starts as the static splash and ends as nothing', () {
      expect(SplashTimeline.logoScale(0), 1);
      expect(SplashTimeline.logoBlur(0), 0);
      expect(SplashTimeline.logoOpacity(0), 1);
      expect(SplashTimeline.irisRadius(0), 0);
      expect(SplashTimeline.veilOpacity(0), 1);

      expect(SplashTimeline.logoOpacity(1), 0);
      expect(SplashTimeline.veilOpacity(1), 0);
      expect(SplashTimeline.irisRadius(1), greaterThan(1));
    });

    test('the logo only ever grows and blurs, and only ever fades out', () {
      var scale = 0.0;
      var blur = -1.0;
      var opacity = 2.0;
      var iris = -1.0;
      var veil = 2.0;
      for (var i = 0; i <= 100; i++) {
        final t = i / 100;
        expect(SplashTimeline.logoScale(t), greaterThanOrEqualTo(scale));
        expect(SplashTimeline.logoBlur(t), greaterThanOrEqualTo(blur));
        expect(SplashTimeline.logoOpacity(t), lessThanOrEqualTo(opacity));
        expect(SplashTimeline.irisRadius(t), greaterThanOrEqualTo(iris));
        expect(SplashTimeline.veilOpacity(t), lessThanOrEqualTo(veil));
        scale = SplashTimeline.logoScale(t);
        blur = SplashTimeline.logoBlur(t);
        opacity = SplashTimeline.logoOpacity(t);
        iris = SplashTimeline.irisRadius(t);
        veil = SplashTimeline.veilOpacity(t);
      }
    });

    test('the window starts opening before the logo has fully gone', () {
      // The reveal must overlap the pop — a gap between "logo gone" and "app
      // visible" would flash an empty backdrop.
      final logoGone = [
        for (var i = 0; i <= 100; i++) i / 100,
      ].firstWhere((t) => SplashTimeline.logoOpacity(t) == 0);
      final windowOpens = [
        for (var i = 0; i <= 100; i++) i / 100,
      ].firstWhere((t) => SplashTimeline.irisRadius(t) > 0);
      expect(windowOpens, lessThan(logoGone));
    });

    test('the glass bar materializes last', () {
      expect(SplashTimeline.chromeVisible(0), isFalse);
      expect(SplashTimeline.chromeVisible(0.5), isFalse);
      expect(SplashTimeline.chromeVisible(1), isTrue);
      // After the window is mostly open, before the cover has finished.
      expect(SplashTimeline.chromeAt, greaterThan(0.6));
      expect(SplashTimeline.chromeAt, lessThan(1));
    });

    test('reduce motion is a short plain fade', () {
      expect(
        SplashTimeline.reducedDuration,
        lessThan(const Duration(milliseconds: 400)),
      );
      expect(SplashTimeline.reducedOpacity(0), 1);
      expect(SplashTimeline.reducedOpacity(1), 0);
    });
  });

  group('SplashCover', () {
    Widget host(Animation<double> progress, {bool reduce = false}) {
      return MaterialApp(
        theme: AppTheme.from(AppTokens.light),
        home: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              const Center(child: Text('the app')),
              SplashCover(progress: progress, reduceMotion: reduce),
            ],
          ),
        ),
      );
    }

    testWidgets('at 0 it is the logo alone, in the middle of the screen', (
      tester,
    ) async {
      await tester.pumpWidget(host(const AlwaysStoppedAnimation(0)));
      final cover = find.byType(SplashCover);
      expect(
        find.descendant(of: cover, matching: find.byType(Text)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: cover,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(
        tester.getCenter(find.byType(FajrMark)),
        tester.getCenter(cover),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('mid-pop it draws without errors', (tester) async {
      for (final t in [0.1, 0.3, 0.5, 0.8, 0.97]) {
        await tester.pumpWidget(host(AlwaysStoppedAnimation(t)));
        expect(tester.takeException(), isNull, reason: 't=$t');
      }
    });

    testWidgets('at 1 it is gone and no longer blocks touches', (tester) async {
      await tester.pumpWidget(host(const AlwaysStoppedAnimation(1)));
      expect(find.byType(FajrMark), findsNothing);
      expect(find.text('the app'), findsOneWidget);
    });

    testWidgets('it blocks touches until the window is wide open', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(onTap: () => taps++),
                const SplashCover(progress: AlwaysStoppedAnimation(0.2)),
              ],
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(10, 10));
      expect(taps, 0, reason: 'the cover must swallow the tap');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(onTap: () => taps++),
                const SplashCover(progress: AlwaysStoppedAnimation(0.8)),
              ],
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(10, 10));
      expect(taps, 1, reason: 'late in the reveal the app is already usable');
    });

    testWidgets('reduce motion draws a plain fade', (tester) async {
      await tester.pumpWidget(
        host(const AlwaysStoppedAnimation(0.5), reduce: true),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(FajrMark), findsOneWidget);
    });
  });
}
