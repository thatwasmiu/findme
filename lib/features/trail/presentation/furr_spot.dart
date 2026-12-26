import 'dart:async';

import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/upload_policy.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// How often the map asks the phone where it is, while the app is open.
const phoneEveryMs = 20000;

/// A phone reading older than this no longer counts: Furr goes back to your
/// last saved point until a new one comes.
const phoneFreshMs = 120000;

/// Where the phone is now. null: the phone won't tell (location off, or no
/// permission: the map never asks for it). Throws when this one read failed.
/// One-shot reads, not a position stream: geolocator_android shares one stream
/// with the settings of whoever opened it first, so a map stream could take
/// the tracker's foreground service away (see `bestSpot`).
Future<Fix?> readPhone({Duration limit = const Duration(seconds: 15)}) async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  final p = await Geolocator.checkPermission();
  if (p != LocationPermission.whileInUse && p != LocationPermission.always) {
    return null;
  }
  final g = await Geolocator.getCurrentPosition(
    locationSettings: LocationSettings(timeLimit: limit), // accuracy: best
  );
  return Fix(
    at: g.timestamp.toUtc(),
    lat: g.latitude,
    lon: g.longitude,
    acc: g.accuracy,
  );
}

/// The map's phone reading; replaceable in tests.
final phoneReadProvider = Provider<Future<Fix?> Function()>((_) => readPhone);

/// The phone's own GPS, read by the map every [phoneEveryMs] while the app is
/// open and you are signed in. Separate from the tracker: Furr follows the
/// phone even with recording and live sharing off. null: no current reading.
class PhoneSpot extends Notifier<Fix?> {
  Timer? _timer;
  int _seq = 0; // a read from before a sign-out must not land after it
  bool _paused = false;
  bool _signedIn = false;
  bool _reading = false;
  DateTime? _readAt; // by this app's clock: the phone's stamp may lag

  @override
  Fix? build() {
    _signedIn = ref.watch(signedInProvider);
    ref.onDispose(() => _timer?.cancel());
    _seq++;
    _timer?.cancel();
    _timer = null;
    _readAt = null;
    if (_signedIn) {
      _timer = Timer.periodic(const Duration(milliseconds: phoneEveryMs), (_) {
        if (!_paused) unawaited(read());
      });
      unawaited(Future.microtask(read));
    }
    return null;
  }

  DateTime _now() => ref.read(nowProvider)();

  /// One reading now (skipped while one is still running).
  Future<void> read() async {
    if (_reading || !_signedIn || !ref.mounted) return;
    _reading = true;
    final mine = _seq;
    try {
      final f = await ref.read(phoneReadProvider)();
      if (mine != _seq || !ref.mounted) return;
      if (f == null) {
        _clear();
      } else if (_usable(f)) {
        _readAt = _now();
        state = f;
      } else {
        _dropIfStale(); // a rough or empty answer: keep a recent one
      }
    } on Object {
      if (mine == _seq && ref.mounted) _dropIfStale(); // no answer this time
    } finally {
      _reading = false;
    }
  }

  /// Before a first fix some phones send 0,0 or a negative accuracy, and a
  /// cold GPS first answers with a rough Wi-Fi or cell fix.
  static bool _usable(Fix f) =>
      f.acc >= 0 && f.acc <= maxAccuracyM && !(f.lat == 0 && f.lon == 0);

  void _clear() {
    _readAt = null;
    state = null;
  }

  void _dropIfStale() {
    final at = _readAt;
    if (at != null && _now().difference(at).inMilliseconds > phoneFreshMs) {
      _clear();
    }
  }

  /// The app went to the background: stop reading.
  void paused() => _paused = true;

  /// Back in the app: an old reading goes at once, and a new one is asked.
  void resumed() {
    _paused = false;
    _dropIfStale();
    unawaited(read());
  }
}

final phoneSpotProvider = NotifierProvider<PhoneSpot, Fix?>(PhoneSpot.new);

/// Where Furr stands: the phone's GPS first, then your last saved point
/// (`GET /track`). `now`: a phone reading, not a saved point. The app never
/// receives live positions, so they play no part. While the tracker sees the
/// GPS drift, a reading only says "now"; the place is the tracker's.
typedef FurrSpot = ({LastPoint point, bool now});

final furrSpotProvider = Provider<FurrSpot?>((ref) {
  final gps = ref.watch(phoneSpotProvider);
  final last = ref.watch(trailControllerProvider.select((s) => s.track.last));
  final held = ref.watch(heldSpotProvider);
  if (gps != null) {
    final at = held ?? gps;
    return (
      point: LastPoint(lon: at.lon, lat: at.lat, ts: isoMs(gps.at)),
      now: true,
    );
  }
  return last == null ? null : (point: last, now: false);
});
