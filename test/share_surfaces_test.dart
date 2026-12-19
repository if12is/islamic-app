import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/share/share_background.dart';
import 'package:islamic_app/core/share/share_capture.dart';
import 'package:islamic_app/core/share/share_palette.dart';
import 'package:islamic_app/core/share/share_shell.dart';
import 'package:islamic_app/core/share/share_style.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/presentation/widgets/azkar_share_card.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/imsakiya_share_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/imsakiya_poster.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/data/services/video_encode_plan.dart';
import 'package:islamic_app/features/quran/domain/ayah_video_spec.dart';
import 'package:islamic_app/features/quran/presentation/widgets/ayah_share_card.dart';
import 'package:islamic_app/features/quran/presentation/widgets/ayah_video_frame.dart';

const _backgrounds = <String, ShareBackground>{
  'photo': ShareBackground.photo('P01'),
  'dark photo': ShareBackground.photo('P20'),
  'simple': ShareBackground.simple('S06'),
  'pattern': ShareBackground.pattern(
    SharePattern.khatim,
    ShareColorway.emerald,
  ),
  'stars': ShareBackground.pattern(SharePattern.stars, ShareColorway.night),
  'lattice': ShareBackground.pattern(SharePattern.lattice, ShareColorway.ivory),
  'arches': ShareBackground.pattern(SharePattern.arches, ShareColorway.sage),
  'rosette': ShareBackground.pattern(SharePattern.rosette, ShareColorway.ivory),
};

Future<void> _show(WidgetTester tester, Size size, Widget card) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: MediaQueryData(size: size),
        child: Align(alignment: Alignment.topLeft, child: card),
      ),
    ),
  );
  await tester.pump();
}

