import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/tracker/data/motion_channel.dart';
import 'package:findme/features/tracker/data/sense_channel.dart';
import 'package:findme/features/tracker/domain/drift_guard.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/motion_sense.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// The phone's GPS, with Overland's recommended settings baked in: about 100 m wanted accuracy on iPhone (GPS
/// still answers, mostly 5-30 m), pause when still (not while live), and keep running with the app in the background.
/// Fixes that wander off by themselves are taken back to the last believed spot ([DriftGuard]).
class GeolocatorSource implements LocationSource {
  GeolocatorSource({
    this.motion = const MotionChannel(),
    this.sensors = const SenseChannel(),
  });

  /// Whether the phone has lain still (Android's accelerometer watch).
  final MotionChannel motion;

  /// Activity, steps and air pressure, for [fixes]' `precise`.
  final SenseChannel sensors;

  @override
  Future<LocationAccess> access() async =>
      _map(await Geolocator.checkPermission());

  @override
  Future<bool> enabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } on LocationServiceDisabledException {
      return true; // Google Play services did not answer; that says nothing about the switch
    }
  }

  @override
  Future<LocationAccess> request({required bool always}) async {
    // Already "all the time": asking again is pointless, and geolocator_android 5.2.1 would answer whileInUse
    // (it re-asks only FINE/COARSE, and reads "no background in the answer" as no background).
    final had = await access();
    if (had == LocationAccess.always ||
        (!always && had == LocationAccess.whileInUse)) {
      return had;
    }
    // The second ask is the "always" step (iOS, Android 10). Android 11+ answers whileInUse: the user has to pick
    // "Allow all the time" in settings, which the tracker sheet sends them to.
    if (await Geolocator.requestPermission() == LocationPermission.whileInUse &&
        always) {
      await Geolocator.requestPermission();
    }
    // What the phone now has decides, not what a request answered.
    return _map(await Geolocator.checkPermission());
  }

  @override
  Stream<Fix> fixes({
    bool indicator = false,
    bool keepWhenStill = false,
    bool precise = false,
  }) {
    final guard = DriftGuard();
    final sense = precise ? MotionSense() : null;
    final source =
        Geolocator.getPositionStream(
              locationSettings: _settings(indicator, keepWhenStill),
            )
            // Before a first fix some phones send 0,0 or a negative accuracy; the server would drop them anyway.
            .where(
              (p) => p.accuracy >= 0 && !(p.latitude == 0 && p.longitude == 0),
            )
            .map(
              (p) => Fix(
                at: p.timestamp.toUtc(),
                lat: p.latitude,
                lon: p.longitude,
                acc: p.accuracy,
                speed: _speed(p),
              ),
            )
            // In order: asyncMap waits for each answer before the next fix.
            .asyncMap((f) async {
              final stillSince = await motion.stillSince();
              if (sense == null) return guard.add(f, stillSince: stillSince);
              final stay = sense.read(f, await sensors.read());
              final out = guard.add(
                f.sensed(sense.note),
                stillSince: stillSince,
                stay: stay,
              );
              sense.went(out);
              return out;
            });
    // The sensors are watched exactly as long as someone listens to the fixes.
    StreamSubscription<Fix>? sub;
    var stopped = false;
    void stopMotion() {
      if (stopped) return; // the end of the GPS stream also cancels it
      stopped = true;
      unawaited(motion.stop());
      if (precise) unawaited(sensors.stop());
    }

    late final StreamController<Fix> out;
    out = StreamController<Fix>(
      onListen: () {
        unawaited(motion.start());
        if (precise) unawaited(sensors.start());
        sub = source.listen(
          out.add,
          onError: out.addError,
          onDone: () {
            stopMotion();
            unawaited(out.close());
          },
        );
      },
      onPause: () => sub?.pause(),
      onResume: () => sub?.resume(),
      onCancel: () async {
        // First, not after the wait: a restart starts the next watch meanwhile, which this would stop.
        stopMotion();
        await sub?.cancel();
      },
    );
    return out.stream;
  }

  /// 0 is "standing" only when the GPS also says how sure it is; without that, 0 (Android) or below (iPhone) is how
  /// the plugin says "unknown".
  static double? _speed(Position p) =>
      p.speed > 0 || (p.speed == 0 && p.speedAccuracy > 0) ? p.speed : null;

  @override
  Future<void> openSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  static LocationSettings _settings(bool indicator, bool keepWhenStill) =>
      switch (defaultTargetPlatform) {
        TargetPlatform.iOS => AppleSettings(
          accuracy: LocationAccuracy.medium, // kCLLocationAccuracyHundredMeters
          distanceFilter: 10,
          // Paused, iOS never resumes on its own: the significant-change wake restarts it after ~500 m. Fine for a
          // recording; live keeps it on (more battery) so friends see the move at once and the heartbeat fires.
          pauseLocationUpdatesAutomatically: !keepWhenStill,
          showBackgroundLocationIndicator: indicator,
        ),
        _ => AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
          // The distance filter is what adapts: on foot it lets a fix through every ~7 s, on a bike every 5 s
          // (about 55 m at 40 km/h), standing still none. ponytail: GPS still samples every 5 s while still;
          // restart the stream with a longer interval when still if the battery cost shows.
          intervalDuration: const Duration(seconds: 5),
          // POST_NOTIFICATIONS is not requested. ponytail: Android 13+ hides this notification until the user allows
          // notifications; the service still runs. Request it if users miss the notification.
          foregroundNotificationConfig: ForegroundNotificationConfig(
            notificationTitle: s.locNotifTitle,
            notificationText: s.locNotifText,
            notificationChannelName: s.locNotifChannel,
            // The plugin's default is the full-colour app icon, which the status bar flattens into a blob.
            notificationIcon: const AndroidResource(name: 'ic_notify'),
            color: Palette.panel,
            setOngoing: true,
            // A partial wake lock while recording. Without it the phone sleeps with the screen off: fixes arrive in
            // a batch at the next wake, and Dart's timers stop with the CPU, so the live link's MQTT ping never
            // leaves and the broker drops it at 1.5 x keep-alive (seen on a real phone: one publish, dropped at 90 s).
            enableWakeLock: true,
          ),
        ),
      };

  static LocationAccess _map(LocationPermission p) => switch (p) {
    LocationPermission.always => LocationAccess.always,
    LocationPermission.whileInUse => LocationAccess.whileInUse,
    _ => LocationAccess.denied,
  };
}
