import 'dart:math';

import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/still_hold.dart';
import 'package:findme/features/trail/domain/colors.dart';

/// Slower than this (m/s, 1 km/h) by the GPS's own measure is standing still. Under the 0.5 a trip counts as moving
/// (`stillMs`), so a very slow stroll is not taken for standing.
const standingMs = 0.3;

/// Without a fix for longer than this, the GPS was off or out of reach: anything may have happened meanwhile.
const longGap = Duration(minutes: 1);

/// Further than this from the held spot, the measured speed is what is wrong, not the place.
const farM = 300.0;

/// Takes out places you never went to. Between tall buildings or at a door, a phone can report a chain of fixes that
/// walks off by itself, 10 m at a time, round a block and back. Each step is small and rated good, so nothing that
/// looks at places alone can tell it from a walk. The GPS measures speed another way (the Doppler shift of the
/// satellites' signal), and echoes off walls hardly change it while you stand: a step the speed does not account for is drift, and goes out as the
/// last believed spot at the new time ([holdWhenStill] does the same for a phone lying still).
///
/// When unsure it lets the fix through: no speed measured, a first fix, a long gap. One per GPS stream, fixes in order.
class DriftGuard {
  Fix? _raw; // the last fix as the phone gave it
  Fix? _spot; // the last place let through
  Fix? _good; // the last place let through that was GPS, not a guess
  bool _holding = false;
  int _moves = 0; // believed steps in a row while holding

  /// The speed kept saying "standing" while the place went [farM] away: it is not believed until it says [ridingMs].
  bool _deaf = false;

  /// [f] as it came, or taken back to the last believed spot. [stillSince]: `MotionChannel.stillSince`.
  Fix add(Fix f, {DateTime? stillSince}) {
    final raw = _raw;
    final spot = _spot;
    _raw = f;
    if ((f.speed ?? 0) >= ridingMs) _deaf = false;
    final still = holdWhenStill(f, good: _good, stillSince: stillSince);
    if (!identical(still, f)) {
      // Picked up again, the GPS may have wandered off meanwhile: it takes steps to end this hold too.
      _holding = _holding || f.speed != null;
      return still;
    }
    if (raw == null || spot == null || _deaf || _firstGps(f, spot)) {
      return _pass(f);
    }
    final away = _metres(spot, f);
    if (away > farM) {
      _deaf = _holding;
      return _pass(f);
    }
    final v = f.speed;
    final before = raw.speed;
    if (v == null || before == null) {
      // Nothing to judge by. While holding, a guess has to land clearly elsewhere to end it.
      return !_holding || away > max(50, 2 * f.acc) ? _pass(f) : _hold(f);
    }
    final step = _metres(raw, f);
    final gap = f.at.difference(raw.at);
    if (gap > longGap && step > max(30, 2 * f.acc)) return _pass(f);
    final top = max(v, before);
    final seconds = max(1, gap.inMilliseconds / 1000);
    if (top < standingMs || step / seconds > 1.5 * top + 1) return _hold(f);
    // Moving on after a hold takes two steps in a row, so one stray speed does not let the drift in.
    _moves++;
    return !_holding || _moves > 1 ? _pass(f) : _hold(f, 1);
  }

  /// The spot was only a Wi-Fi guess (a cold GPS starts with one). Between two GPS fixes the better rating decides
  /// nothing: drift rates itself as good as 4 m.
  static bool _firstGps(Fix f, Fix spot) =>
      f.acc <= roughM && spot.acc > roughM;

  Fix _pass(Fix f) {
    _spot = f;
    if (f.acc <= roughM) _good = f;
    _holding = false;
    _moves = 0;
    return f;
  }

  Fix _hold(Fix f, [int moves = 0]) {
    _holding = true;
    _moves = moves;
    return f.heldAt(_spot!);
  }

  static double _metres(Fix a, Fix b) =>
      distanceM((lat: a.lat, lon: a.lon), (lat: b.lat, lon: b.lon));
}
