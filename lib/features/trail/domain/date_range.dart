import 'package:findme/core/l10n/l10n.dart';
import 'package:flutter/foundation.dart';

/// A time window as the /track API takes it: ISO strings in JS `toISOString()` form.
@immutable
class DateRange {
  const DateRange({required this.from, required this.to, this.preset});

  final String from;
  final String to;

  /// The choice these days came from; null for picked dates. Not part of what is asked, so not of [==] either.
  final Preset? preset;

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'DateRange($from → $to)';
}

// "Tất cả" is gone on the web too: the trail API serves at most ~31 days at a time. "30 ngày" is the web's, left
// out here by the owner's choice (📅 still picks up to 31 days).
enum Preset {
  today,
  yesterday,
  d7;

  String get label => switch (this) {
    Preset.today => s.today,
    Preset.yesterday => s.yesterday,
    Preset.d7 => s.last7Days,
  };
}

/// JS `toISOString()`: UTC, always milliseconds, `Z` (Dart would print microseconds or drop them).
String isoMs(DateTime d) {
  final u = d.toUtc();
  final ms = DateTime.utc(
    u.year,
    u.month,
    u.day,
    u.hour,
    u.minute,
    u.second,
    u.millisecond,
  );
  final s = ms.toIso8601String(); // "…T03:04:05.006Z"
  return s.contains('.') ? s : s.replaceFirst('Z', '.000Z');
}

DateTime _localMidnight(DateTime now, int back) {
  final l = now.toLocal();
  return DateTime(l.year, l.month, l.day - back);
}

/// The local midnight that starts the day containing [now] (the same "today" as the date filter).
DateTime midnightOf(DateTime now) => _localMidnight(now, 0);

DateRange presetRange(Preset p, DateTime now) {
  final to = isoMs(now);
  switch (p) {
    case Preset.yesterday:
      return DateRange(
        from: isoMs(_localMidnight(now, 1)),
        to: isoMs(
          _localMidnight(now, 0).subtract(const Duration(milliseconds: 1)),
        ),
        preset: p,
      );
    case Preset.today:
      return DateRange(from: isoMs(_localMidnight(now, 0)), to: to, preset: p);
    case Preset.d7:
      return DateRange(from: isoMs(_localMidnight(now, 6)), to: to, preset: p);
  }
}

/// [r] as it reads on the day of [now]: "Hôm nay" left open overnight is the new day. Picked dates stay.
DateRange rolled(DateRange r, DateTime now) {
  final p = r.preset;
  if (p == null) return r;
  final next = presetRange(p, now);
  return next.from == r.from ? r : next;
}

/// Local "YYYY-MM-DD" dates; `to` is the last millisecond of toYmd's local day.
DateRange customRange(String fromYmd, String toYmd) {
  final f = fromYmd.split('-').map(int.parse).toList();
  final t = toYmd.split('-').map(int.parse).toList();
  return DateRange(
    from: isoMs(DateTime(f[0], f[1], f[2])),
    to: isoMs(
      DateTime(t[0], t[1], t[2] + 1).subtract(const Duration(milliseconds: 1)),
    ),
  );
}

/// True when the range is within one local calendar day.
bool isOneDay(DateRange r) {
  final a = DateTime.parse(r.from).toLocal();
  final b = DateTime.parse(r.to).toLocal();
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

/// True when the range reaches into today (local), so new points can still arrive in it.
bool isLive(DateRange r, {DateTime? now}) =>
    !DateTime.parse(r.to).isBefore(_localMidnight(now ?? DateTime.now(), 0));

/// The end to ask the server for: "now" while the range reaches today, else its own end.
String liveTo(DateRange r, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final s = isoMs(n);
  if (r.to.compareTo(s) > 0) return r.to;
  return isLive(r, now: n) ? s : r.to;
}

/// The earliest local midnight a plan keeps: [historyDays] days including today (the web's `oldestDay`). null = no limit.
DateTime? oldestDay(int? historyDays, DateTime now) =>
    historyDays == null ? null : _localMidnight(now, historyDays - 1);

/// A share link lives at most 24 h: a later expiry is asked as now + 24 h (the web's `capExpiry`).
DateTime capExpiry(DateTime t, DateTime now) {
  final max = now.add(const Duration(hours: 24));
  return t.isAfter(max) ? max : t;
}
