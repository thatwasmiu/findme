import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LocationAccess { denied, whileInUse, always }

/// Where fixes come from: the phone's GPS (`GeolocatorSource`), or a fake in tests.
abstract interface class LocationSource {
  Future<LocationAccess> access();

  /// Whether the phone's own location switch is on. True also when the phone could not say: trying tells.
  Future<bool> enabled();

  /// Asks the user, for "Always" too when [always]; may return less than [LocationAccess.always] (Android 11+ only grants
  /// that in settings).
  Future<LocationAccess> request({required bool always});

  /// Background-capable stream of fixes, until cancelled. [indicator]: iPhone shows its blue location indicator
  /// while recording in the background (Overland's "App using location" switch); ignored on Android.
  /// [keepWhenStill]: iPhone keeps GPS on while you stand still (live: friends watch now, and the heartbeat needs the
  /// app awake) instead of pausing it to save battery; ignored on Android, which never pauses.
  /// [precise]: the motion and air pressure sensors help to tell drift from moving (Android; the 📍 sheet's switch).
  /// An error means no more fixes for now, not why: ask [access] and [enabled].
  Stream<Fix> fixes({
    bool indicator = false,
    bool keepWhenStill = false,
    bool precise = false,
  });

  /// The app's own page in the phone's settings (its permissions).
  Future<void> openSettings();

  /// The phone's location settings (the switch, Google's Location Accuracy).
  Future<void> openLocationSettings();
}

/// Overridden in `main.dart` with the real GPS; tests override it with a fake.
final locationSourceProvider = Provider<LocationSource>(
  (_) => throw UnimplementedError('override locationSourceProvider'),
);
