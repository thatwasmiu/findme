import 'package:flutter/foundation.dart';

/// A kept "together" moment (travel-heatmap chapter 32): you and [friend] both tapped Together within 30 minutes.
@immutable
class Moment {
  const Moment({required this.friend, required this.at, this.lat, this.lon});

  final String friend;
  final DateTime at;

  /// Where the first tap was (about 11 m), when that phone knew.
  final double? lat;
  final double? lon;

  static Moment? fromJson(Object? j) {
    if (j is! Map) return null;
    final friend = j['friend'];
    final at = DateTime.tryParse('${j['at']}');
    if (friend is! String || at == null) return null;
    final lat = j['lat'];
    final lon = j['lon'];
    final spot = lat is num && lon is num;
    return Moment(
      friend: friend,
      at: at,
      lat: spot ? lat.toDouble() : null,
      lon: spot ? lon.toDouble() : null,
    );
  }
}

/// A friend's open ask: they tapped Together on you; tap it too before [until] to keep the moment.
@immutable
class TogetherAsk {
  const TogetherAsk({
    required this.from,
    required this.at,
    required this.until,
  });

  final String from;
  final DateTime at;
  final DateTime until;

  static TogetherAsk? fromJson(Object? j) {
    if (j is! Map) return null;
    final from = j['from'];
    final at = DateTime.tryParse('${j['at']}');
    final until = DateTime.tryParse('${j['until']}');
    if (from is! String || at == null || until == null) return null;
    return TogetherAsk(from: from, at: at, until: until);
  }
}

/// What a tap did: `moment` when it answered their ask, else the time your ask went out (`asked`).
typedef TapResult = ({Moment? moment, DateTime? asked});

/// Your moments and the asks waiting on you, as GET /friends/together returns them.
@immutable
class TogetherState {
  const TogetherState({this.moments = const [], this.asks = const []});

  factory TogetherState.fromJson(Map<String, dynamic> j) => TogetherState(
    moments: [
      for (final m in (j['moments'] as List<dynamic>?) ?? const [])
        ?Moment.fromJson(m),
    ],
    asks: [
      for (final a in (j['asks'] as List<dynamic>?) ?? const [])
        ?TogetherAsk.fromJson(a),
    ],
  );

  final List<Moment> moments;
  final List<TogetherAsk> asks;

  static const empty = TogetherState();

  /// Moments with one friend, newest first.
  List<Moment> withFriend(String id) =>
      moments.where((m) => m.friend == id).toList();

  /// Their ask still open at [now], if any.
  TogetherAsk? askFrom(String id, DateTime now) {
    for (final a in asks) {
      if (a.from == id && a.until.isAfter(now)) return a;
    }
    return null;
  }

  /// Your tap kept [m]: it goes first, and their ask is answered.
  TogetherState kept(Moment m) => TogetherState(
    moments: [m, ...moments],
    asks: asks.where((a) => a.from != m.friend).toList(),
  );
}
