import 'dart:math';

import 'package:findme/features/tracker/domain/drift_guard.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime.utc(2026, 12, 26, 9);
const _lat0 = 21.05;
const _lon0 = 105.78;
const _mLat = 111195.0;
final double _mLon = _mLat * cos(_lat0 * pi / 180);

typedef Spot = (double x, double y); // metres east, north

Fix fix(double sec, Spot p, {double? speed, double acc = 10}) => Fix(
  at: t0.add(Duration(milliseconds: (sec * 1000).round())),
  lat: _lat0 + p.$2 / _mLat,
  lon: _lon0 + p.$1 / _mLon,
  acc: acc,
  speed: speed,
);

Spot spot(Fix f) => ((f.lon - _lon0) * _mLon, (f.lat - _lat0) * _mLat);

double metres(Fix a, Fix b) =>
    distanceM((lat: a.lat, lon: a.lon), (lat: b.lat, lon: b.lon));

/// How far [p] is from the line through [path].
double off(Spot p, List<Spot> path) {
  var best = double.infinity;
  for (var i = 1; i < path.length; i++) {
    final (ax, ay) = path[i - 1];
    final (bx, by) = path[i];
    final (dx, dy) = (bx - ax, by - ay);
    final len2 = dx * dx + dy * dy;
    final k = len2 == 0
        ? 0.0
        : (((p.$1 - ax) * dx + (p.$2 - ay) * dy) / len2).clamp(0.0, 1.0);
    final (ex, ey) = (p.$1 - ax - k * dx, p.$2 - ay - k * dy);
    best = min(best, sqrt(ex * ex + ey * ey));
  }
  return best;
}

/// One stretch: to [to] at [ms] metres a second, or [wait] seconds on the spot. [ghost]: only the GPS goes there, the
/// phone does not, so the speed it measures is that of standing still.
class Leg {
  const Leg(this.to, this.ms, {this.ghost = false}) : wait = 0;
  const Leg.stand(this.wait) : to = null, ms = 0, ghost = false;
  final Spot? to;
  final double ms;
  final double wait;
  final bool ghost;
}

/// What an Android phone hands over along [legs]: asked every [every] s, a fix only after 10 m, places that wander by
/// about [noise] m from one minute to the next, a measured speed that is off by about [speedNoise].
List<Fix> record(
  List<Leg> legs,
  int seed, {
  double every = 5,
  double noise = 4,
  double speedNoise = 0.12,
}) {
  final r = Random(seed);
  double gauss() =>
      sqrt(-2 * log(1 - r.nextDouble())) * cos(2 * pi * r.nextDouble());
  final keep = exp(-every / 30);
  final fresh = noise * sqrt(1 - keep * keep);
  var (ex, ey) = (gauss() * noise, gauss() * noise);
  final out = <Fix>[];
  Spot? last;
  var t = 0.0;
  void look(Spot p, double v) {
    ex = keep * ex + fresh * gauss();
    ey = keep * ey + fresh * gauss();
    final q = (p.$1 + ex, p.$2 + ey);
    final l = last;
    if (l != null && sqrt(pow(q.$1 - l.$1, 2) + pow(q.$2 - l.$2, 2)) < 10) {
      return;
    }
    last = q;
    final speed = (v + gauss() * speedNoise).abs();
    out.add(fix(t, q, speed: speed, acc: 8 + 6 * r.nextDouble()));
  }

  var at = (0.0, 0.0);
  look(at, 0);
  for (final leg in legs) {
    final to = leg.to ?? at;
    final d = sqrt(pow(to.$1 - at.$1, 2) + pow(to.$2 - at.$2, 2));
    final secs = leg.to == null ? leg.wait : d / leg.ms;
    final from = at;
    for (var s = every; s <= secs; s += every) {
      t += every;
      final k = s / secs;
      at = (from.$1 + (to.$1 - from.$1) * k, from.$2 + (to.$2 - from.$2) * k);
      look(at, leg.ghost ? 0 : leg.ms);
    }
    at = to;
  }
  return out;
}

List<Fix> guarded(List<Fix> fixes) {
  final g = DriftGuard();
  return [for (final f in fixes) g.add(f)];
}

