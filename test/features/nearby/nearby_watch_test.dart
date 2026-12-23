import 'dart:convert';

import 'package:findme/features/nearby/data/nearby_notifier.dart';
import 'package:findme/features/nearby/data/nearby_store.dart';
import 'package:findme/features/nearby/presentation/nearby_watch.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryNearbyStore implements NearbyStore {
  MemoryNearbyStore([Map<String, String>? start]) : saved = {...?start};
  Map<String, String> saved;
  int clears = 0;
  @override
  Future<Map<String, String>> read() async => {...saved};
  @override
  Future<void> write(Map<String, String> friends) async => saved = {...friends};
  @override
  Future<void> clear() async {
    clears++;
    saved = {};
  }
}

class FakeNotifier implements NearbyNotifier {
  final shown = <({String id, String title, String body})>[];
  @override
  Future<void> show({
    required String id,
    required String title,
    required String body,
  }) async => shown.add((id: id, title: title, body: body));
}

double north(double m) => 10.77 + m / 111195;

void main() {
  final now = DateTime.utc(2026, 12, 23, 10);
  String live(double m) => jsonEncode({
    'lat': north(m),
    'lon': 106.7,
    'ts': now.millisecondsSinceEpoch ~/ 1000,
    'acc': 8,
  });
  Fix me(double m) => Fix(at: now, lat: north(m), lon: 106.7, acc: 5);

  test('reads the switched-on friends from the phone, and tells the sender when they change', () async {
    final store = MemoryNearbyStore({'b': 'Minh'});
    final w = NearbyWatch(store, FakeNotifier(), now: () => now);
    var changes = 0;
    w.listen(() => changes++);
    await w.ready;
    expect(w.ids, {'b'});
    await w.set('c', 'Lan', on: true);
    expect(w.ids, {'b', 'c'});
    expect(store.saved, {'b': 'Minh', 'c': 'Lan'});
    await w.set('b', 'Minh', on: false);
    expect(w.ids, {'c'});
    expect(changes, greaterThanOrEqualTo(2));
  });

  test('a watched friend coming near: one notification with their name and a rounded distance', () async {
    final n = FakeNotifier();
    final w = NearbyWatch(MemoryNearbyStore({'b': 'Minh'}), n, now: () => now);
    await w.ready;
    w
      ..ownFix(me(0))
      ..friendMessage('b', live(287))
      ..friendMessage('b', live(250));
    expect(n.shown, hasLength(1));
    expect(n.shown.single.id, 'b');
    expect(n.shown.single.title, contains('Minh'));
    expect(n.shown.single.body, contains('300 m'));
  });

  test('not watched, cleared (Live off) or unreadable: nothing', () async {
    final n = FakeNotifier();
    final w = NearbyWatch(MemoryNearbyStore({'b': 'Minh'}), n, now: () => now);
    await w.ready;
    w
      ..friendMessage('x', live(100))
      ..friendMessage('b', live(100))
      ..friendMessage('b', '') // turned Live off before you had a fix
      ..friendMessage('b', 'not json')
      ..ownFix(me(0));
    expect(n.shown, isEmpty);
  });

  test('sync drops friends who no longer share live and renames the rest; clear forgets all', () async {
    final store = MemoryNearbyStore({'b': 'Minh', 'c': 'Lan'});
    final w = NearbyWatch(store, FakeNotifier(), now: () => now);
    await w.sync({'b': 'Minh Anh'});
    expect(store.saved, {'b': 'Minh Anh'});
    await w.clear();
    expect(w.ids, isEmpty);
    expect(store.clears, 1);
  });
}
