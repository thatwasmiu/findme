import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Why the Check in button's point did not reach your trail.
enum PointProblem {
  /// Location is switched off on the phone.
  off,

  /// The app may not use the location.
  denied,

  /// No position in time.
  silent,

  /// Offline, or the server refused it (try again).
  upload,

  /// Another account's tracking owns this phone's upload token.
  otherAccount,
}

class PointFailed implements Exception {
  const PointFailed(this.problem);
  final PointProblem problem;
}

/// One position with its accuracy: the most accurate of one-shot reads until one is within [good] metres or
/// [window] runs out (as a pin's, `bestSpot`, but the tracker's points need the accuracy too).
Future<Fix> bestFix(
  Future<Fix> Function(Duration limit) read, {
  double good = 20,
  Duration window = const Duration(seconds: 14),
  DateTime Function() now = DateTime.now,
}) async {
  final end = now().add(window);
  Fix? best;
  while (best == null || best.acc > good) {
    final left = end.difference(now());
    if (left <= Duration.zero) break;
    try {
      final f = await read(left);
      if (best == null || f.acc < best.acc) best = f;
    } on Object {
      if (best == null) rethrow;
      break;
    }
  }
  if (best == null) throw const PointFailed(PointProblem.silent);
  return best;
}

/// Where the phone is now, as a tracker point (the tracker's word for it while the GPS drifts); replaceable in tests.
/// Throws [PointFailed].
final checkinFixProvider = Provider<Future<Fix> Function()>(
  (ref) => () async {
    final held = ref.read(heldSpotProvider);
    if (held != null) {
      final now = ref.read(trackerClockProvider)().toUtc();
      return Fix(at: now, lat: held.lat, lon: held.lon, acc: held.acc);
    }
    const geo = GeoApi();
    if (!await geo.serviceOn()) throw const PointFailed(PointProblem.off);
    var p = await geo.permissionNow();
    if (p == LocationPermission.denied) p = await geo.askPermission();
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      throw const PointFailed(PointProblem.denied);
    }
    try {
      return await bestFix((limit) async {
        final g = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(timeLimit: limit),
        );
        return Fix(
          at: g.timestamp.toUtc(),
          lat: g.latitude,
          lon: g.longitude,
          acc: g.accuracy,
        );
      }).timeout(const Duration(seconds: 20));
    } on PointFailed {
      rethrow;
    } on Object {
      throw const PointFailed(PointProblem.silent);
    }
  },
);

/// The Check in button's point: one position sent to `/ingest` with this phone's upload token, so it lands in your
/// trail like the tracker's points (the owner's design). Uses the tracker's token when it is this account's; with
/// none yet, asks for one and keeps it for the tracker too. Throws [PointFailed].
class CheckinPoint {
  CheckinPoint(this._ref);

  final Ref _ref;

  Future<String> _token({required bool fresh}) async {
    final store = _ref.read(trackerStoreProvider);
    final sub = subOf(
      await _ref.read(authRepositoryProvider).getAccessToken() ?? '',
    );
    if (sub == null) throw const AuthExpired();
    final owner = await store.owner();
    if (owner != null && owner != sub) {
      throw const PointFailed(PointProblem.otherAccount);
    }
    final have = await store.token();
    if (!fresh && have != null && have.sub == sub) return have.token;
    final t = await _ref.read(ingestClientProvider).newToken();
    await store.saveToken(t, sub);
    return t;
  }

  /// Takes the position and uploads it. Returns once the server has stored it.
  Future<void> send() async {
    final fix = await _ref.read(checkinFixProvider)();
    final ingest = _ref.read(ingestClientProvider);
    for (final fresh in [false, true]) {
      final String token;
      try {
        token = await _token(fresh: fresh);
      } on PointFailed {
        rethrow;
      } on AuthExpired {
        rethrow;
      } on Object {
        throw const PointFailed(PointProblem.upload);
      }
      final r = await ingest.send(token, [fix], deviceIdForPlatform);
      switch (r) {
        case IngestResult.ok:
        case IngestResult.tripOver:
          return;
        case IngestResult.unauthorized:
          continue; // the token was replaced or turned off: one new one, once
        case IngestResult.rejected:
        case IngestResult.retry:
          throw const PointFailed(PointProblem.upload);
      }
    }
    throw const PointFailed(PointProblem.upload);
  }
}

final checkinPointProvider = Provider<CheckinPoint>(CheckinPoint.new);
