import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime.utc(2026, 12, 24, 8);

/// [s] seconds into the trip, [north] metres up the road.
Fix fx(int s, double north, {double acc = 8, double? speed}) => Fix(
  at: t0.add(Duration(seconds: s)),
  lat: 10.77 + north / 111195,
  lon: 106.7,
  acc: acc,
  speed: speed,
);

TripMeter run(List<Fix> fixes) =>
    fixes.fold(TripMeter(startedAt: t0), (m, f) => m.add(f, f.at));

void main() {
  test('a steady ride: distance, average and top from the fixes alone', () {
    // 10 m/s = 36 km/h, a fix every 5 s
    final m = run([for (var i = 0; i <= 20; i++) fx(i * 5, i * 50.0)]);
    expect(m.metres, closeTo(1000, 2));
    expect(m.moving, const Duration(seconds: 100));
    expect(m.averageMs, closeTo(10, 0.1));
    expect(m.topMs, closeTo(10, 0.1));
    expect(m.speedAt(t0.add(const Duration(seconds: 101))), closeTo(10, 0.1));
  });

  test("the GPS's own speed wins over distance / time", () {
    final m = run([fx(0, 0, speed: 12), fx(5, 50, speed: 12)]);
    expect(m.speedMs, 12);
  });

  test('before the first fix the speed is unknown, then it runs out', () {
    final none = TripMeter(startedAt: t0);
    expect(none.speedAt(t0), isNull);
    expect(none.averageMs, isNull);
    final m = run([fx(0, 0), fx(5, 50)]);
    // On the road fixes come every 5 s: none for over 15 s is a stop.
    expect(m.speedAt(t0.add(const Duration(seconds: 15))), closeTo(10, 0.1));
    expect(m.speedAt(t0.add(const Duration(seconds: 25))), 0);
    // On foot they come every 7 s or so: a little more patience.
    final walk = run([fx(0, 0), fx(7, 10)]);
    expect(walk.speedAt(t0.add(const Duration(seconds: 24))), greaterThan(1));
    expect(walk.speedAt(t0.add(const Duration(seconds: 40))), 0);
  });

  test('a stop does not pull the average down', () {
    final m = run([
      fx(0, 0),
      fx(5, 50),
      fx(605, 62), // ten minutes at a coffee stand
      fx(610, 112),
    ]);
    expect(m.moving, const Duration(seconds: 10));
    expect(m.metres, closeTo(112, 1));
  });

  test('GPS wandering on the spot adds nothing', () {
    final m = run([
      for (var i = 0; i < 40; i++) fx(i * 5, i.isEven ? 0 : 11, acc: 12),
    ]);
    expect(m.metres, 0);
    expect(m.topMs, 0);
  });

  test('slow steps under the accuracy still add up', () {
    final m = run([for (var i = 0; i <= 30; i++) fx(i * 8, i * 10.0, acc: 15)]);
    expect(m.metres, closeTo(300, 1));
  });

  test('a Wi-Fi guess a street away is ignored, and too rough a fix too', () {
    final m = run([
      fx(0, 0),
      fx(5, 1500, acc: 60), // 300 m/s
      fx(10, 40, acc: 300),
      fx(15, 60),
    ]);
    expect(m.metres, closeTo(60, 1));
    expect(m.topMs, 0); // one reading is not a top speed
  });

  test('a trip that began on a guess: the first GPS fix takes over', () {
    final far = run([fx(0, 1500, acc: 60), fx(5, 0), fx(10, 50)]);
    expect(far.metres, closeTo(50, 1));
    final near = run([fx(0, 70, acc: 60), fx(5, 0), fx(10, 50)]);
    expect(near.metres, closeTo(50, 1));
  });

  test('one stray speed is not the top speed', () {
    final m = run([
      fx(0, 0, speed: 10),
      fx(5, 50, speed: 10),
      fx(10, 100, speed: 45),
      fx(15, 150, speed: 11),
      fx(20, 200, speed: 11),
    ]);
    expect(m.topMs, 11);
  });

  test('the top speed shown is never under the average', () {
    // every other hop is a crawl: no two fixes in a row agree on a speed
    var n = 0.0;
    final m = run([
      for (var i = 0; i < 20; i++) fx(i * 10, n += i.isEven ? 200 : 11),
    ]);
    expect(m.topMs, lessThan(m.averageMs!));
    expect(m.peakMs, m.averageMs);
    expect(TripMeter(startedAt: t0).peakMs, isNull);
  });

  test('a late or repeated fix is left out', () {
    final m = run([fx(0, 0), fx(10, 100), fx(5, 50), fx(10, 100)]);
    expect(m.metres, closeTo(100, 1));
  });

  test('kept and read back: the numbers go on from there', () {
    final m = run([fx(0, 0), fx(5, 50), fx(10, 100)]);
    final back = TripMeter.decode(m.encode())!;
    expect(back.startedAt, t0);
    expect(back.metres, m.metres);
    expect(back.moving, m.moving);
    expect(back.topMs, m.topMs);
    expect(back.speedAt(t0), 0); // no fix since: not on the move
    // The app was closed for a while: the way there still counts.
    expect(back.add(fx(70, 700), t0).metres, closeTo(700, 1));
    expect(TripMeter.decode(null), isNull);
    expect(TripMeter.decode('{"m":'), isNull);
  });

  test('a finished trip, from its paw prints', () {
    final s0 = t0.millisecondsSinceEpoch ~/ 1000;
    final m = TripMeter.ofPoints([
      for (var i = 0; i <= 10; i++)
        TrackPoint(
          106.7,
          10.77 + i * 50 / 111195,
          s0 + i * 5,
          i.isOdd ? 9 : null,
        ),
    ], t0);
    expect(m.metres, closeTo(500, 1));
    expect(m.averageMs, closeTo(10, 0.1));
  });
}
