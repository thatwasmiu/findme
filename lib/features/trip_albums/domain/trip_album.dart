import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/trips/domain/trip.dart';

/// How a trip album looks (Look Back's album modes that suit a trip).
enum AlbumStyle {
  scrapbook,
  manga,
  space;

  String get label => switch (this) {
    AlbumStyle.scrapbook => 'Scrapbook',
    AlbumStyle.manga => 'Manga',
    AlbumStyle.space => s.styleWall,
  };

  static AlbumStyle parse(String? s) =>
      values.firstWhere((v) => v.name == s, orElse: () => AlbumStyle.scrapbook);
}

/// What the person picked for a trip album (Look Back keeps it, so "Cập nhật album" builds the same again).
/// [exclude] lists the pictures left out, so pictures pinned later on a running trip go in by themselves.
class TripAlbumSettings {
  const TripAlbumSettings({
    this.style = AlbumStyle.scrapbook,
    this.exclude = const [],
    this.cover,
    this.captions = true,
    this.journey = true,
  });

  factory TripAlbumSettings.fromJson(Map<String, dynamic> j) {
    final exclude = j['exclude'] as List<dynamic>? ?? const <dynamic>[];
    return TripAlbumSettings(
      style: AlbumStyle.parse(j['mode'] as String?),
      exclude: [for (final id in exclude) id as String],
      cover: j['cover'] as String?,
      captions: j['captions'] != false,
      journey: j['journey'] != false,
    );
  }

  final AlbumStyle style;
  final List<String> exclude;
  final String? cover;
  final bool captions;
  final bool journey;

  TripAlbumSettings copyWith({
    AlbumStyle? style,
    List<String>? exclude,
    String? Function()? cover,
    bool? captions,
    bool? journey,
  }) => TripAlbumSettings(
    style: style ?? this.style,
    exclude: exclude ?? this.exclude,
    cover: cover == null ? this.cover : cover(),
    captions: captions ?? this.captions,
    journey: journey ?? this.journey,
  );
}

/// A trip's album on Look Back (`GET /lb/api/findme/trip-albums`).
class TripAlbum {
  const TripAlbum({
    required this.id,
    required this.tripId,
    required this.title,
    required this.pageCount,
    required this.settings,
    this.coverMediaId,
  });

  factory TripAlbum.fromJson(Map<String, dynamic> j) => TripAlbum(
    id: j['id'] as String,
    tripId: j['tripId'] as String,
    title: j['title'] as String,
    pageCount: (j['pageCount'] as num?)?.toInt() ?? 0,
    coverMediaId: j['coverMediaId'] as String?,
    settings: TripAlbumSettings.fromJson(
      j['settings'] as Map<String, dynamic>? ?? const {},
    ),
  );

  final String id;
  final String tripId;
  final String title;
  final int pageCount;
  final String? coverMediaId;
  final TripAlbumSettings settings;
}

/// One of the trip's pictures, with the pin it belongs to.
typedef TripPicture = ({Pin pin, PinMedia media});

/// The ready pictures of your pins made inside the trip's window, oldest first: the same rule Look Back uses
/// (a pin's time inside `from`…`until`, a running trip up to now).
List<TripPicture> tripPictures(List<Pin> pins, TripView trip, DateTime now) {
  final end = trip.until ?? now;
  bool within(Pin p) {
    if (p.sub != null) return false; // a friend's
    final at = DateTime.parse(p.createdAt);
    return !at.isBefore(trip.from) && !at.isAfter(end);
  }

  final inside = pins.where(within).toList();
  inside.sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return [
    for (final p in inside)
      for (final m in p.media)
        if (m.isReady) (pin: p, media: m),
  ];
}

String _dmy(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// The dates on the album: `20/11/2026`, or `20/11 – 22/11/2026` for a trip over several days (local time).
String tripDates(TripView trip, DateTime now) {
  final a = trip.from.toLocal();
  final b = (trip.until ?? now).toLocal();
  if (a.year == b.year && a.month == b.month && a.day == b.day) return _dmy(a);
  final start = a.year == b.year ? '${a.day}/${a.month}' : _dmy(a);
  return '$start – ${_dmy(b)}';
}

/// One map picture to take for the album: a place (its pin's id as [key]) or the whole trip (`route`).
class MapShot {
  const MapShot(this.key, this.points, this.label);

  final String key;

  /// Where the pins are, in trip order (lat, lon).
  final List<({double lat, double lon})> points;
  final String label;
}

/// The most places that get a map picture each (the first ones of the trip).
const maxPlaceMaps = 12;

/// The maps an album gets for these pictures: the whole route when the trip has two places or more, then one map
/// per place in trip order.
List<MapShot> mapShots(Iterable<TripPicture> pictures) {
  final seen = <String>{};
  final places = <MapShot>[];
  for (final p in pictures) {
    if (!seen.add(p.pin.id) || places.length >= maxPlaceMaps) continue;
    final at = (lat: p.pin.lat, lon: p.pin.lon);
    places.add(MapShot(p.pin.id, [at], p.pin.name ?? pinDate(p.pin.createdAt)));
  }
  return [
    if (places.length > 1)
      MapShot('route', [for (final m in places) ...m.points], s.wholeTrip),
    ...places,
  ];
}
