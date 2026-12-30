import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/time/format.dart';

/// A trip as the server shows it (`GET /trips`, `POST /trips`; travel-heatmap trips-and-sharing spec): a named
/// window over your own points. `until` null with `running` = no end ("đến khi tắt").

class TripView {
  const TripView({
    required this.id,
    required this.name,
    required this.from,
    required this.until,
    required this.running,
  });

  factory TripView.fromJson(Map<String, dynamic> j) => TripView(
    id: j['id'] as String,
    name: j['name'] as String,
    from: DateTime.parse(j['from'] as String),
    until: j['until'] is String ? DateTime.parse(j['until'] as String) : null,
    running: j['running'] == true,
  );

  final String id;
  final String name;
  final DateTime from;
  final DateTime? until;
  final bool running;
}

String _two(int n) => n.toString().padLeft(2, '0');

/// The name a trip started from the button, tile or widget gets (the web's `autoName`): "Chuyến đi 30/11 14:05".
String autoName(DateTime at) {
  final l = at.toLocal();
  return s.tripAutoName(
    '${_two(l.day)}/${_two(l.month)} ${_two(l.hour)}:${_two(l.minute)}',
  );
}

/// "07:56 → 08:56 · 1 giờ"; with the day when the name doesn't say it, and with both when it ended on another day.
String tripWhen(TripView t) {
  final day = dm(ymd(t.from.toLocal()));
  final until = t.until;
  if (t.running || until == null) return '$day ${hhmm(t.from)}';
  final lastDay = dm(ymd(until.toLocal()));
  // From the minutes shown, so it always adds up with the two times.
  int minute(DateTime d) => d.millisecondsSinceEpoch ~/ 60000;
  final long = duration((minute(until) - minute(t.from)) * 60);
  if (lastDay != day) {
    return '$day ${hhmm(t.from)} → $lastDay ${hhmm(until)} · $long';
  }
  final shown = t.name.contains(day) ? '' : '$day ';
  return '$shown${hhmm(t.from)} → ${hhmm(until)} · $long';
}
