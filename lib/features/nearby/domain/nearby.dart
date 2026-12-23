import 'package:findme/features/trail/domain/colors.dart';

/// Nearby buzz (guide 27): when a friend you asked to be told about comes close, one notification. Pure: the
/// positions come in, the ids to tell about go out; who is watched, the notification and the clock live elsewhere.
///
/// A friend counts as near within [nearM] of you, both positions at most [fresh] old and neither blurrier than
/// [blurM]. Told once, a friend is told about again only after going over [apartM] away (so walking along the edge
/// of the circle does not buzz again and again) and after [quiet] since the last time.
class NearbyRule {
  NearbyRule({
    this.nearM = 500,
    this.apartM = 1000,
    this.quiet = const Duration(hours: 3),
    this.fresh = const Duration(minutes: 10),
    this.blurM = 200,
  });

  final double nearM;
  final double apartM;
  final Duration quiet;
  final Duration fresh;
  final double blurM;

  ({double lat, double lon, DateTime at})? _me;
  final _them = <String, ({double lat, double lon, DateTime at})>{};

  /// Friends told about and not yet seen [apartM] away since.
  final _close = <String>{};
  final _told = <String, DateTime>{};

  /// Your own position. Returns the friends to tell about now.
  List<String> me(
    double lat,
    double lon,
    DateTime at, {
    required DateTime now,
    double? acc,
  }) {
    if (acc != null && acc > blurM) return const [];
    _me = (lat: lat, lon: lon, at: at);
    return [
      for (final id in _them.keys.toList())
        if (_check(id, now)) id,
    ];
  }

  /// A friend's live position. Returns `[id]` if they should be told about now.
  List<String> friend(
    String id,
    double lat,
    double lon,
    DateTime at, {
    required DateTime now,
    double? acc,
  }) {
    if (acc != null && acc > blurM) return const [];
    _them[id] = (lat: lat, lon: lon, at: at);
    return _check(id, now) ? [id] : const [];
  }

  /// A friend cleared their position (Live off), or is no longer watched.
  void forget(String id) {
    _them.remove(id);
  }

  /// How far a friend is now, if both positions are known (for the notification's text).
  double? distanceTo(String id) {
    final m = _me;
    final t = _them[id];
    if (m == null || t == null) return null;
    return distanceM((lat: m.lat, lon: m.lon), (lat: t.lat, lon: t.lon));
  }

  bool _check(String id, DateTime now) {
    final m = _me;
    final t = _them[id];
    if (m == null || t == null) return false;
    if (now.difference(m.at) > fresh || now.difference(t.at) > fresh) {
      return false;
    }
    final d = distanceM((lat: m.lat, lon: m.lon), (lat: t.lat, lon: t.lon));
    if (d > apartM) {
      _close.remove(id);
      return false;
    }
    if (d > nearM || _close.contains(id)) return false;
    final last = _told[id];
    if (last != null && now.difference(last) < quiet) return false;
    _close.add(id);
    _told[id] = now;
    return true;
  }
}

/// Rounds a distance for the notification: "about 300 m", never the exact metres.
int roundedM(double d) => d < 100 ? 100 : ((d / 50).round() * 50);

/// A friend's live message (`{lat, lon, ts, acc}` from the broker), or null for a cleared or unreadable one.
({double lat, double lon, DateTime at, double? acc})? readLive(
  Map<String, dynamic>? j,
) {
  if (j == null) return null;
  final lat = j['lat'];
  final lon = j['lon'];
  final ts = j['ts'];
  final acc = j['acc'];
  if (lat is! num || lon is! num || ts is! int) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  return (
    lat: lat.toDouble(),
    lon: lon.toDouble(),
    at: DateTime.fromMillisecondsSinceEpoch(ts * 1000, isUtc: true),
    acc: acc is num ? acc.toDouble() : null,
  );
}
