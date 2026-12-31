import 'dart:math';

import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/motion_sense.dart';
import 'package:findme/features/tracker/domain/still_hold.dart';
import 'package:findme/features/trail/domain/colors.dart';

/// Slower than this (m/s, 1 km/h) by the GPS's own measure is standing still. Under the 0.5 a trip counts as moving
/// (`stillMs`), so a very slow stroll is not taken for standing.
const standingMs = 0.3;

/// Without a fix for longer than this, the GPS was off or out of reach: anything may have happened meanwhile.
const longGap = Duration(minutes: 1);

/// Further than this from the held spot, reached step by step, the measured speed is what is wrong, not the place. In
/// one step it is a jump, and has to be confirmed.
const farM = 300.0;

/// Faster than this (m/s, 250 km/h) is impossible, unless the GPS measures a speed like it: a plane. The same line as
/// `TripMeter`'s and the server's `dropJumps`.
const impossibleMs = 70.0;

/// So many steps in line with the measured speed, from where a jump landed, say the phone really is there.
const jumpProof = 3;

/// After this long without a fix a jump is no jump: the phone may have been off, or in a plane.
const quietGap = Duration(minutes: 10);

/// Takes out places you never went to. Between tall buildings or at a door, a phone can report a chain of fixes that
/// walks off by itself, 10 m at a time, round a block and back. Each step is small and rated good, so nothing that
/// looks at places alone can tell it from a walk. The GPS measures speed another way (the Doppler shift of the
/// satellites' signal), and echoes off walls hardly change it while you stand: a step the speed does not account for
/// is drift, and goes out as the last believed spot at the new time ([holdWhenStill] does the same for a phone lying
/// still).
///
/// A jump to a place the phone cannot have reached ([_jumped]) is held too, whatever its rating, until the fixes after
/// it confirm the place ([_confirmed]) or are back where they were.
///
/// With "More accurate location" on, the phone's sensors have a say too ([Stay]): what they keep in place stays, whatever
/// speed the GPS measures.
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

  /// Since a jump: the last fix out there, when it landed, the steps since and how many of them speak for it. [_raw]
  /// waits at the fix before it, for the way back.
  Fix? _far;
  late DateTime _landed;
  int _steps = 0;
  int _proof = 0;

  /// Fixes in a row without a jump. One alone (the first, often an old position) is no better than what contradicts it.
  int _agreed = 0;

  /// [f] as it came, or taken back to the last believed spot. [stillSince]: `MotionChannel.stillSince`;
  /// [stay]: `MotionSense.read`.
  Fix add(Fix f, {DateTime? stillSince, Stay stay = Stay.no}) {
    final raw = _raw;
    final spot = _spot;
    if ((f.speed ?? 0) >= ridingMs) _deaf = false;
    final still = holdWhenStill(f, good: _good, stillSince: stillSince);
    final jumped = raw != null && _jumped(raw, f);
    if (!identical(still, f)) {
      _far = null;
      if (!jumped) _raw = f;
      // Picked up again, the GPS may have wandered off meanwhile: it takes steps to end this hold too.
      _holding = _holding || f.speed != null;
      return still;
    }
    final far = _far;
    if (raw != null && spot != null) {
      if (far != null && _metres(far, f) < _metres(raw, f)) {
        if (_jumped(far, f)) return _land(f);
        if (!_confirmed(far, f, stay)) return f.heldAt(spot);
        _raw = f;
        return _pass(f);
      }
      _far = null; // back where it was
      if (jumped) {
        // Before any GPS fix there were only guesses.
        final first = _good == null && f.acc <= roughM;
        if (_agreed > 1 && !first) return _land(f);
        _agreed = 0;
      } else if (f.at.difference(raw.at) > quietGap && _metres(raw, f) > farM) {
        _agreed =
            0; // somewhere else after a silence: nothing speaks for it yet
      }
    }
    _agreed++;
    _raw = f;
    if (raw == null || spot == null || _deaf || _firstGps(f, spot)) {
      return _pass(f);
    }
    final away = _metres(spot, f);
    if (away > farM) {
      _deaf = _holding && f.at.difference(raw.at) <= longGap;
      return _pass(f);
    }
    if (stay == Stay.here || (stay == Stay.upstairs && away <= buildingM)) {
      return _hold(f);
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
    if (max(v, before) < standingMs || _tooFast(raw, f)) return _hold(f);
    // Moving on after a hold takes two steps in a row, so one stray speed does not let the drift in.
    _moves++;
    return !_holding || _moves > 1 ? _pass(f) : _hold(f, 1);
  }

  /// Whether [f] is out of reach from [from]: faster than anything but a plane whose speed both fixes measured, or
  /// over [farM] in one step that the measured speed does not account for. The ratings only count in favour of [f].
  bool _jumped(Fix from, Fix f) {
    final gap = f.at.difference(from.at);
    if (gap > quietGap) return false;
    final step = _metres(from, f);
    final ms = (step - from.acc - f.acc) / _seconds(from, f);
    final both = min(from.speed ?? 0, f.speed ?? 0);
    if (ms > max(impossibleMs, 1.5 * both + 1)) return true;
    return !_deaf && step > farM && _tooFast(from, f);
  }

  /// A jump landed at [f]: held, and watched from there.
  Fix _land(Fix f) {
    _far = f;
    _landed = f.at;
    _steps = _proof = 0;
    return f.heldAt(_spot!);
  }

  /// [f] stayed around where the jump landed. That place is real after [jumpProof] GPS steps the measured speed
  /// accounts for. Without them (no speed, or one stuck at 0) it takes as many steps and [longGap], and the first jump
  /// away from there is believed again. Steps the sensors deny ([stay]) speak for nothing.
  bool _confirmed(Fix far, Fix f, Stay stay) {
    _far = f;
    _steps++;
    final top = max(far.speed ?? standingMs, f.speed ?? standingMs);
    if (stay == Stay.no &&
        f.acc <= roughM &&
        top >= standingMs &&
        !_tooFast(far, f)) {
      _proof++;
    }
    final proven = _proof >= jumpProof;
    final insists = _steps >= jumpProof && f.at.difference(_landed) >= longGap;
    if (!proven && !insists) return false;
    _far = null;
    _agreed = proven ? jumpProof : 1;
    return true;
  }

  /// The step needs clearly more than the speed measured at either end; false when that is not known.
  static bool _tooFast(Fix a, Fix b) {
    final (v, w) = (a.speed, b.speed);
    if (v == null || w == null) return false;
    return _metres(a, b) / _seconds(a, b) > 1.5 * max(v, w) + 1;
  }

  static double _seconds(Fix a, Fix b) =>
      max(1, b.at.difference(a.at).inMilliseconds / 1000);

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
