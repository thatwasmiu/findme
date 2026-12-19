import 'dart:math';

import 'package:flutter/painting.dart';

/// Plan pins (travel-heatmap chapter 29): places you mean to go, picked on the map, in order and by day. Only you
/// see them. The phone makes the ids, so a plan made offline goes to the server later with the same id.

/// The server's caps (`itineraries.ts`); a free account keeps at most 5 plans (the server says `limit`).
const maxPlanStops = 40;
const maxPlanDays = 14;
const planNameMax = 60;
const stopNameMax = 80;
const stopNoteMax = 300;

final _rand = Random.secure();
const _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/// A new id the server accepts (`[A-Za-z0-9_-]{8,32}`): 16 random characters.
String newPlanId() => String.fromCharCodes(
  List.generate(16, (_) => _alphabet.codeUnitAt(_rand.nextInt(64))),
);

/// One stop: where, its name, the day of the plan (1 = the first), an optional time ("08:30") and note.
class PlanStop {
  const PlanStop({
    required this.id,
    required this.lat,
    required this.lon,
    required this.name,
    this.day = 1,
    this.time,
    this.note,
  });

  factory PlanStop.fromJson(Map<String, dynamic> j) => PlanStop(
    id: j['id'] as String,
    lat: (j['lat'] as num).toDouble(),
    lon: (j['lon'] as num).toDouble(),
    name: j['name'] as String,
    day: (j['day'] as num?)?.toInt() ?? 1,
    time: j['time'] as String?,
    note: j['note'] as String?,
  );

  final String id;
  final double lat;
  final double lon;
  final String name;
  final int day;
  final String? time;
  final String? note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'lat': lat,
    'lon': lon,
    'name': name,
    'day': day,
    if (time != null && time!.isNotEmpty) 'time': time,
    if (note != null && note!.isNotEmpty) 'note': note,
  };

  PlanStop copyWith({String? name, int? day, String? time, String? note}) =>
      PlanStop(
        id: id,
        lat: lat,
        lon: lon,
        name: name ?? this.name,
        day: day ?? this.day,
        time: time ?? this.time,
        note: note ?? this.note,
      );

  /// The same stop with no time (copyWith cannot set null).
  PlanStop withoutTime() =>
      PlanStop(id: id, lat: lat, lon: lon, name: name, day: day, note: note);
}

/// A plan: a name and its stops in order.
class Plan {
  const Plan({required this.id, required this.name, this.stops = const []});

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
    id: j['id'] as String,
    name: j['name'] as String,
    stops: [
      for (final s in j['stops'] as List<dynamic>? ?? const <dynamic>[])
        PlanStop.fromJson(s as Map<String, dynamic>),
    ],
  );

  final String id;
  final String name;
  final List<PlanStop> stops;

  /// What the server takes (`PUT /itineraries/{id}`) and what this phone keeps.
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'stops': [for (final s in stops) s.toJson()],
  };

  Plan copyWith({String? name, List<PlanStop>? stops}) =>
      Plan(id: id, name: name ?? this.name, stops: stops ?? this.stops);

  /// The last day a stop is on (1 when empty).
  int get days => stops.fold(1, (d, s) => max(d, s.day));

  /// The stops of each day, in plan order, days in order. Day numbers with no stop are left out.
  List<(int, List<PlanStop>)> get byDay {
    final out = <int, List<PlanStop>>{};
    for (final s in stops) {
      (out[s.day] ??= []).add(s);
    }
    final keys = out.keys.toList()..sort();
    return [for (final k in keys) (k, out[k]!)];
  }

  /// The stops drawn on the map in this order: by day, then plan order (a stop moved to day 1 joins day 1's line).
  List<PlanStop> get route => [for (final d in byDay) ...d.$2];

  Plan withStop(PlanStop s) => copyWith(stops: [...stops, s]);

  Plan replaceStop(PlanStop s) => copyWith(
    stops: [
      for (final x in stops)
        if (x.id == s.id) s else x,
    ],
  );

  Plan removeStop(String id) => copyWith(
    stops: [
      for (final x in stops)
        if (x.id != id) x,
    ],
  );

  /// Moves a stop one place earlier (`by` = -1) or later (+1) among the stops of its own day.
  Plan moveStop(String id, int by) {
    final list = [...stops];
    final i = list.indexWhere((s) => s.id == id);
    if (i < 0) return this;
    final day = list[i].day;
    var j = i + by;
    while (j >= 0 && j < list.length && list[j].day != day) {
      j += by;
    }
    if (j < 0 || j >= list.length) return this;
    final s = list.removeAt(i);
    list.insert(j, s);
    return copyWith(stops: list);
  }

  /// The number shown on a stop's flag: its place in [route], from 1.
  int numberOf(String stopId) => route.indexWhere((s) => s.id == stopId) + 1;
}

/// The gold of each day's flags and line: day 1 the app's gold, later days alternate deeper and lighter golds.
const _dayGolds = [
  Color(0xFFF5B83D),
  Color(0xFFE08A1E),
  Color(0xFFFFD27A),
  Color(0xFFC9771A),
  Color(0xFFFFE3A3),
];
Color dayGold(int day) => _dayGolds[(day - 1) % _dayGolds.length];

/// "08:30" for 8 h 30; null for an empty or impossible time.
String? hhmmOf(int? hour, int? minute) {
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}
