import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:islamic_app/features/quran/presentation/widgets/swipe_to_next_surah.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool atEnd,
    required bool enabled,
    required VoidCallback onCommit,
    Locale locale = const Locale('ar'),
  }) {
    return tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: SwipeToNextGesture(
            enabled: enabled,
            atEnd: ValueNotifier<bool>(atEnd),
            progress: ValueNotifier<double>(0),
            onCommit: onCommit,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }

  testWidgets('a long pull to the right at the end carries on (Arabic)', (
    tester,
  ) async {
    var committed = 0;
    await pump(tester, atEnd: true, enabled: true, onCommit: () => committed++);
    await tester.drag(find.byType(SwipeToNextGesture), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(committed, 1);
  });

  testWidgets('the same pull to the left does nothing in Arabic', (
    tester,
  ) async {
    var committed = 0;
    await pump(tester, atEnd: true, enabled: true, onCommit: () => committed++);
    await tester.drag(find.byType(SwipeToNextGesture), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(committed, 0);
  });

  testWidgets('mid-Surah, a sideways swipe is not a request to leave', (
    tester,
  ) async {
    var committed = 0;
    await pump(
      tester,
      atEnd: false,
      enabled: true,
      onCommit: () => committed++,
    );
    await tester.drag(find.byType(SwipeToNextGesture), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(committed, 0);
  });

  testWidgets('switched off in settings, it never fires', (tester) async {
    var committed = 0;
    await pump(
      tester,
      atEnd: true,
      enabled: false,
      onCommit: () => committed++,
    );
    await tester.drag(find.byType(SwipeToNextGesture), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(committed, 0);
  });

  testWidgets('a short pull springs back without leaving', (tester) async {
    var committed = 0;
    await pump(tester, atEnd: true, enabled: true, onCommit: () => committed++);
    await tester.drag(find.byType(SwipeToNextGesture), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(committed, 0);
  });

  testWidgets('in a left-to-right language the pull is to the left', (
    tester,
  ) async {
    var committed = 0;
    await pump(
      tester,
      atEnd: true,
      enabled: true,
      onCommit: () => committed++,
      locale: const Locale('en'),
    );
    await tester.drag(find.byType(SwipeToNextGesture), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(committed, 0);
    await tester.drag(find.byType(SwipeToNextGesture), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(committed, 1);
  });

  Future<void> pumpPages(
    WidgetTester tester, {
    required int pages,
    required ValueNotifier<bool> atEnd,
    required VoidCallback onCommit,
  }) {
    final controller = PageController();
    return tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: OverscrollToNextSurah(
            enabled: true,
            atEnd: atEnd,
            progress: ValueNotifier<double>(0),
            onCommit: onCommit,
            child: PageView.builder(
              controller: controller,
              physics: const ClampingScrollPhysics(),
              itemCount: pages,
              onPageChanged: (i) => atEnd.value = i == pages - 1,
              itemBuilder: (_, i) => Center(child: Text('page $i')),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'in the page view, a swipe to the right turns forward in Arabic',
    (tester) async {
      await pumpPages(
        tester,
        pages: 3,
        atEnd: ValueNotifier<bool>(false),
        onCommit: () {},
      );
      expect(find.text('page 0'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(500, 0));
      await tester.pumpAndSettle();
      expect(find.text('page 1'), findsOneWidget);
    },
  );

  testWidgets('past the last page, the pull carries on to the next Surah', (
    tester,
  ) async {
    var committed = 0;
    await pumpPages(
      tester,
      pages: 2,
      atEnd: ValueNotifier<bool>(false),
      onCommit: () => committed++,
    );
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(committed, 0, reason: 'the first turn only reaches the last page');
    await tester.drag(find.byType(PageView), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(committed, 1);
  });
}
