import 'dart:math';

import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/trail/domain/colors.dart';

/// How Android's activity detection says you move.
enum Activity { still, foot, ride }

/// What the phone's sensors had to say since the last time they were asked (`SenseChannel`).
class Sensed {
  const Sensed({
    this.activity,
    this.activitySince,
    this.lastStep,
    this.air = const [],
  });

  /// Null: nothing heard yet, no permission, or no Google Play services.
  final Activity? activity;
  final DateTime? activitySince;

  /// Null: none since recording started, no step sensor, or no permission.
  final DateTime? lastStep;

  /// Air pressure in hPa, a mean every 5 s, oldest first; empty without a sensor.
  final List<(DateTime, double)> air;
}

/// Whether the sensors leave a fix free to move the spot.
enum Stay {
  /// They say you move, or do not know: the GPS decides.
  no,

  /// You stand, or a lift or the stairs take you up or down: the spot stays.
  here,

  /// Some floors up, where the GPS bounces most: the spot stays within [buildingM].
  upstairs,
}

/// So long without a step is standing, once the phone has shown that it counts steps.
const noSteps = Duration(seconds: 20);

/// As fast as this (m/s, 14 km/h) by the GPS's own measure is a ride, whatever the sensors say. Between tall buildings
/// even the measured speed can be fooled, so it takes more than `ridingMs`.
const clearRideMs = 4.0;

/// A ride goes on so long after the last [clearRideMs]: a slow stretch between two fast ones is no standing.
const rideLasts = Duration(minutes: 2);

/// Two floors or more above the street is upstairs.
const upstairsM = 6.0;

/// Upstairs the spot stays put up to so far; further away you have left the building.
const buildingM = 200.0;

/// "More accurate location" (the switch in the 📍 sheet, Android): reads the motion and air pressure sensors beside each
/// fix, for `DriftGuard`. One per GPS stream, fixes in order.
class MotionSense {
  final _floors = Floors();
  DateTime? _rode;
  Fix? _door; // the last spot at street level
  String _note = '';

  /// For the 🐞 GPS tab: `no steps  up 12 m`.
  String get note => _note;

  Stay read(Fix f, Sensed s) {
    for (final (at, hPa) in s.air) {
      _floors.add(at, hPa);
    }
    final step = s.lastStep;
    final since = s.activitySince;
    if ((f.speed ?? 0) >= clearRideMs) _rode = f.at;
    final rode = _rode;
    final riding =
        s.activity == Activity.ride ||
        (rode != null &&
            f.at.difference(rode) < rideLasts &&
            // Android has seen you stop, or you walk: the ride is over.
            !(s.activity == Activity.still && since!.isAfter(rode)) &&
            !(step != null && step.isAfter(rode)));
    // A road goes up and down too: only what happens on foot counts as floors.
    if (riding) _floors.clear();
    final standing =
        !riding &&
        (s.activity == Activity.still && !(step?.isAfter(since!) ?? false) ||
            step != null && f.at.difference(step) >= noSteps);
    final up = _floors.height(f.at);
    final climbing = _floors.climbing(f.at);
    _note = [
      if (s.activity != null) s.activity!.name,
      if (standing) 'standing',
      if (climbing) 'climbing',
      if (up.abs() >= 1) '${up > 0 ? 'up' : 'down'} ${up.abs().round()} m',
    ].join(', ');
    if (standing || climbing) return Stay.here;
    return up >= upstairsM ? Stay.upstairs : Stay.no;
  }

  /// [out]: what went out for the last fix. Away from the building, the ground there is the new street level.
  void went(Fix out) {
    final door = _door;
    if (_floors.height(out.at).abs() < upstairsM || door == null) {
      _door = out;
    } else if (!out.held &&
        distanceM(
              (lat: door.lat, lon: door.lon),
              (lat: out.lat, lon: out.lon),
            ) >
            buildingM) {
      _floors.clear();
      _door = out;
    }
  }
}

/// How far up from the street, by air pressure: it falls about 0.12 hPa a metre. The weather moves it as well, but over
/// hours, so only quick changes count: a lift or stairs, [_quickM] or more in [_window]. What they add up to is the
/// height. One floor on foot stays under that, and so does a hill.
class Floors {
  static const _window = Duration(seconds: 20);
  static const _quickM = 4.0;

  /// Less than this in [_window]: arrived.
  static const _doneM = 1.0;

  /// Without a reading for longer than this nothing is known any more.
  static const _gap = Duration(seconds: 60);

  final _last = <(DateTime, double)>[]; // time and metres, over [_window]
  double _height = 0;
  double? _from;

  void add(DateTime at, double hPa) {
    final m = 44330 * (1 - pow(hPa / 1013.25, 0.190295).toDouble());
    if (_last.isNotEmpty && at.difference(_last.last.$1) > _gap) clear();
    _last.add((at, m));
    while (_last.length > 1 && at.difference(_last[1].$1) >= _window) {
      _last.removeAt(0);
    }
    final (t, before) = _last.first;
    if (at.difference(t) < _window) return;
    final moved = (m - before).abs();
    final from = _from;
    if (from == null) {
      if (moved >= _quickM) _from = before;
    } else if (moved < _doneM) {
      _height += m - from;
      _from = null;
    }
  }

  bool climbing(DateTime now) => _from != null && _fresh(now);

  /// Metres above (below 0: under) where the readings began, or since [clear].
  double height(DateTime now) {
    if (!_fresh(now)) return 0;
    final from = _from;
    return _height + (from == null ? 0 : _last.last.$2 - from);
  }

  /// Where the phone is now is the street.
  void clear() {
    _last.clear();
    _height = 0;
    _from = null;
  }

  bool _fresh(DateTime now) =>
      _last.isNotEmpty && now.difference(_last.last.$1) <= _gap;
}
