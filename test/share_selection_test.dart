import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/domain/share_selection.dart';

void main() {
  group('ShareSelection', () {
    test('add keeps order and refuses duplicates', () {
      var s = const ShareSelection.empty().add('a').add('b').add('a');
      expect(s.ids, ['a', 'b']);
      expect(s.contains('b'), isTrue);
      s = s.remove('a');
      expect(s.ids, ['b']);
    });

    test('toggle adds then removes', () {
      var s = const ShareSelection.empty().toggle('x');
      expect(s.ids, ['x']);
      s = s.toggle('x');
      expect(s.isEmpty, isTrue);
    });

    test(
      'reorder follows ReorderableListView.onReorder (pre-removal index)',
      () {
        const s = ShareSelection(['a', 'b', 'c', 'd']);
        expect(s.reorder(0, 3).ids, ['b', 'c', 'a', 'd']); // a dragged below c
        expect(s.reorder(3, 0).ids, ['d', 'a', 'b', 'c']);
        expect(s.reorder(1, 2).ids, ['a', 'b', 'c', 'd']); // dropped in place
        expect(s.reorder(0, 4).ids, ['b', 'c', 'd', 'a']); // to the very end
        expect(s.reorder(9, 0).ids, s.ids);
      },
    );

    test('move follows onReorderItem (final index)', () {
      const s = ShareSelection(['a', 'b', 'c']);
      expect(s.move(0, 2).ids, ['b', 'c', 'a']);
      expect(s.move(2, 0).ids, ['c', 'a', 'b']);
      expect(s.move(1, 1).ids, s.ids);
      expect(s.move(0, 99).ids, ['b', 'c', 'a']);
    });

    test('sameAs compares order as well as content', () {
      expect(
        const ShareSelection([
          'a',
          'b',
        ]).sameAs(const ShareSelection(['a', 'b'])),
        isTrue,
      );
      expect(
        const ShareSelection([
          'a',
          'b',
        ]).sameAs(const ShareSelection(['b', 'a'])),
        isFalse,
      );
      expect(
        const ShareSelection(['a']).sameAs(const ShareSelection(['a', 'b'])),
        isFalse,
      );
    });
  });

  group('ShareLength', () {
    ShareableZikr zikr(int chars) =>
        ShareableZikr(id: '$chars', text: 'ا' * chars, reference: 'مسلم');

    test('the built-in sets are comfortable', () {
      for (final period in AzkarSharePeriod.values) {
        expect(
          ShareLength.tooLong(AzkarShareSet.period(period).items),
          isFalse,
        );
      }
    });

    test('a long text or too many lines raises the soft warning', () {
      expect(ShareLength.tooLong([zikr(600)]), isFalse);
      expect(ShareLength.tooLong([zikr(1500), zikr(1500)]), isTrue);
      expect(
        ShareLength.tooLong([for (var i = 0; i < 10; i++) zikr(20)]),
        isTrue,
      );
      expect(ShareLength.tooLong(const []), isFalse);
    });
  });
}
