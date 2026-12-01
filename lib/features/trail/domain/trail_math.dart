import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';

/// Where someone was at clock time [t] (epoch seconds): null before their first print, a straight line between two
/// prints, standing still at the last print after it. Used to replay several people together.
(double, double)? atTime(List<TrackPoint> pts, num t) {
  if (pts.isEmpty || t < pts.first.t) return null;
  var i = 0;
  // ponytail: linear scan per frame; binary search if days get huge
  while (i < pts.length - 1 && pts[i + 1].t <= t) {
    i++;
  }
  final a = pts[i];
  if (i == pts.length - 1) return (a.lon, a.lat);
  final b = pts[i + 1];
  final span = b.t - a.t;
  final k = (t - a.t) / (span == 0 ? 1 : span);
  return (a.lon + (b.lon - a.lon) * k, a.lat + (b.lat - a.lat) * k);
}

/// Span to replay several people together: earliest to latest print of anyone. null = no friend has prints.
(int, int)? togetherSpan(List<TrackPoint> own, List<List<TrackPoint>> others) {
  final tracks = [own, ...others].where((p) => p.isNotEmpty).toList();
  if (own.isEmpty || tracks.length < 2) return null;
  final t0 = tracks.map((p) => p.first.t).reduce((a, b) => a < b ? a : b);
  final t1 = tracks.map((p) => p.last.t).reduce((a, b) => a > b ? a : b);
  return t1 > t0 ? (t0, t1) : null;
}

/// Where the replay is at [pos] (a fractional index into [pts]): (lon, lat, epoch seconds).
(double, double, double) at(List<TrackPoint> pts, double pos) {
  final f = pos.clamp(0, pts.length - 1).toDouble();
  final i = f.floor();
  final k = f - i;
  final a = pts[i];
  final b = pts[i + 1 < pts.length ? i + 1 : pts.length - 1];
  return (
    a.lon + (b.lon - a.lon) * k,
    a.lat + (b.lat - a.lat) * k,
    a.t + (b.t - a.t) * k,
  );
}

sealed class TimelineEntry {
  const TimelineEntry();
}

class StopEntry extends TimelineEntry {
  const StopEntry(this.stop);
  final Stop stop;
}

class MoveEntry extends TimelineEntry {
  const MoveEntry({
    required this.start,
    required this.end,
    required this.km,
    required this.to,
  });
  final int start;
  final int end;
  final double km;

  /// (lon, lat) of the last print of the move.
  final (double, double) to;
}

int _sec(String iso) => DateTime.parse(iso).millisecondsSinceEpoch ~/ 1000;

/// A day as stays and the moves between them (moves: the points strictly between two stays).
List<TimelineEntry> timeline(List<TrackPoint> points, List<Stop> stops) {
  final out = <TimelineEntry>[];
  num cursor = double.negativeInfinity;
  final sorted = [...stops]..sort((a, b) => a.start.compareTo(b.start));
  void pushMove(num until) {
    final seg = points.where((p) => p.t > cursor && p.t < until).toList();
    if (seg.length < 2) return;
    var m = 0.0;
    for (var i = 1; i < seg.length; i++) {
      m += distanceM(
        (lat: seg[i - 1].lat, lon: seg[i - 1].lon),
        (lat: seg[i].lat, lon: seg[i].lon),
      );
    }
    if (m < 100) return; // GPS wobble, not a trip
    final last = seg.last;
    out.add(
      MoveEntry(
        start: seg.first.t,
        end: last.t,
        km: m / 1000,
        to: (last.lon, last.lat),
      ),
    );
  }

  for (final s in sorted) {
    pushMove(_sec(s.start));
    out.add(StopEntry(s));
    cursor = _sec(s.end);
  }
  pushMove(double.infinity);
  return out;
}

/// Many days: one row per name with the total time (at its longest stay).
List<Stop> topStops(List<Stop> stops, {int n = 10}) {
  final byName = <String, Stop>{};
  for (final s in [...stops]..sort((a, b) => b.seconds.compareTo(a.seconds))) {
    final key =
        s.name ?? '${s.lat.toStringAsFixed(3)},${s.lon.toStringAsFixed(3)}';
    final seen = byName[key];
    byName[key] = seen == null
        ? s
        : seen.copyWith(seconds: seen.seconds + s.seconds);
  }
  return (byName.values.toList()
        ..sort((a, b) => b.seconds.compareTo(a.seconds)))
      .take(n)
      .toList();
}

const int _marginS = 15 * 60; // the server smooths and thins inside the window: redo a little before the end

/// Where a background refresh should start: from the start of the last stop while you are still there, else 15 min
/// before your last print. Never before [rangeFrom]; nothing loaded yet → the whole range.
String tailFrom(Track prev, String rangeFrom) {
  if (prev.points.isEmpty) return rangeFrom;
  final last = prev.points.last;
  final stop = prev.stops.isEmpty ? null : prev.stops.last;
  final fromMs = stop != null && _sec(stop.end) >= last.t - _marginS
      ? DateTime.parse(stop.start).millisecondsSinceEpoch
      : (last.t - _marginS) * 1000;
  return fromMs > DateTime.parse(rangeFrom).millisecondsSinceEpoch
      ? isoMs(DateTime.fromMillisecondsSinceEpoch(fromMs, isUtc: true))
      : rangeFrom;
}

/// The trail already loaded before [from], then the freshly fetched window from [from] on.
Track mergeTail(Track prev, Track tail, String from) {
  final t = DateTime.parse(from).millisecondsSinceEpoch;
  return Track(
    points: [...prev.points.where((p) => p.t * 1000 < t), ...tail.points],
    stops: [
      ...prev.stops.where(
        (s) => DateTime.parse(s.end).millisecondsSinceEpoch < t,
      ),
      ...tail.stops,
    ],
    last: tail.last ?? prev.last,
  );
}

/// What to ask /track for one shown friend: `<id>~<since>~<have>` (the web's `friendAsk`). A full read until we hold
/// a full answer ([v], the version of what they give); then only the newest part, also for a trip over several days.
String friendAsk(String id, FriendTrail? d, String? v, String todayIso) {
  if (d == null || d.points.isEmpty || v == null) return '$id~~';
  return '$id~${tailFrom(Track(points: d.points), todayIso)}~${d.last?.ts ?? ''}';
}

/// Fold a friend's answer into what we hold (the web's `friendMerge`). A full answer replaces it all; an incremental
/// one with the same version goes after `from`; a changed version (a trip taken away or added) drops it all, so the
/// next ask is full. The answer's `last` wins (null = no running trip given).
({FriendTrail trail, String? v}) friendMerge(
  FriendTrail? prev,
  String? prevV,
  FriendPart got,
  int todayStart,
) {
  if (got.unchanged && prev != null) return (trail: prev, v: prevV);
  if (got.full) return (trail: (points: got.points, last: got.last), v: got.v);
  if (prev == null || prevV == null || got.v != prevV) {
    return (trail: (points: const <TrackPoint>[], last: got.last), v: null);
  }
  final m = mergeTail(
    Track(points: prev.points, last: prev.last),
    Track(points: got.points, last: got.last),
    got.from ??
        isoMs(DateTime.fromMillisecondsSinceEpoch(todayStart, isUtc: true)),
  );
  return (trail: (points: m.points, last: got.last), v: prevV);
}
