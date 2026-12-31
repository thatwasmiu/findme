import 'dart:math';

import 'package:findme/features/tracker/domain/drift_guard.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/motion_sense.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drift_guard_test.dart' show Spot, fix, spot, t0;

DateTime at(num sec) => t0.add(Duration(milliseconds: (sec * 1000).round()));

/// The air pressure at [m] metres over sea level.
double hPa(double m) => 1013.25 * pow(1 - m / 44330, 1 / 0.190295);

/// Readings every 5 s from [from] to [to] seconds, at the height [m] gives.
List<(DateTime, double)> air(
  double from,
  double to,
  double Function(double sec) m, {
  int seed = 1,
}) {
  final r = Random(seed);
  return [
    for (var t = from; t < to; t += 5)
      (at(t), hPa(m(t)) + (r.nextDouble() - 0.5) * 0.03),
  ];
}

/// From [a] to [b] metres between [t1] and [t2].
double Function(double) lift(double a, double b, double t1, double t2) =>
    (t) => a + (b - a) * ((t - t1) / (t2 - t1)).clamp(0.0, 1.0);

void main() {
  group('floors', () {
    Floors floors(List<(DateTime, double)> readings) {
      final f = Floors();
      for (final (t, p) in readings) {
        f.add(t, p);
      }
      return f;
    }

    test('a lift to the tenth floor and back', () {
      final up = air(0, 200, lift(12, 45, 60, 80));
      expect(floors(up).height(at(200)), closeTo(33, 1));
      expect(floors(up).climbing(at(200)), isFalse);
      final down = air(200, 400, lift(45, 12, 260, 280));
      expect(floors([...up, ...down]).height(at(400)), closeTo(0, 1.5));
    });

    test('climbing is said while it lasts', () {
      final f = floors(air(0, 80, lift(12, 45, 60, 80)));
      expect(f.climbing(at(80)), isTrue);
      expect(f.climbing(at(300)), isFalse, reason: 'old readings say nothing');
    });

    test('three floors of stairs count', () {
      expect(
        floors(air(0, 200, lift(12, 22, 60, 95))).height(at(200)),
        closeTo(10, 1),
      );
    });

    test('the weather and a hill on foot do not', () {
      // 3 hPa in an hour is a storm; 8 % is a steep street.
      final storm = air(0, 3600, (t) => 12 + 25 * t / 3600);
      expect(floors(storm).height(at(3600)), 0);
      final hill = air(0, 600, (t) => 12 + 1.4 * 0.08 * t);
      expect(floors(hill).height(at(600)), 0);
    });

    test('a hole in the readings starts over', () {
      final f = floors(air(0, 200, lift(12, 45, 60, 80)));
      f.add(at(900), hPa(45));
      expect(f.height(at(900)), 0);
    });
  });

  group('what the sensors say', () {
    Stay read(Sensed s, {double sec = 100, double? speed = 1}) =>
        MotionSense().read(fix(sec, (0, 0), speed: speed), s);

    test('nothing known: the GPS decides', () {
      expect(read(const Sensed()), Stay.no);
    });

    test('no step for 20 s is standing, a fresh one is not', () {
      expect(read(Sensed(lastStep: at(79))), Stay.here);
      expect(read(Sensed(lastStep: at(85))), Stay.no);
      expect(read(Sensed(lastStep: at(103))), Stay.no); // after the fix
    });

    test("Android's still, until a step", () {
      Sensed still(DateTime? step) => Sensed(
        activity: Activity.still,
        activitySince: at(50),
        lastStep: step,
      );
      expect(read(still(null)), Stay.here);
      expect(read(still(at(40))), Stay.here);
      expect(read(still(at(95))), Stay.no);
    });

    test('on a bike or in a car no steps mean nothing', () {
      final s = Sensed(
        activity: Activity.ride,
        activitySince: at(50),
        lastStep: at(10),
      );
      expect(read(s), Stay.no);
    });

    test('a clear speed is a ride, also in the slow stretch after it', () {
      final m = MotionSense();
      final s = Sensed(lastStep: at(0));
      expect(m.read(fix(100, (0, 0), speed: 9), s), Stay.no);
      expect(m.read(fix(160, (0, 0), speed: 1), s), Stay.no);
      expect(m.read(fix(260, (0, 0), speed: 1), s), Stay.here);
    });

    test('off the motorbike and walking: standing counts again', () {
      final m = MotionSense()
        ..read(fix(100, (0, 0), speed: 9), Sensed(lastStep: at(0)));
      final s = Sensed(lastStep: at(120));
      expect(m.read(fix(150, (0, 0), speed: 1), s), Stay.here);
    });

    test('ten floors up, walking about: upstairs, until down again', () {
      final m = MotionSense();
      Stay look(double sec, List<(DateTime, double)> a) =>
          m.read(fix(sec, (0, 0), speed: 1), Sensed(lastStep: at(sec), air: a));
      expect(look(50, air(0, 50, (_) => 12)), Stay.no);
      expect(look(80, air(50, 80, lift(12, 45, 60, 80))), Stay.here);
      expect(look(200, air(80, 200, (_) => 45)), Stay.upstairs);
      expect(m.note, 'up 33 m');
      expect(look(400, air(200, 400, lift(45, 12, 260, 280))), Stay.no);
    });

    test('away from the building the street starts anew', () {
      final m = MotionSense();
      Stay look(double sec, Spot p, List<(DateTime, double)> a) {
        final f = fix(sec, p, speed: 1);
        final stay = m.read(f, Sensed(lastStep: at(sec), air: a));
        m.went(f);
        return stay;
      }

      look(50, (0, 0), air(0, 50, (_) => 12));
      expect(
        look(200, (20, 0), air(50, 200, lift(12, 45, 60, 80))),
        Stay.upstairs,
      );
      expect(look(300, (250, 0), air(200, 300, (_) => 45)), Stay.upstairs);
      expect(look(310, (260, 0), air(300, 310, (_) => 45)), Stay.no);
    });

    test('a car up a hill is not upstairs', () {
      final m = MotionSense();
      final s = Sensed(air: air(0, 200, lift(12, 60, 60, 120)));
      expect(m.read(fix(200, (0, 0), speed: 9), s), Stay.no);
      final after = Sensed(lastStep: at(400), air: air(200, 400, (_) => 60));
      expect(m.read(fix(400, (0, 0), speed: 1), after), Stay.no);
    });
  });

  group('with the guard', () {
    /// A ghost walk whose measured speed agrees with it: the one the guard alone cannot see.
    List<Fix> fooled(double from, int seed) {
      final r = Random(seed);
      return [
        for (var i = 0; i < 30; i++)
          fix(from + i * 5, (
            130 * sin(i * pi / 30) + r.nextDouble() * 4,
            80 * sin(i * pi / 15) + r.nextDouble() * 4,
          ), speed: 2.6 + r.nextDouble()),
      ];
    }

    double farthest(List<Fix> f) =>
        f.map((x) => sqrt(pow(spot(x).$1, 2) + pow(spot(x).$2, 2))).reduce(max);

    List<Fix> run(
      List<Fix> raw,
      Sensed Function(Fix) sensed, {
      bool on = true,
    }) {
      final g = DriftGuard();
      final m = MotionSense();
      return [
        for (final f in raw)
          () {
            if (!on) return g.add(f);
            final out = g.add(f, stay: m.read(f, sensed(f)));
            m.went(out);
            return out;
          }(),
      ];
    }

    test('standing in the hand while GPS place and speed both walk off', () {
      for (var seed = 0; seed < 50; seed++) {
        final raw = [fix(0, (0, 0), speed: 0.1), ...fooled(30, seed)];
        Sensed s(Fix f) => Sensed(lastStep: at(-5));
        expect(farthest(run(raw, s, on: false)), greaterThan(80));
        expect(farthest(run(raw, s)), 0, reason: 'seed $seed');
      }
    });

    test('upstairs, walking about the flat: the same', () {
      final all = [
        ...air(0, 60, (_) => 12),
        ...air(60, 400, lift(12, 45, 60, 80)),
      ];
      final raw = [fix(0, (0, 0), speed: 0.1), ...fooled(100, 3)];
      var sent = 0;
      Sensed s(Fix f) {
        final now = [
          for (final a in all.skip(sent))
            if (!a.$1.isAfter(f.at)) a,
        ];
        sent += now.length;
        return Sensed(lastStep: f.at, air: now);
      }

      expect(farthest(run(raw, s)), 0);
    });

    test('a walk after standing goes on the trail at once', () {
      final raw = [
        fix(0, (0, 0), speed: 0.1),
        fix(60, (12, 0), speed: 1.4), // drift
        for (var i = 1; i <= 20; i++) fix(60 + i * 8, (i * 11, 0), speed: 1.4),
      ];
      final out = run(
        raw,
        (f) => Sensed(lastStep: f.at.isAfter(at(60)) ? f.at : at(-5)),
      );
      expect(out[1].held, isTrue);
      expect(out.skip(3).any((f) => f.held), isFalse);
    });

    test('a jump the steps deny is not confirmed by the speed', () {
      final raw = [
        for (var i = 0; i < 4; i++) fix(i * 5, (i * 7, 0), speed: 1.4),
        for (var i = 0; i < 6; i++)
          fix(40 + i * 5, (900 + i * 7, 0), speed: 1.4),
      ];
      List<bool> held(Sensed Function(Fix) s) =>
          run(raw, s).skip(4).map((f) => f.held).toList();
      expect(held((f) => Sensed(lastStep: f.at)), contains(false));
      expect(
        held((f) => Sensed(lastStep: f.at.isAfter(at(15)) ? at(15) : f.at)),
        everyElement(isTrue),
      );
    });

    test('a motorbike ride with no steps loses nothing', () {
      final raw = [fix(0, (0, 0), speed: 0.1)];
      var x = 0.0;
      for (var i = 1; i <= 60; i++) {
        final v = i % 20 < 4 ? 1.8 : 8.0; // traffic
        x += v * 6;
        raw.add(fix(40 + i * 6, (x, 0), speed: v));
      }
      final out = run(raw, (f) => Sensed(lastStep: at(-5)));
      // The first few wait for a clear speed.
      expect(out.skip(6).any((f) => f.held), isFalse);
    });

    test('sensors that are wrong cost 300 m at most', () {
      // A wheelchair: rolling 1 m/s, a step counted once by mistake.
      final raw = [
        for (var i = 0; i <= 100; i++) fix(i * 11, (i * 11, 0), speed: 1),
      ];
      final out = run(raw, (f) => Sensed(lastStep: at(-60)));
      for (final (i, f) in out.indexed) {
        expect(spot(raw[i]).$1 - spot(f).$1, lessThan(farM + 12));
      }
    });
  });
}
