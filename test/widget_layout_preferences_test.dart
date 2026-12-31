import 'package:azkar/features/home_widget/data/widget_layout_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'in-app widget order and appearance persist across store instances',
    () async {
      final database = await openNewInMemoryDatabase();
      addTearDown(database.close);
      final first = InAppWidgetLayoutStore(
        databaseProvider: () async => database,
      );
      final defaults = await first.read();
      final entries = [...defaults.entries];
      final ramadan = entries.removeAt(1);
      entries.insert(
        0,
        ramadan.copyWith(size: 'expanded', theme: 'dark', opacity: .7),
      );
      await first.save(InAppWidgetLayout(entries));

      final restored = await InAppWidgetLayoutStore(
        databaseProvider: () async => database,
      ).read();
      expect(restored.entries.first.key, 'ramadan');
      expect(restored.entries.first.size, 'expanded');
      expect(restored.entries.first.theme, 'dark');
      expect(restored.entries.first.opacity, .7);
    },
  );

  test('layout rejects duplicated or missing widgets', () async {
    final database = await openNewInMemoryDatabase();
    addTearDown(database.close);
    final store = InAppWidgetLayoutStore(
      databaseProvider: () async => database,
    );
    final entries = InAppWidgetLayout.defaults().entries;
    await expectLater(
      store.save(InAppWidgetLayout([entries.first, ...entries])),
      throwsArgumentError,
    );
  });
}