List<ImsakiyaEntry> _month() => [
  for (var day = 1; day <= 30; day++)
    ImsakiyaEntry(
      hijriDay: day,
      gregorian: DateTime(2027, 2, 7 + day),
      weekday:
          const [
            'الأحد',
            'الاثنين',
            'الثلاثاء',
            'الأربعاء',
            'الخميس',
            'الجمعة',
            'السبت',
          ][(7 + day) % 7],
      imsak: '٤:٣٨ ص',
      fajr: '٤:٤٨ ص',
      maghrib: '٥:٥٣ م',
    ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final long = QuranLocalService.verse(2, 282);
  final short = QuranLocalService.verse(94, 5);
  final labels = ImsakiyaSharePage.arabicLabels();

  group('A verse card fits every layout and shape', () {
    for (final ratio in ShareRatio.values) {
      for (final layout in ShareLayout.values) {
        for (final entry in _backgrounds.entries) {
          testWidgets('${ratio.label} ${layout.code} ${entry.key}', (
            tester,
          ) async {
            final style = ShareStyle(
              background: entry.value,
              layout: layout,
              ratio: ratio,
              showTranslation: true,
            );
            await _show(
              tester,
              ratio.size,
              AyahShareCard(
                verses: [short, QuranLocalService.verse(94, 6)],
                style: style,
                translation:
                    'So, surely with hardship comes ease. Surely with hardship comes ease.',
              ),
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('the longest verse in the Quran shrinks to fit, never clips', (
      tester,
    ) async {
      await _show(
        tester,
        ShareRatio.square.size,
        AyahShareCard(
          verses: [long],
          style: const ShareStyle(
            background: ShareBackground.simple('S01'),
            ratio: ShareRatio.square,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final box = tester.getRect(find.byType(ShareCard));
      expect(box.size, ShareRatio.square.size);
    });

    test('auto size gets smaller as the text grows and the shape tightens', () {
      expect(AyahShareCard.autoSize(30, ShareRatio.story), 104);
      expect(AyahShareCard.autoSize(500, ShareRatio.story), 40);
      expect(
        AyahShareCard.autoSize(200, ShareRatio.wide),
        lessThan(AyahShareCard.autoSize(200, ShareRatio.story)),
      );
    });
  });

  group('A dhikr card', () {
    final single = AzkarShareSet(
      title: 'أذكار الصباح',
      items: [
        ShareableZikr(
          id: 'a',
          text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
          count: 100,
          reference: 'رواه مسلم',
        ),
      ],
    );
    final list = AzkarShareSet.period(AzkarSharePeriod.morning);

    for (final ratio in ShareRatio.values) {
      for (final layout in ShareLayout.values) {
        testWidgets('single ${ratio.label} ${layout.code}', (tester) async {
          await _show(
            tester,
            ratio.size,
            AzkarShareCard(
              set: single,
              style: ShareStyle(
                background: const ShareBackground.photo('P05'),
                layout: layout,
                ratio: ratio,
                font: ShareFont.scheherazade,
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(
            find.textContaining('مرة'),
            layout == ShareLayout.minimal ? findsOneWidget : findsOneWidget,
          );
        });
        testWidgets('list ${ratio.label} ${layout.code}', (tester) async {
          await _show(
            tester,
            ratio.size,
            AzkarShareCard(
              set: list,
              style: ShareStyle(
                background: const ShareBackground.pattern(
                  SharePattern.stars,
                  ShareColorway.night,
                ),
                layout: layout,
                ratio: ratio,
                font: ShareFont.readex,
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    test('3 to 10 take the plural, 11 and over the singular', () {
      expect(AzkarShareCard.countUnit(3), 'مرات');
      expect(AzkarShareCard.countUnit(10), 'مرات');
      expect(AzkarShareCard.countUnit(33), 'مرة');
      expect(AzkarShareCard.countUnit(100), 'مرة');
    });
  });

  group('The imsakiya cards', () {
    for (final table in ImsakiyaTableStyle.values) {
      for (final entry in _backgrounds.entries) {
        testWidgets('month · ${table.name} · ${entry.key}', (tester) async {
          await _show(
            tester,
            const Size(1080, 3000),
            ImsakiyaPoster(
              entries: _month(),
              hijriYear: 1448,
              hijriMonth: 9,
              locationLabel: 'القاهرة، مصر',
              labels: labels,
              style: ShareStyle(
                background: entry.value,
                ratio: ShareRatio.story,
                extras: {'table': table.name},
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          final box = tester.getRect(find.byType(ShareCard));
          expect(box.width, 1080);
          expect(
            box.height,
            lessThan(3000),
            reason: 'a month fits a tall poster',
          );
        });
      }
    }

    testWidgets('month · the classic arch and lanterns', (tester) async {
      await _show(
        tester,
        const Size(1080, 3200),
        ImsakiyaPoster(
          entries: _month(),
          hijriYear: 1448,
          hijriMonth: 9,
          locationLabel: 'القاهرة، مصر',
          labels: labels,
          style: const ShareStyle(
            background: ShareBackground.pattern(
              SharePattern.classic,
              ShareColorway.ivory,
            ),
            extras: {'table': 'paper'},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    for (final ratio in ShareRatio.stills) {
      for (final table in ImsakiyaTableStyle.values) {
        testWidgets('ten days · ${ratio.label} · ${table.name}', (
          tester,
        ) async {
          await _show(
            tester,
            ratio.size,
            ImsakiyaSlide(
              entries: _month().sublist(20),
              hijriYear: 1448,
              hijriMonth: 9,
              locationLabel: 'القاهرة، مصر',
              labels: labels,
              subtitle: 'الأيام ٢١–٣٠ · العشر الأواخر',
              note: '✦ ليالي الوتر: ٢١ · ٢٣ · ٢٥ · ٢٧ · ٢٩',
              style: ShareStyle(
                background: const ShareBackground.photo('P20'),
                ratio: ratio,
                extras: {'table': table.name},
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('today · ${ratio.label} · western digits', (tester) async {
        await _show(
          tester,
          ratio.size,
          ImsakiyaTodayCard(
            entry: _month()[14],
            hijriYear: 1448,
            hijriMonth: 9,
            locationLabel: 'القاهرة، مصر',
            labels: labels,
            style: ShareStyle(
              background: const ShareBackground.photo('P13'),
              ratio: ratio,
              westernDigits: true,
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('4:38'), findsOneWidget);
      });
    }

    test('Western digits change the digits and nothing else', () {
      expect(westernDigitsOf('٤:٣٨ ص'), '4:38 ص');
      expect(westernDigitsOf('12:30 م'), '12:30 م');
    });

    test('the Gregorian span names the months in Arabic', () {
      expect(
        gregorianSpan(DateTime(2027, 2, 8), DateTime(2027, 3, 9)),
        '٨ فبراير – ٩ مارس ٢٠٢٧',
      );
      expect(
        gregorianSpan(DateTime(2026, 12, 20), DateTime(2027, 1, 18)),
        contains('٢٠٢٦'),
      );
    });
  });

  group('A video frame', () {
    final spec = AyahVideoSpec(
      surahNumber: 94,
      fromVerse: 4,
      toVerse: 6,
      reciterCode: 'x',
      reciterName: 'مشاري راشد العفاسي',
      fontSize: 80,
    );
    final verses = [
      for (var v = 4; v <= 6; v++) QuranLocalService.verse(94, v),
    ];

    for (final aspect in VideoAspect.values) {
      for (final layout in ShareLayout.values) {
        for (final layer in ShareLayer.values) {
          testWidgets('${aspect.name} ${layout.code} ${layer.name}', (
            tester,
          ) async {
            await _show(
              tester,
              Size(aspect.width.toDouble(), aspect.height.toDouble()),
              AyahVideoFrame(
                spec: spec.copyWith(
                  aspect: aspect,
                  style: spec.style.copyWith(
                    layout: layout,
                    background: const ShareBackground.photo('P20'),
                  ),
                ),
                verses: verses,
                activeVerse: 5,
                playhead: const VideoPlayhead(
                  elapsed: Duration(seconds: 7),
                  total: Duration(seconds: 18),
                ),
                layer: layer,
              ),
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    test(
      'the timer reads in Arabic-Indic digits unless Western ones are chosen',
      () {
        expect(
          VideoPlayhead.clock(const Duration(seconds: 67), western: false),
          '١:٠٧',
        );
        expect(
          VideoPlayhead.clock(const Duration(seconds: 67), western: true),
          '1:07',
        );
      },
    );
  });

  textScaleTests();

  group('Capturing a card', () {
    testWidgets('the PNG is the size of the export, not of the screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Center(
              child: FittedBox(
                child: RepaintBoundary(
                  key: key,
                  child: AyahShareCard(
                    verses: [short],
                    style: const ShareStyle(
                      background: ShareBackground.photo('P01'),
                      layout: ShareLayout.framed,
                      ratio: ShareRatio.post,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final bytes = await tester.runAsync(() => ShareCapture.png(key));
      expect(bytes, isNotNull);
      final image = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(bytes!);
        return (await codec.getNextFrame()).image;
      });
      expect(image!.width, 1080);
      expect(image.height, 1350);
    });
  });

  group('How a video is cut and encoded', () {
    final timeline = VideoTimeline.fromDurations({
      4: const Duration(milliseconds: 4200),
      5: const Duration(milliseconds: 6100),
      6: const Duration(milliseconds: 7700),
    });

    test('without a bar each verse is one still', () {
      final slices = timeline.slices();
      expect(slices.map((s) => s.verseNumber), [4, 5, 6]);
      expect(slices.last.start + slices.last.duration, timeline.total);
    });

    test(
      'with a bar a verse is cut into equal pieces on its own boundaries',
      () {
        final slices = timeline.slices(step: const Duration(seconds: 2));
        expect(slices.map((s) => s.verseNumber), [
          4,
          4,
          4,
          5,
          5,
          5,
          5,
          6,
          6,
          6,
          6,
        ]);
        // They add up to the video exactly, with no gap and no overlap.
        var elapsed = Duration.zero;
        for (final s in slices) {
          expect(s.start, elapsed);
          expect(s.duration, lessThanOrEqualTo(const Duration(seconds: 2)));
          elapsed += s.duration;
        }
        expect(elapsed, timeline.total);
        // The lit verse changes exactly where the recitation does.
        expect(slices[3].start, const Duration(milliseconds: 4200));
      },
    );

    test(
      'a long recitation is stretched so it never needs hundreds of stills',
      () {
        expect(
          VideoTimeline.sliceStep(const Duration(seconds: 30)),
          const Duration(seconds: 1),
        );
        expect(
          VideoTimeline.sliceStep(const Duration(minutes: 9)),
          const Duration(seconds: 6),
        );
      },
    );

    test('the playlist repeats its last still and lists every slice', () {
      final slices = timeline.slices(step: const Duration(seconds: 3));
      final list = VideoEncodePlan.sliceList(slices, [
        for (var i = 0; i < slices.length; i++) '/w/f$i.png',
      ]);
      expect("file '".allMatches(list).length, slices.length + 1);
      expect(
        list.trim().split('\n').last,
        "file '/w/f${slices.length - 1}.png'",
      );
    });

    test('the drifting-photograph command layers text over a slow push-in', () {
      final command = VideoEncodePlan.layeredCommand(
        frameListPath: '/w/frames.txt',
        audioListPath: '/w/audio.txt',
        backgroundPath: '/w/bg.png',
        outputPath: '/w/out.mp4',
        aspect: VideoAspect.portrait,
        total: const Duration(seconds: 18),
      );
      expect(command, contains('zoompan'));
      expect(command, contains('s=1080x1920'));
      expect(command, contains('format=rgba'));
      expect(command, contains('overlay=0:0:shortest=1'));
      expect(command, contains('format=yuv420p'));
      expect(command, contains('-c:v libx264'));
      expect(command, contains('-c:a aac'));
      expect(command, contains('+faststart'));
      expect(command, contains('-t 18.000'));
      // The push is spread over every frame of the video: 18 s at 25 fps.
      expect(command, contains('on/450'));
      expect(command, contains('-preset superfast'));
    });
  });
}

void textScaleTests() {
  testWidgets('a card ignores the phone\'s text size', (tester) async {
    TextScaler? seen;
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: ShareCard(
            style: const ShareStyle(
              background: ShareBackground.simple('S01'),
              ratio: ShareRatio.square,
            ),
            child: Builder(
              builder: (context) {
                seen = MediaQuery.textScalerOf(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    expect(seen, TextScaler.noScaling);
  });
}
