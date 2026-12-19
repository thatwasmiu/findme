import 'dart:async';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long an album call may take before it counts as "Look Back away".
const tripAlbumTimeout = Duration(seconds: 10);

/// Why an album could not be made: `empty` (no ready picture left), `window` (not a trip Look Back takes),
/// `network` (Look Back away) or `other`.
class TripAlbumError implements Exception {
  const TripAlbumError(this.code);
  final String code;
}

/// Trip albums on Look Back (`/lb/api/findme/trip-albums`), on the pins session. Nothing in tracking, the map, trips
/// or shares calls this: if Look Back is away, the 📖 button stays hidden and that is all.
class TripAlbumsRepository {
  TripAlbumsRepository(this._cfg, this._pins);

  final AppConfig _cfg;
  final PinsRepository _pins;

  /// No Look Back address in this build: no albums at all.
  bool get enabled => _cfg.lookBack != null;

  /// A slow answer counts as none. (Not `onTimeout`: a future made as `Future<T>` would refuse its null.)
  Future<T?> _quick<T>(Future<T?> f) async {
    try {
      return await f.timeout(tripAlbumTimeout);
    } on TimeoutException {
      return null;
    }
  }

  Future<Response<dynamic>?> _send(
    String method,
    String path, [
    Object? body,
  ]) => _quick(_pins.lookBack(method, path, body));

  /// Your albums. null = unknown (no Look Back, Look Back away or too old to have albums): hide 📖.
  Future<List<TripAlbum>?> list() async {
    if (!enabled) return null;
    final r = await _send('GET', '/trip-albums');
    final data = r?.data;
    if (r == null || r.statusCode != 200 || data is! List) return null;
    return [
      for (final a in data) TripAlbum.fromJson(a as Map<String, dynamic>),
    ];
  }

  /// Make the trip's album, or build it again with these settings.
  /// [maps]: map pictures already uploaded ([uploadMap]), by pin id, and [routeMap] for the whole trip.
  Future<TripAlbum> save(
    TripView trip,
    String title,
    TripAlbumSettings s,
    DateTime now, {
    Map<String, String> maps = const {},
    String? routeMap,
  }) async {
    final body = {
      'title': title,
      'from': trip.from.millisecondsSinceEpoch,
      'until': trip.until?.millisecondsSinceEpoch,
      'mode': s.style.name,
      'dates': tripDates(trip, now),
      'exclude': s.exclude,
      'cover': s.cover,
      'captions': s.captions,
      'journey': s.journey,
      'maps': maps,
      'routeMap': routeMap,
    };
    final r = await _send('PUT', '/trip-albums/by-trip/${trip.id}', body);
    final data = r?.data;
    if (r == null) throw const TripAlbumError('network');
    if (r.statusCode == 200 && data is Map<String, dynamic>) {
      return TripAlbum.fromJson(data);
    }
    final word = data is Map ? '${data['error']}' : '';
    const known = {'empty', 'window'};
    throw TripAlbumError(known.contains(word) ? word : 'other');
  }

  /// Uploads one map picture (a PNG on the phone) into your Look Back album; its media id, or null when it did not
  /// go (the album is then made without it).
  Future<String?> uploadMap(String path) async {
    final res = await _send('POST', '/card-album');
    final data = res?.data;
    if (res?.statusCode != 200 || data is! Map) return null;
    final album = data['album'];
    if (album is! String) return null;
    try {
      return await _pins.uploadTus(
        {'albumId': album, 'role': 'map'},
        PinFile(path, 'map.png'),
        (_) {},
      );
    } on Object {
      return null;
    }
  }

  Future<void> delete(String id) async {
    final r = await _send('DELETE', '/trip-albums/$id');
    if (r == null) throw const TripAlbumError('network');
    if (r.statusCode != 204 && r.statusCode != 404) {
      throw const TripAlbumError('other');
    }
  }

  /// Where the WebView opens the album: Look Back's own page with a fresh ticket in the fragment, which never leaves
  /// the phone in a request, and the app's language (`lang`), which Look Back's page then speaks: the person may
  /// have picked one in Find Me that is not the phone's. null: no ticket (signed out, Find Me away).
  Future<Uri?> viewer(String id) async {
    final base = _cfg.lookBack;
    if (base == null) return null;
    final t = await _quick(_pins.ticket());
    if (t == null) return null;
    return Uri.parse(
      '$base/fm/$id#t=${Uri.encodeQueryComponent(t)}&lang=${currentLang.name}',
    );
  }
}

final tripAlbumsRepositoryProvider = Provider<TripAlbumsRepository>((ref) {
  ref.watch(signedInProvider);
  return TripAlbumsRepository(
    ref.watch(appConfigProvider),
    ref.watch(pinsRepositoryProvider),
  );
});
