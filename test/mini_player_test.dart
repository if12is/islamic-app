import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/now_playing_strip.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;

/// The mini-player's anatomy: what it shows (title, subtitle, progress), in
/// both shapes (above the bar, and condensed beside it), and that it fits.
void main() {
  NowPlayingEntry entry({
    String title = 'سورة الكهف',
    String subtitle = 'مشاري العفاسي',
    bool live = false,
    bool withSkip = true,
  }) => NowPlayingEntry(
    icon: live ? Icons.radio_rounded : Icons.menu_book_rounded,
    title: title,
    subtitle: subtitle,
    playing: true,
    loading: false,
    onToggle: () async {},
    onStop: () async {},
    onOpen: () {},
    onSkip: withSkip && !live ? () async {} : null,
    isLive: live,
  );

  PlaybackProgress at(double fraction, {Duration? total}) => PlaybackProgress(
    positions: Stream<Duration>.multi(
      (c) => c.add(Duration(seconds: (600 * fraction).round())),
    ),
    duration: () => total ?? const Duration(minutes: 10),
  );

  Widget host(
    Widget child, {
    double width = 390,
    bool dark = false,
    TextDirection direction = TextDirection.rtl,
    bool inline = false,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    final slot = inline ? width - 148 : width - 42;
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(night),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder:
            (context, child) => AppGlassScope(
              lightTokens: light,
              darkTokens: night,
              child: child!,
            ),
        home: Directionality(
          textDirection: direction,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: slot,
                child: lg.GlassTabBarAccessoryPlacementScope(
                  placement:
                      inline
                          ? lg.GlassTabBarAccessoryPlacement.inline
                          : lg.GlassTabBarAccessoryPlacement.expanded,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void viewport(WidgetTester tester, double width) {
    tester.view.physicalSize = Size(width, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('playbackFraction', () {
    test('is position over duration, clamped', () {
      expect(
        playbackFraction(
          const Duration(minutes: 2),
          const Duration(minutes: 10),
        ),
        closeTo(0.2, 1e-9),
      );
      expect(
        playbackFraction(
          const Duration(minutes: 11),
          const Duration(minutes: 10),
        ),
        1,
      );
      expect(playbackFraction(Duration.zero, const Duration(minutes: 10)), 0);
    });

    test('is null while the duration is unknown or the stream is live', () {
      expect(playbackFraction(const Duration(seconds: 5), null), isNull);
      expect(
        playbackFraction(const Duration(seconds: 5), Duration.zero),
        isNull,
      );
    });
  });

  group('MiniPlayerProgressBar', () {
    testWidgets('follows the player position', (tester) async {
      viewport(tester, 390);
      final positions = StreamController<Duration>.broadcast();
      addTearDown(positions.close);
      final progress = PlaybackProgress(
        positions: positions.stream,
        duration: () => const Duration(minutes: 10),
      );

      await tester.pumpWidget(host(MiniPlayerProgressBar(progress: progress)));

      double value() =>
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value!;

      positions.add(const Duration(minutes: 4));
      await tester.pump();
      await tester.pump();
      expect(value(), closeTo(0.4, 1e-9));

      positions.add(const Duration(minutes: 10));
      await tester.pump();
      await tester.pump();
      expect(value(), 1);

      positions.add(Duration.zero);
      await tester.pump();
      await tester.pump();
      expect(value(), 0);
    });

    testWidgets('fades out, keeping its place, while the duration is unknown', (
      tester,
    ) async {
      viewport(tester, 390);
      await tester.pumpWidget(
        host(MiniPlayerProgressBar(progress: at(0.4, total: Duration.zero))),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0,
      );
      expect(
        tester.getSize(find.byType(MiniPlayerProgressBar)).height,
        MiniPlayerProgressBar.height,
      );
    });

    testWidgets('a live stream shows a live rule, not a bar', (tester) async {
      viewport(tester, 390);
      await tester.pumpWidget(
        host(MiniPlayerProgressBar(progress: at(0), live: true)),
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('MiniPlayerCapsule · expanded', () {
    testWidgets('shows title, subtitle, progress, play and skip', (
      tester,
    ) async {
      viewport(tester, 390);
      await tester.pumpWidget(
        host(MiniPlayerCapsule(entry: entry(), progress: at(0.4))),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('سورة الكهف'), findsOneWidget);
      expect(find.text('مشاري العفاسي'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(0.4, 1e-9),
      );
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      expect(find.byIcon(Icons.forward_30_rounded), findsOneWidget);
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byType(MiniPlayerCapsule),
                matching: find.byType(lg.GlassContainer),
              ),
            )
            .height,
        MiniPlayer.height,
      );
    });

    testWidgets('live radio shows the live rule and no skip', (tester) async {
      viewport(tester, 390);
      await tester.pumpWidget(
        host(
          MiniPlayerCapsule(
            entry: entry(
              title: 'إذاعة القرآن الكريم',
              subtitle: 'بث مباشر',
              live: true,
            ),
            progress: at(0),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.forward_30_rounded), findsNothing);
      expect(find.text('بث مباشر'), findsOneWidget);
    });
  });

  group('MiniPlayerCapsule · condensed beside the tab circle', () {
    testWidgets('is as tall as the circle, with title, ring and no skip', (
      tester,
    ) async {
      viewport(tester, 390);
      await tester.pumpWidget(
        host(
          inline: true,
          MiniPlayerCapsule(entry: entry(), progress: at(0.4)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.text('سورة الكهف'),
        findsOneWidget,
        reason: 'the title shows',
      );
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      expect(find.byIcon(Icons.forward_30_rounded), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(
        ring.value,
        closeTo(0.4, 1e-9),
        reason: 'the ring is the progress',
      );

      final glass = find.descendant(
        of: find.byType(MiniPlayerCapsule),
        matching: find.byType(lg.GlassContainer),
      );
      expect(
        tester.getSize(glass).height,
        MiniPlayerCapsule.condensedHeight,
        reason: 'same height as the condensed tab circle and the search button',
      );
      // And on the same centre line as the accessory slot the package centres.
      expect(
        tester.getCenter(glass).dy,
        tester.getCenter(find.byType(MiniPlayerCapsule)).dy,
      );
    });

    testWidgets('the subtitle joins the title when there is room', (
      tester,
    ) async {
      viewport(tester, 768);
      await tester.pumpWidget(
        host(
          inline: true,
          width: 768,
          MiniPlayerCapsule(entry: entry(), progress: at(0.4)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('مشاري العفاسي'), findsOneWidget);
    });

    testWidgets('live radio shows a steady ring, not a fill', (tester) async {
      viewport(tester, 390);
      await tester.pumpWidget(
        host(
          inline: true,
          MiniPlayerCapsule(
            entry: entry(title: 'إذاعة', subtitle: 'بث مباشر', live: true),
            progress: at(0),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(ring.value, 1);
    });
  });

  group('tap targets', () {
    for (final inline in [false, true]) {
      testWidgets('play and skip are at least 44 px · inline=$inline', (
        tester,
      ) async {
        viewport(tester, 320);
        await tester.pumpWidget(
          host(
            width: 320,
            inline: inline,
            MiniPlayerCapsule(entry: entry(), progress: at(0.4)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        for (final target in tester.widgetList<InkResponse>(
          find.byType(InkResponse),
        )) {
          expect(target, isNotNull);
        }
        for (final element in find.byType(InkResponse).evaluate()) {
          final size = (element.renderObject! as RenderBox).size;
          expect(size.width, greaterThanOrEqualTo(44));
          expect(size.height, greaterThanOrEqualTo(44));
        }
      });
    }
  });

  group('never overflows', () {
    for (final width in [320.0, 390.0, 768.0]) {
      for (final dark in [false, true]) {
        for (final direction in TextDirection.values) {
          for (final inline in [false, true]) {
            testWidgets(
              '${width.toInt()} · ${dark ? 'dark' : 'light'} · ${direction.name}'
              ' · ${inline ? 'condensed' : 'expanded'} · long title, 1.3× text',
              (tester) async {
                viewport(tester, width);
                await tester.pumpWidget(
                  MediaQuery(
                    data: const MediaQueryData(
                      textScaler: TextScaler.linear(1.3),
                    ),
                    child: host(
                      width: width,
                      dark: dark,
                      direction: direction,
                      inline: inline,
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MiniPlayerCapsule(
                            entry: entry(
                              title: 'سورة آل عمران والبقرة والنساء والمائدة',
                              subtitle:
                                  'الشيخ عبد الرحمن السديس إمام الحرم المكي',
                            ),
                            progress: at(0.4),
                          ),
                          MiniPlayerCapsule(
                            entry: entry(
                              title: 'إذاعة القرآن الكريم من القاهرة',
                              subtitle: 'بث مباشر',
                              live: true,
                            ),
                            progress: at(0),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
                await tester.pump(const Duration(milliseconds: 500));
                expect(tester.takeException(), isNull);
              },
            );
          }
        }
      }
    }
  });
}
