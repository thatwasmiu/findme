import 'dart:convert';
import 'dart:math';

import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/still_hold.dart';
import 'package:findme/features/tracker/domain/upload_policy.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:flutter/foundation.dart';

/// Slower than this (m/s, 1.8 km/h) is standing still: not shown as a speed, not counted as time on the move.
const stillMs = 0.5;

/// A rough fix that would need more than this (m/s, 250 km/h) to reach is a Wi-Fi guess, not a move: the server's
/// `dropJumps` line (travel-heatmap `lambdas/src/trail.ts`).
const _jumpMs = 70.0;

/// The running trip's numbers, worked out on the phone fix by fix: how far, how fast now, the average on the move
/// and the top speed. Never sent anywhere. A finished trip gets the same numbers from its paw prints
/// ([TripMeter.ofPoints]).
@immutable
class TripMeter {
  const TripMeter({
    required this.startedAt,
    this.metres = 0,
    this.moving = Duration.zero,
    this.topMs = 0,
    this.at,
    this.speedMs,
    this.seenAt,
    this.pace = 0,
  });

  /// The same rules over the trail the server keeps (already cleaned, so a little shorter than what the phone
  /// counted on the way).
  factory TripMeter.ofPoints(List<TrackPoint> points, DateTime startedAt) {
    var m = TripMeter(startedAt: startedAt);
    for (final p in points) {
      final at = DateTime.fromMillisecondsSinceEpoch(p.t * 1000, isUtc: true);
      m = m.add(Fix(at: at, lat: p.lat, lon: p.lon, acc: p.acc ?? 10), at);
    }
    return m;
  }

  final DateTime startedAt;
  final double metres;

  /// Time on the move: stops do not pull the average down.
  final Duration moving;

  /// The fastest that two good fixes in a row agree on (m/s). Shown through [peakMs].
  final double topMs;

  /// The last spot counted: the next move is measured from here.
  final Fix? at;

  /// The speed the last fix gave, and when (this phone's clock) it came in.
  final double? speedMs;
  final DateTime? seenAt;

  /// The speed of the last good GPS fix. A top speed needs two in a row, so one stray reading never makes one.
  final double pace;

  /// Average speed on the move (m/s); null until there is a move.
  double? get averageMs =>
      moving.inSeconds < 1 ? null : metres / (moving.inMilliseconds / 1000);

  /// The top speed to show (m/s); null until there is a move. Never under the average, which uneven fixes (none
  /// agreeing with the next) could otherwise give.
  double? get peakMs {
    final avg = averageMs;
    return avg == null ? null : max(topMs, avg);
  }

  /// The speed to show at [now] (m/s); null before the first fix. The GPS sends nothing while you stand still (10 m
  /// filter), so a speed with no fix after it for about three fixes' time is over: 0.
  double? speedAt(DateTime now) {
    final v = speedMs;
    final seen = seenAt;
    if (v == null || seen == null) return at == null ? null : 0;
    if (v < stillMs) return 0;
    final wait = (3 * max(5, 10 / v)).clamp(15, 30).round();
    return now.difference(seen) > Duration(seconds: wait) ? 0 : v;
  }

  Duration elapsed(DateTime now) {
    final d = now.difference(startedAt);
    return d.isNegative ? Duration.zero : d;
  }

  /// [f] counted in; [now] is this phone's clock.
  TripMeter add(Fix f, DateTime now) {
    if (f.acc > maxAccuracyM) return this;
    final a = at;
    if (a == null) return _with(at: f, speed: f.speed, now: now);
    final s = f.at.difference(a.at).inMilliseconds / 1000;
    if (s <= 0) return this;
    final d = distanceM((lat: a.lat, lon: a.lon), (lat: f.lat, lon: f.lon));
    final good = f.acc <= roughM;
    final wasGood = a.acc <= roughM;
    if (!(good && wasGood) && (d - a.acc - f.acc) / s > _jumpMs) {
      // One of the two is a guess: a GPS fix takes over from it, a guess is ignored.
      return good ? _with(at: f, speed: f.speed, now: now) : this;
    }
    // Under this it may only be the GPS wandering. A guess has to be twice as far away to count.
    // ponytail: Wi-Fi guesses further off than that, back and forth indoors on battery saver, still add up.
    final worst = max(a.acc, f.acc);
    final floor = good && wasGood ? max(minMoveM, worst) : 2 * worst;
    if (d < floor) {
      // Not a move, but a GPS fix is a better place to measure from than a guess.
      return _with(at: good && !wasGood ? f : a, speed: f.speed, now: now);
    }
    final v = d / s;
    final speed = f.speed ?? v;
    final fast = good ? speed : 0.0;
    return _with(
      at: f,
      speed: speed,
      now: now,
      metres: metres + d,
      moving: v < stillMs
          ? moving
          : moving + Duration(milliseconds: (s * 1000).round()),
      topMs: max(topMs, min(pace, fast)),
      pace: fast,
    );
  }

  /// No [speed] (the GPS gave none and it was not a move): the last one runs out by itself ([speedAt]).
  TripMeter _with({
    required Fix at,
    required double? speed,
    required DateTime now,
    double? metres,
    Duration? moving,
    double? topMs,
    double? pace,
  }) => TripMeter(
    startedAt: startedAt,
    metres: metres ?? this.metres,
    moving: moving ?? this.moving,
    topMs: topMs ?? this.topMs,
    at: at,
    speedMs: speed ?? speedMs,
    seenAt: speed == null ? seenAt : now,
    pace: pace ?? this.pace,
  );

  /// Kept on the phone after every move, so the numbers survive the app being closed or the phone restarting.
  String encode() => jsonEncode({
    'start': startedAt.millisecondsSinceEpoch,
    'm': metres,
    'moving': moving.inMilliseconds,
    'top': topMs,
    if (at != null) 'at': at!.toJson(),
  });

  static TripMeter? decode(String? raw) {
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return TripMeter(
        startedAt: DateTime.fromMillisecondsSinceEpoch(
          j['start'] as int,
          isUtc: true,
        ),
        metres: (j['m'] as num).toDouble(),
        moving: Duration(milliseconds: j['moving'] as int),
        topMs: (j['top'] as num).toDouble(),
        at: j['at'] == null
            ? null
            : Fix.fromJson(j['at'] as Map<String, dynamic>),
      );
    } on Object {
      return null; // garbled: the trip counts from here on
    }
  }
}
