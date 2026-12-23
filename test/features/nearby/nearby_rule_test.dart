import 'package:findme/features/nearby/domain/nearby.dart';
import 'package:flutter_test/flutter_test.dart';

/// A spot [m] metres north of a fixed point.
double north(double m) => 10.77 + m / 111195;
const lon = 106.7;

void main() {
  final t0 = DateTime.utc(2026, 12, 23, 10);
  DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

  test('a friend within 500 m, both fresh, is told about once', () {
    final r = NearbyRule();
    expect(r.me(north(0), lon, at(0), now: at(0)), isEmpty);
    expect(r.friend('b', north(300), lon, at(0), now: at(0)), ['b']);
    expect(r.distanceTo('b'), closeTo(300, 1));
    // Still near: no second buzz, from either side.
    expect(r.friend('b', north(250), lon, at(1), now: at(1)), isEmpty);
    expect(r.me(north(10), lon, at(1), now: at(1)), isEmpty);
  });

  test('your own move brings a known friend into range', () {
    final r = NearbyRule()..friend('b', north(900), lon, at(0), now: at(0));
    expect(r.me(north(0), lon, at(0), now: at(0)), isEmpty);
    expect(r.me(north(600), lon, at(1), now: at(1)), ['b']);
  });

  test('again only after going over 1 km away and 3 hours since', () {
    final r = NearbyRule()..me(north(0), lon, at(0), now: at(0));
    expect(r.friend('b', north(100), lon, at(0), now: at(0)), ['b']);
    // In and out along the edge: never over 1 km, never again.
    expect(r.friend('b', north(700), lon, at(10), now: at(10)), isEmpty);
    expect(r.friend('b', north(400), lon, at(20), now: at(20)), isEmpty);
    // Away over 1 km, back within the 3 hours: still quiet.
    r
      ..me(north(0), lon, at(60), now: at(60))
      ..friend('b', north(1500), lon, at(60), now: at(60));
    r.me(north(0), lon, at(61), now: at(61));
    expect(r.friend('b', north(200), lon, at(61), now: at(61)), isEmpty);
    // Away again, back after 3 hours: told again.
    r
      ..me(north(0), lon, at(200), now: at(200))
      ..friend('b', north(1500), lon, at(200), now: at(200));
    expect(r.friend('b', north(200), lon, at(201), now: at(201)), ['b']);
  });

  test('a stale or blurry position never counts', () {
    final r = NearbyRule()..me(north(0), lon, at(0), now: at(0));
    expect(
      r.friend('b', north(100), lon, at(0), now: at(11)),
      isEmpty,
    ); // 11 min old
    expect(
      r.friend('c', north(100), lon, at(11), acc: 500, now: at(11)),
      isEmpty,
    );
    expect(r.me(north(0), lon, at(11), acc: 300, now: at(11)), isEmpty);
    expect(r.me(north(0), lon, at(11), acc: 20, now: at(11)), isEmpty);
    expect(r.friend('b', north(100), lon, at(11), now: at(11)), ['b']);
  });

  test('forget: a friend who turned Live off is not near any more', () {
    final r = NearbyRule()
      ..friend('b', north(100), lon, at(0), now: at(0))
      ..forget('b');
    expect(r.me(north(0), lon, at(0), now: at(0)), isEmpty);
    expect(r.distanceTo('b'), isNull);
  });

  test(
    'roundedM never shows exact metres; readLive takes only a whole position',
    () {
      expect(roundedM(12), 100);
      expect(roundedM(287), 300);
      expect(roundedM(412), 400);
      expect(
        readLive({'lat': 10.5, 'lon': 106.1, 'ts': 1766484000, 'acc': 7}),
        (
          lat: 10.5,
          lon: 106.1,
          at: DateTime.fromMillisecondsSinceEpoch(1766484000000, isUtc: true),
          acc: 7.0,
        ),
      );
      expect(
        readLive({'lat': 10.5, 'lon': 106.1, 'ts': 1766484000, 'acc': null})
            ?.acc,
        isNull,
      );
      for (final bad in [
        null,
        <String, dynamic>{},
        {'lat': 91, 'lon': 1, 'ts': 1},
        {'lat': 1, 'lon': 1, 'ts': 1.5},
      ]) {
        expect(readLive(bad), isNull);
      }
    },
  );
}
