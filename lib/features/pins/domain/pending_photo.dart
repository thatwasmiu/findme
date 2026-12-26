import 'package:findme/features/pins/domain/pin.dart';
import 'package:flutter/foundation.dart';

/// A photo taken for a pin and not on Look Back yet. Kept on the phone (`UploadStore`) until it is, so it goes on after
/// the card, the app or the phone was closed.
@immutable
class PendingPhoto {
  const PendingPhoto({
    required this.id,
    required this.who,
    required this.path,
    required this.name,
    required this.takenAt,
    required this.lat,
    required this.lon,
    this.placeName,
    this.note,
    this.pinId,
    this.ownPin = true,
    this.address,
    this.mediaId,
    this.problem,
  });

  factory PendingPhoto.fromJson(Map<String, dynamic> j, String dir) =>
      PendingPhoto(
        id: j['id'] as String,
        who: j['who'] as String,
        path: '$dir/${j['file']}',
        name: j['name'] as String,
        takenAt: j['takenAt'] as String,
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        placeName: j['placeName'] as String?,
        note: j['note'] as String?,
        pinId: j['pinId'] as String?,
        ownPin: j['ownPin'] as bool,
        address: j['address'] as String?,
        mediaId: j['mediaId'] as String?,
        problem: j['problem'] as String?,
      );

  final String id;

  /// Whose photo: the account's id. It goes up only while this account is signed in.
  final String who;

  /// The photo itself, as the camera made it. Saved without its folder: iOS moves that with every update.
  final String path;
  final String name;
  final String takenAt;

  /// Where it was taken; [placeName] and [note] go to the new pin.
  final double lat;
  final double lon;
  final String? placeName;
  final String? note;

  /// The pin on Look Back. null: not made yet.
  final String? pinId;

  /// The pin is made for this photo (not one that was there already), and goes with it when it is thrown away.
  final bool ownPin;

  /// The upload's address: where to go on from.
  final String? address;

  /// It is there; this is what the pins list calls it.
  final String? mediaId;

  /// Look Back's machine word for why it refused the photo (`quota`, `too-big`…; `pin`: the pin is gone). Only the
  /// person can set it going again.
  final String? problem;

  /// The id its own pin has on the map until it is on Look Back.
  String get localPinId => '$localPrefix$id';

  Map<String, dynamic> toJson() => {
    'id': id,
    'who': who,
    'file': path.split('/').last,
    'name': name,
    'takenAt': takenAt,
    'lat': lat,
    'lon': lon,
    'placeName': placeName,
    'note': note,
    'pinId': pinId,
    'ownPin': ownPin,
    'address': address,
    'mediaId': mediaId,
    'problem': problem,
  };

  PendingPhoto copyWith({
    String? Function()? pinId,
    bool? ownPin,
    String? Function()? address,
    String? mediaId,
    String? Function()? problem,
  }) => PendingPhoto(
    id: id,
    who: who,
    path: path,
    name: name,
    takenAt: takenAt,
    lat: lat,
    lon: lon,
    placeName: placeName,
    note: note,
    pinId: pinId == null ? this.pinId : pinId(),
    ownPin: ownPin ?? this.ownPin,
    address: address == null ? this.address : address(),
    mediaId: mediaId ?? this.mediaId,
    problem: problem == null ? this.problem : problem(),
  );
}

const localPrefix = 'local:';

/// Your photos on their way.
@immutable
class Uploads {
  const Uploads({this.photos = const [], this.sending, this.landed = const {}});

  final List<PendingPhoto> photos;

  /// The photo on its way now; null: none (they wait for a connection, or there are none).
  final String? sending;

  /// Photos that arrived while the app was open: the pin's id on the map before -> on Look Back. A card open on such
  /// a pin stays open.
  final Map<String, String> landed;

  Uploads copyWith({
    List<PendingPhoto>? photos,
    String? Function()? sending,
    Map<String, String>? landed,
  }) => Uploads(
    photos: photos ?? this.photos,
    sending: sending == null ? this.sending : sending(),
    landed: landed ?? this.landed,
  );

  PinMedia _media(PendingPhoto p) => PinMedia(
    id: p.id,
    kind: 'image',
    status: 'local',
    local: LocalPhoto(
      path: p.path,
      state: p.problem != null
          ? LocalState.refused
          : p.id == sending || p.mediaId != null
          ? LocalState.sending
          : LocalState.waiting,
      problem: p.problem,
    ),
  );

  /// [pins] with the photos that are not there yet: in their pin, else as a pin of their own where they were taken.
  List<Pin> onto(List<Pin> pins) {
    if (photos.isEmpty) return pins;
    final there = {
      for (final p in pins)
        for (final m in p.media) m.id,
    };
    final left = [
      for (final p in photos)
        if (!there.contains(p.mediaId)) p,
    ];
    final ids = {for (final p in pins) p.id};
    return [
      for (final pin in pins)
        if (left.where((p) => p.pinId == pin.id).toList() case final mine
            when mine.isNotEmpty)
          pin.withMedia([...pin.media, for (final p in mine) _media(p)])
        else
          pin,
      for (final p in left)
        if (!ids.contains(p.pinId))
          Pin(
            id: p.localPinId,
            lat: p.lat,
            lon: p.lon,
            name: p.placeName,
            note: p.note,
            createdAt: p.takenAt,
            media: [_media(p)],
          ),
    ];
  }
}
