import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/stores/presentation/stores_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../pins/presentation/pins_ui_test.dart' show FakeSignedIn;

MapStore store(String id) => MapStore(
  id: id,
  name: id,
  icon: '🏪',
  lat: 21,
  lon: 105,
  url: Uri.parse('https://$id.example/'),
);

void main() {
  late MockStores repo;
  late MemoryStoresCache cache;
  late DateTime now;
  late int loginsForgotten;

  setUp(() {
    repo = quietStores();
    cache = MemoryStoresCache();
    loginsForgotten = 0;
    now = DateTime.utc(2026, 12, 31, 5);
  });

  Future<ProviderContainer> started() async {
    final c = ProviderContainer(
      overrides: [
        ...baseOverrides(
          auth: fakeAuth(),
          stores: repo,
          storesCache: cache,
          forgetStoreLogins: () async => loginsForgotten++,
        ),
        authControllerProvider.overrideWith(FakeSignedIn.new),
        nowProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    final sub = c.listen(storesControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await pumpEventQueue();
    return c;
  }

  List<String> ids(ProviderContainer c) => [
    for (final s in c.read(storesControllerProvider)) s.id,
  ];

  test('the kept list first, then the server list, which is kept', () async {
    cache.stores = [store('kept')];
    final answer = Completer<List<MapStore>>();
    when(repo.list).thenAnswer((_) => answer.future);
    final c = await started();
    expect(ids(c), ['kept']);
    answer.complete([store('fresh')]);
    await pumpEventQueue();
    expect(ids(c), ['fresh']);
    expect(cache.stores.map((s) => s.id), ['fresh']);
  });

  for (final e in [const ApiStatus(404, null), const NetworkError()]) {
    test('$e: the kept list stays', () async {
      cache.stores = [store('kept')];
      when(repo.list).thenThrow(e);
      final c = await started();
      expect(ids(c), ['kept']);
      expect(cache.stores, hasLength(1));
    });
  }

  test('back in the app: read again after 10 minutes, not before', () async {
    final c = await started();
    verify(repo.list).called(1);
    now = now.add(const Duration(minutes: 9));
    c.read(storesControllerProvider.notifier).resumed();
    await pumpEventQueue();
    verifyNever(repo.list);
    now = now.add(const Duration(minutes: 1));
    c.read(storesControllerProvider.notifier).resumed();
    await pumpEventQueue();
    verify(repo.list).called(1);
  });

  test('a failed read does not start the 10 minutes', () async {
    when(repo.list).thenThrow(const NetworkError());
    final c = await started();
    when(repo.list).thenAnswer((_) async => [store('fresh')]);
    c.read(storesControllerProvider.notifier).resumed();
    await pumpEventQueue();
    expect(ids(c), ['fresh']);
  });

  test(
    'signed out while the list was on its way: it does not come back',
    () async {
      final answer = Completer<List<MapStore>>();
      when(repo.list).thenAnswer((_) => answer.future);
      final c = await started();
      c.read(authControllerProvider.notifier).expired();
      await pumpEventQueue();
      answer.complete([store('late')]);
      await pumpEventQueue();
      expect(ids(c), isEmpty);
      expect(cache.stores, isEmpty);
      expect(cache.clears, 1);
      expect(loginsForgotten, 1); // the next person is not signed in to a shop
    },
  );
}