double length(List<Fix> f) {
  var m = 0.0;
  for (var i = 1; i < f.length; i++) {
    m += metres(f[i - 1], f[i]);
  }
  return m;
}

void main() {
  // The street up to the door, 600 m on foot.
  const street = <Spot>[(0, 0), (250, 0), (250, 350)];
  const walk = [Leg((250, 0), 1.4), Leg((250, 350), 1.4)];

  // Round the empty block beside the door and back, in two and a half minutes.
  const ghostLoop = [
    Leg((330, 350), 2.6, ghost: true),
    Leg((390, 420), 2.6, ghost: true),
    Leg((310, 440), 2.6, ghost: true),
    Leg((250, 400), 2.6, ghost: true),
    Leg((250, 350), 2.6, ghost: true),
  ];

  test('a loop only the GPS walked is not on the trail', () {
    for (var seed = 0; seed < 200; seed++) {
      final raw = record([...walk, ...ghostLoop, const Leg.stand(60)], seed);
      final got = guarded(raw);
      double worst(List<Fix> f) =>
          f.map((x) => off(spot(x), street)).reduce(max);
      expect(worst(raw), greaterThan(100), reason: 'seed $seed: no loop');
      expect(worst(got), lessThan(45), reason: 'seed $seed');
    }
  });

  test('standing for half an hour: hardly any made-up distance', () {
    var before = 0.0;
    var after = 0.0;
    for (var seed = 0; seed < 100; seed++) {
      final raw = record(const [Leg.stand(1800)], seed, noise: 8);
      before += length(raw) / 100;
      after += length(guarded(raw)) / 100;
    }
    expect(before, greaterThan(500));
    expect(after, lessThan(50));
  });

  group('really going there keeps the trail', () {
    // How much shorter the trail may get, and how far a held spot may lag behind, over 100 recordings each.
    void check(String what, List<Leg> legs, {double lag = 45}) => test(
      what,
      () {
        var before = 0.0;
        var after = 0.0;
        for (var seed = 0; seed < 100; seed++) {
          final raw = record(legs, seed);
          final got = guarded(raw);
          before += length(raw);
          after += length(got);
          for (final (i, f) in got.indexed) {
            expect(metres(f, raw[i]), lessThan(lag), reason: 'seed $seed, $i');
          }
        }
        expect(after / before, greaterThan(0.95));
      },
    );

    check('a walk', walk, lag: 15);
    check('a slow stroll', const [Leg((250, 0), 0.6), Leg((250, 350), 0.6)]);
    check('once round a small block', const [
      Leg((80, 0), 1.3),
      Leg((80, 90), 1.3),
      Leg((0, 90), 1.3),
      Leg((0, 0), 1.3),
    ], lag: 15);
    check('50 m into a side street, two minutes there, and back', const [
      Leg((250, 0), 1.3),
      Leg((250, 50), 1.3),
      Leg.stand(120),
      Leg((250, 0), 1.3),
      Leg((500, 0), 1.3),
    ]);
    check('a market: 20 m, stop, 20 m, stop', [
      for (var i = 1; i <= 15; i++) ...[
        Leg((i * 20.0, 0), 0.9),
        const Leg.stand(25),
      ],
    ]);
    check('a motorbike with red lights', const [
      Leg((800, 0), 9),
      Leg.stand(40),
      Leg((800, 900), 9),
      Leg.stand(30),
      Leg((1500, 900), 11),
    ], lag: 60);
  });

  // The 🐞 GPS list of 2026-12-26, 16:22 to 16:27: standing, the phone in the hand, 100 m off and rated 4 to 12 m.
  // (accuracy, seconds since the fix before, metres from it). The list has no speeds: near 0 is what a GPS measures
  // standing, and which way each step went is made up.
  test('a real standstill: 25 fixes, none believed', () {
    const list = [
      (8, 6, 16), (8, 2, 12), (5, 10, 10), (4, 35, 11), (4, 22, 10), //
      (4, 19, 11), (5, 14, 10), (5, 20, 11), (5, 4, 12), (6, 3, 12), //
      (6, 3, 16), (6, 3, 12), (4, 6, 10), (4, 5, 11), (5, 17, 10), //
      (4, 26, 11), (6, 6, 14), (60, 19, 16), (12, 5, 27), (11, 34, 11), //
      (10, 4, 26), (9, 2, 15), (8, 2, 16), (9, 2, 16), (9, 3, 20), //
    ];
    for (var seed = 0; seed < 100; seed++) {
      final r = Random(seed);
      final raw = [fix(0, (0, 0), speed: 0.1, acc: 11)];
      var t = 0.0;
      var way = 0.0;
      var at = (0.0, 0.0);
      for (final (acc, gap, m) in list) {
        t += gap;
        way += 3 * (r.nextDouble() - 0.5);
        at = (at.$1 + m * cos(way), at.$2 + m * sin(way));
        final speed = r.nextDouble() * 0.25;
        raw.add(fix(t, at, speed: speed, acc: acc.toDouble()));
      }
      final got = guarded(raw);
      expect(got.skip(1).map((f) => f.held), everyElement(isTrue));
      expect(got.map(spot).toSet(), hasLength(1));
    }
  });

  test('one stray speed while drifting does not move the spot', () {
    final got = guarded([
      fix(0, (0, 0), speed: 0),
      fix(5, (12, 0), speed: 0),
      fix(10, (30, 0), speed: 3),
      fix(15, (60, 0), speed: 0),
      fix(20, (72, 0), speed: 0),
    ]);
    // Its step is believed once, and the way back to rest ends it: only two in a row would count.
    expect(got[2].held, isTrue);
  });

  test('a tunnel: out at the far end, standing at the light', () {
    final got = guarded([
      fix(0, (0, 0), speed: 9),
      fix(5, (45, 0), speed: 9),
      fix(95, (900, 0), speed: 0),
    ]);
    expect(got.map((f) => f.held), everyElement(isFalse));
  });

  test('the GPS was off for a while: the new place counts', () {
    final got = guarded([
      fix(0, (0, 0), speed: 0),
      fix(600, (400, 0), speed: 0.1),
      fix(1200, (450, 0), speed: 0.1),
    ]);
    expect(got.map((f) => f.held), everyElement(isFalse));
  });

  test('a phone that measures no speed: nothing changes', () {
    final raw = [
      for (final f in record([...walk, ...ghostLoop], 1))
        Fix(at: f.at, lat: f.lat, lon: f.lon, acc: f.acc),
    ];
    expect(guarded(raw), raw);
  });

  test('a phone whose speed always says 0: 300 m, then not believed', () {
    final raw = [
      for (var i = 0; i < 100; i++) fix(i * 5.0, (i * 12.0, 0), speed: 0),
    ];
    final got = guarded(raw);
    expect(got.where((f) => f.held).length, lessThan(30));
    expect(got.last, raw.last);
  });

  test('a cold GPS: the first real fix wins over the guess, no later one', () {
    final got = guarded([
      fix(0, (60, 0), speed: 0, acc: 60),
      fix(5, (20, 0), speed: 0, acc: 20),
      fix(10, (0, 0), speed: 0, acc: 6),
    ]);
    expect(got.map((f) => f.held), [false, false, true]);
  });

  test('held, then only Wi-Fi guesses: the first one clearly elsewhere', () {
    final got = guarded([
      fix(0, (0, 0), speed: 1.4),
      fix(5, (10, 0), speed: 0),
      fix(10, (20, 0), speed: 0),
      fix(40, (60, 0), acc: 40),
      fix(70, (200, 0), acc: 40),
    ]);
    expect(got.map((f) => f.held), [false, false, true, true, false]);
  });

  test('a held fix: the spot and its accuracy, at the new time', () {
    final got = guarded([
      fix(0, (0, 0), speed: 0, acc: 7),
      fix(5, (12, 0), speed: 0.1, acc: 9),
    ]);
    expect(got.last, fix(5, (0, 0), acc: 7));
    expect(got.last.speed, 0.1);
  });

  test('lying still: a wandering GPS without a speed is held as well', () {
    final g = DriftGuard()..add(fix(0, (0, 0)));
    final still = t0.subtract(const Duration(minutes: 5));
    expect(g.add(fix(60, (30, 0)), stillSince: still).held, isTrue);
    // A very smooth ride only looks like lying still.
    expect(g.add(fix(65, (70, 0), speed: 8), stillSince: still).held, isFalse);
  });
}
