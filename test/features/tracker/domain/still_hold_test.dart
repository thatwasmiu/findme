import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/still_hold.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime.utc(2026, 12, 23, 10);

Fix fix(int sec, double lat, double acc) {
  final at = t0.add(Duration(seconds: sec));
  return Fix(at: at, lat: lat, lon: 105.78, acc: acc);
}

void main() {
  final good = fix(0, 21.03, 6);

  test('lying still since the GPS fix: a guess becomes the GPS spot', () {
    final f = fix(120, 21.033, 60);
    final still = t0.subtract(const Duration(seconds: 30));
    final want = Fix(at: f.at, lat: 21.03, lon: 105.78, acc: 6);
    expect(holdWhenStill(f, good: good, stillSince: still), want);
  });

  test('lying still: GPS wanders too, however good it rates itself', () {
    final still = t0.subtract(const Duration(minutes: 5));
    final gps = fix(120, 21.031, 8);
    expect(holdWhenStill(gps, good: good, stillSince: still).lat, 21.03);
    final sharp = fix(120, 21.0301, 3);
    expect(holdWhenStill(sharp, good: good, stillSince: still).lat, 21.03);
  });

  test('a ride so smooth that the phone looks still', () {
    final still = t0.subtract(const Duration(minutes: 5));
    final f = Fix(
      at: t0.add(const Duration(minutes: 2)),
      lat: 21.05,
      lon: 105.78,
      acc: 30,
      speed: 15,
    );
    expect(holdWhenStill(f, good: good, stillSince: still), f);
  });

  test('as it came: no GPS fix, no sensor, moved, too briefly', () {
    final rough = fix(120, 21.033, 60);
    final still = t0.subtract(const Duration(minutes: 5));
    expect(holdWhenStill(rough, good: null, stillSince: still), rough);
    expect(holdWhenStill(rough, good: good, stillSince: null), rough);
    // Moved after the GPS fix: that spot may be behind us.
    final moved = t0.add(const Duration(seconds: 10));
    expect(holdWhenStill(rough, good: good, stillSince: moved), rough);
    // Still since the GPS fix, but only 30 s before this one (a red light).
    final soon = fix(30, 21.033, 60);
    expect(holdWhenStill(soon, good: good, stillSince: t0), soon);
  });
}
