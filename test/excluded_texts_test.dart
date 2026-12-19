import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Wordings the source check excluded as weak must not appear anywhere in
/// the app, whatever screen draws them.
void main() {
  test('no excluded wording ships in lib/', () {
    const excluded = [
      'لك صمت',
      'لَكَ صُمْتُ',
      'أوله رحمة',
      'أَوَّلُهُ رَحْمَةٌ',
    ];
    final hits = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (excluded.any(line.contains)) hits.add('${file.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });
}
