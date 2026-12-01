import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/localization/app_localizations.dart';
import 'package:islamic_app/core/localization/extra/strings_extra.dart';

/// Every `context.tr('…')` in the app must resolve.
///
/// A missing key does not crash — it renders the key itself, which is how
/// `prayer_times_today` ends up printed on a screen in production. Catching it
/// here costs nothing.
void main() {
  final english = AppLocalizations.keysFor('en');
  final arabic = AppLocalizations.keysFor('ar');

  test('both languages define the same keys', () {
    expect(
      english.difference(arabic),
      isEmpty,
      reason: 'defined in English but missing in Arabic',
    );
    expect(
      arabic.difference(english),
      isEmpty,
      reason: 'defined in Arabic but missing in English',
    );
  });

  test('every key the code asks for exists', () {
    final pattern = RegExp(r"""(?:context|\w+)\.tr\(\s*'([a-z0-9_]+)'""");
    final missing = <String, Set<String>>{};

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final source = entity.readAsStringSync();
      for (final match in pattern.allMatches(source)) {
        final key = match.group(1)!;
        if (!english.contains(key)) {
          missing.putIfAbsent(entity.path, () => <String>{}).add(key);
        }
      }
    }

    expect(
      missing,
      isEmpty,
      reason:
          'These keys are used but never defined:\n'
          '${missing.entries.map((e) => '${e.key}: ${e.value.join(', ')}').join('\n')}',
    );
  });

  test('the mushaf count line fills its placeholders', () {
    for (final language in ['en', 'ar']) {
      final line = AppLocalizations.translate(
        language,
        'mushaf_on_device',
        replacements: {'done': '3', 'total': '114'},
      );
      expect(line, isNot(contains('{done}')), reason: language);
      expect(line, isNot(contains('{total}')), reason: language);
      expect(line, contains('3'), reason: language);
      expect(line, contains('114'), reason: language);
    }
  });

  group('extra string files (strings_*.dart)', () {
    test('each file carries the same keys in English and Arabic', () {
      for (final (label, en, ar) in kExtraStrings) {
        expect(
          en.keys.toSet().difference(ar.keys.toSet()),
          isEmpty,
          reason: '$label: in English but missing in Arabic',
        );
        expect(
          ar.keys.toSet().difference(en.keys.toSet()),
          isEmpty,
          reason: '$label: in Arabic but missing in English',
        );
      }
    });

    test('no key is defined twice across extra files', () {
      final seen = <String, String>{};
      for (final (label, en, _) in kExtraStrings) {
        for (final key in en.keys) {
          expect(
            seen.containsKey(key),
            isFalse,
            reason: '"$key" is in both ${seen[key]} and $label',
          );
          seen[key] = label;
        }
      }
    });

    test('the merged dictionary resolves without tripping the assert', () {
      // Touching it performs the one-time merge; a duplicate with the base
      // dictionary would throw an AssertionError in debug right here.
      expect(AppLocalizations.ensureMerged, returnsNormally);
      for (final (_, en, ar) in kExtraStrings) {
        expect(english.containsAll(en.keys), isTrue);
        expect(arabic.containsAll(ar.keys), isTrue);
      }
    });

    test('mergeExtras adds new keys and never overrides existing ones', () {
      final merged = AppLocalizations.mergeExtras(
        const {
          'en': {'a': 'base a'},
          'ar': {'a': 'أساس'},
        },
        const [
          ('strings_x', {'b': 'extra b'}, {'b': 'إضافة'}),
        ],
      );
      expect(merged['en'], {'a': 'base a', 'b': 'extra b'});
      expect(merged['ar'], {'a': 'أساس', 'b': 'إضافة'});
    });

    test('mergeExtras refuses a duplicate key (debug assert)', () {
      expect(
        () => AppLocalizations.mergeExtras(
          const {
            'en': {'a': 'base a'},
            'ar': {'a': 'أساس'},
          },
          const [
            ('strings_x', {'a': 'sneaky'}, {'a': 'خفي'}),
          ],
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
