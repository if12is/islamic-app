import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/features/azkar/data/share_set_store.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/domain/share_selection.dart';
import 'package:islamic_app/features/azkar/presentation/providers/dua_share_providers.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  ProviderContainer container() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  List<String> defaultIds(AzkarSharePeriod p) => [
    for (final item in AzkarShareSet.period(p).items) item.id,
  ];

  test('nothing saved means the built-in set', () {
    final c = container();
    for (final period in AzkarSharePeriod.values) {
      expect(c.read(periodShareProvider(period)).ids, defaultIds(period));
    }
    expect(
      ShareSetStore.read(appPreferences, AzkarSharePeriod.morning),
      isNull,
    );
  });

  test(
    'a customised set is saved as ids and read back by a new session',
    () async {
      final first = container();
      final notifier = first.read(
        periodShareProvider(AzkarSharePeriod.morning).notifier,
      );
      final next = first
          .read(periodShareProvider(AzkarSharePeriod.morning))
          .remove(AzkarShareSet.defaultId(AzkarSharePeriod.morning, 2))
          .add('hisn:hisn_40:1')
          .add('quran:28:24');
      await notifier.update(next);

      expect(
        ShareSetStore.read(appPreferences, AzkarSharePeriod.morning),
        next.ids,
      );
      // The other period is untouched.
      expect(
        ShareSetStore.read(appPreferences, AzkarSharePeriod.evening),
        isNull,
      );

      final second = container();
      final restored = second.read(
        periodShareProvider(AzkarSharePeriod.morning),
      );
      expect(restored.ids, next.ids);
      expect(restored.ids.last, 'quran:28:24');
      expect(
        restored.contains(AzkarShareSet.defaultId(AzkarSharePeriod.morning, 2)),
        isFalse,
      );
    },
  );

  test('reordering is saved in the new order', () async {
    final c = container();
    final provider = periodShareProvider(AzkarSharePeriod.evening);
    await c.read(provider.notifier).update(c.read(provider).move(0, 3));
    final saved = ShareSetStore.read(appPreferences, AzkarSharePeriod.evening)!;
    expect(saved.length, 7);
    expect(saved[3], AzkarShareSet.defaultId(AzkarSharePeriod.evening, 1));
    expect(saved.first, AzkarShareSet.defaultId(AzkarSharePeriod.evening, 2));
  });

  test('reset goes back to the default and forgets the saved list', () async {
    final c = container();
    final provider = periodShareProvider(AzkarSharePeriod.morning);
    await c
        .read(provider.notifier)
        .update(const ShareSelection(['hisn:hisn_40:1']));
    expect(
      appPreferences.containsKey(
        ShareSetStore.keyFor(AzkarSharePeriod.morning),
      ),
      isTrue,
    );

    await c.read(provider.notifier).reset();
    expect(c.read(provider).ids, defaultIds(AzkarSharePeriod.morning));
    expect(
      appPreferences.containsKey(
        ShareSetStore.keyFor(AzkarSharePeriod.morning),
      ),
      isFalse,
    );
    expect(c.read(provider.notifier).isCustomised, isFalse);
  });

  test('editing back to the default stores nothing', () async {
    final c = container();
    final provider = periodShareProvider(AzkarSharePeriod.morning);
    final notifier = c.read(provider.notifier);
    await notifier.update(
      c.read(provider).remove(defaultIds(AzkarSharePeriod.morning).first),
    );
    expect(notifier.isCustomised, isTrue);
    await notifier.update(ShareSelection(defaultIds(AzkarSharePeriod.morning)));
    expect(
      appPreferences.containsKey(
        ShareSetStore.keyFor(AzkarSharePeriod.morning),
      ),
      isFalse,
    );
  });

  test('a corrupt saved value falls back to the default', () async {
    SharedPreferences.setMockInitialValues({
      ShareSetStore.keyFor(AzkarSharePeriod.morning): '{not a list',
      ShareSetStore.keyFor(AzkarSharePeriod.evening): '[1, "", "quran:1:1"]',
    });
    await initializeThemeProvider();
    final c = container();
    expect(
      c.read(periodShareProvider(AzkarSharePeriod.morning)).ids,
      defaultIds(AzkarSharePeriod.morning),
    );
    expect(c.read(periodShareProvider(AzkarSharePeriod.evening)).ids, [
      'quran:1:1',
    ]);
  });

  test('the saved key rides along in the backup (azkar_ prefix)', () {
    expect(
      ShareSetStore.keyFor(AzkarSharePeriod.morning),
      startsWith('azkar_'),
    );
  });
}
