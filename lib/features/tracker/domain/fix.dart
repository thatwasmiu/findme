import 'package:findme/features/trail/domain/colors.dart';
import 'package:flutter/foundation.dart';

/// One GPS position recorded by this phone, waiting in the queue until the server has stored it.
@immutable
class Fix {
  const Fix({
    required this.at,
    required this.lat,
    required this.lon,
    required this.acc,
    this.speed,
    this.offM,
    this.sense,
  });

  factory Fix.fromJson(Map<String, dynamic> j) => Fix(
    at: DateTime.parse(j['t'] as String),
    lat: (j['lat'] as num).toDouble(),
    lon: (j['lon'] as num).toDouble(),
    acc: (j['acc'] as num).toDouble(),
  );

  final DateTime at;
  final double lat;
  final double lon;

  /// Horizontal accuracy in metres.
  final double acc;

  /// Metres per second as the GPS measured it (0 = standing); null when it did not say. For the running trip's
  /// numbers (`TripMeter`) and to spot drift (`DriftGuard`): neither queued nor sent.
  final double? speed;

  /// Taken back to an earlier spot ([heldAt]): how far from it the phone claimed to be. Neither queued nor sent.
  final double? offM;

  /// What the motion and pressure sensors said (`MotionSense.note`), for the 🐞 GPS tab. Neither queued nor sent.
  final String? sense;

  bool get held => offM != null;

  Fix sensed(String note) => Fix(
    at: at,
    lat: lat,
    lon: lon,
    acc: acc,
    speed: speed,
    offM: offM,
    sense: note,
  );

  /// This fix's time at [spot]'s place: "still there".
  Fix heldAt(Fix spot) => Fix(
    at: at,
    lat: spot.lat,
    lon: spot.lon,
    acc: spot.acc,
    speed: speed,
    sense: sense,
    offM: distanceM((lat: lat, lon: lon), (lat: spot.lat, lon: spot.lon)),
  );

  /// One queue line.
  Map<String, dynamic> toJson() => {
    't': at.toUtc().toIso8601String(),
    'lat': lat,
    'lon': lon,
    'acc': acc,
  };

  @override
  bool operator ==(Object other) =>
      other is Fix &&
      other.at.isAtSameMomentAs(at) &&
      other.lat == lat &&
      other.lon == lon &&
      other.acc == acc;

  @override
  int get hashCode => Object.hash(at.millisecondsSinceEpoch, lat, lon, acc);
}

/// The body Overland sends, which `/ingest` reads (travel-heatmap `lambdas/src/overland.ts`).
Map<String, dynamic> overlandBatch(List<Fix> fixes, String deviceId) => {
  'locations': [
    for (final f in fixes)
      {
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [f.lon, f.lat],
        },
        'properties': {
          'timestamp': f.at.toUtc().toIso8601String(),
          'horizontal_accuracy': f.acc,
          'device_id': deviceId,
        },
      },
  ],
};

/// `iphone` is the id Overland used, so an iPhone's points keep the same key on the server.
String get deviceIdForPlatform =>
    defaultTargetPlatform == TargetPlatform.iOS ? 'iphone' : 'android';
