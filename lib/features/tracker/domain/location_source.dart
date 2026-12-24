import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LocationAccess { denied, whileInUse, always }

/// Where fixes come from: the phone's GPS (`GeolocatorSource`), or a fake in tests.
abstract interface class LocationSource {
  Future<LocationAccess> access();

  /// Whether the phone's own location switch is on.
  Future<bool> enabled();

  /// Asks the user; may return less than [LocationAccess.always] (Android 11+ only grants that in settings).
  Future<LocationAccess> request();

  /// Background-capable stream of fixes, until cancelled. [indicator]: iPhone shows its blue location indicator
  /// while recording in the background (Overland's "App using location" switch); ignored on Android.
  /// [keepWhenStill]: iPhone keeps GPS on while you stand still (live: friends watch now, and the heartbeat needs the
  /// app awake) instead of pausing it to save battery; ignored on Android, which never pauses.
  Stream<Fix> fixes({bool indicator = false, bool keepWhenStill = false});
  Future<void> openSettings();
}

/// Overridden in `main.dart` with the real GPS; tests override it with a fake.
final locationSourceProvider = Provider<LocationSource>(
  (_) => throw UnimplementedError('override locationSourceProvider'),
);
