import 'package:flutter/foundation.dart';

/// Your days, as the check-in service on Google Cloud counts them (travel-heatmap chapter 30).
@immutable
class Streak {
  const Streak({
    this.streak = 0,
    this.best = 0,
    this.total = 0,
    this.today = false,
    this.remindHour = defaultRemindHour,
  });

  factory Streak.fromJson(Map<String, dynamic> j) => Streak(
    streak: (j['streak'] as num?)?.toInt() ?? 0,
    best: (j['best'] as num?)?.toInt() ?? 0,
    total: (j['total'] as num?)?.toInt() ?? 0,
    today: j['today'] == true,
    remindHour: j.containsKey('remindHour')
        ? (j['remindHour'] as num?)?.toInt()
        : defaultRemindHour,
  );

  static const defaultRemindHour = 20;

  /// Days in a row up to today (or yesterday, while today is still open); 0 once a day was missed.
  final int streak;
  final int best;

  /// Days with a check-in, ever.
  final int total;

  /// Today already counted.
  final bool today;

  /// The evening reminder's hour on this phone's clock, or null = off.
  final int? remindHour;

  Streak copyWith({int? remindHour, bool clearRemind = false}) => Streak(
    streak: streak,
    best: best,
    total: total,
    today: today,
    remindHour: clearRemind ? null : (remindHour ?? this.remindHour),
  );

  @override
  bool operator ==(Object other) =>
      other is Streak &&
      other.streak == streak &&
      other.best == best &&
      other.total == total &&
      other.today == today &&
      other.remindHour == remindHour;

  @override
  int get hashCode => Object.hash(streak, best, total, today, remindHour);
}

/// The phone's zone as the service takes it: its offset from UTC now, `+07:00`. Summer time moves it, and the next
/// call says so.
String zoneOf(DateTime now) {
  final m = now.timeZoneOffset.inMinutes;
  final a = m.abs();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${m < 0 ? '-' : '+'}${two(a ~/ 60)}:${two(a % 60)}';
}
