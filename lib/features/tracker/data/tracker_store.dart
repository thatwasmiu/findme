import 'dart:convert';

import 'package:findme/core/storage/secure.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The ingest token and the account (Cognito `sub`) that saved it.
typedef IngestToken = ({String token, String sub});

/// The tracker's own settings: the ingest token (secret) and whether tracking is on (not secret).
/// The Keychain could not be read (an iPhone locked since it was turned on). Not the same as "no token": nothing
/// should ask the server for a new one because of it.
class StorageUnreadable implements Exception {
  const StorageUnreadable();
}

abstract interface class TrackerStore {
  Future<IngestToken?> token();

  /// Trims [raw]; an empty token is refused with an [ArgumentError].
  Future<void> saveToken(String raw, String sub);
  Future<bool> enabled();
  Future<void> setEnabled({required bool on});
  Future<void> forget();

  /// The account (Cognito `sub`) this phone's tracking belongs to: the token's, else whoever switched it on.
  Future<String?> owner();
  Future<void> setOwner(String sub);

  /// iPhone's blue "using location" indicator while tracking. A phone setting: [forget] keeps it.
  Future<bool> indicator();
  Future<void> setIndicator({required bool on});

  /// "More accurate location": the sensors help the GPS. A phone setting: [forget] keeps it.
  Future<bool> precise();
  Future<void> setPrecise({required bool on});

  /// The running trip's id (`POST /trips`); null = no trip. `'pending'`: started offline, not on the server yet.
  Future<String?> tripId();
  Future<void> setTripId(String? id);

  /// "Vị trí trực tiếp" and "Ghi hành trình" (step 4); null = never set (an app from before the switches).
  Future<bool?> live();
  Future<void> setLive({required bool on});
  Future<bool?> record();
  Future<void> setRecord({required bool on});

  /// The links the last trip went onto: the tile and the widget reuse them. A phone setting: [forget] keeps it.
  Future<List<String>> lastLinks();
  Future<void> setLastLinks(List<String> ids);

  /// The friends the last trip went to: the tile and the widget reuse them. A phone setting: [forget] keeps it.
  Future<List<String>> lastFriends();
  Future<void> setLastFriends(List<String> ids);

  /// When the running trip stops by itself; null = no end (an open trip, or no trip). Read natively by the tile
  /// (`flutter.findme.tripUntil`, epoch ms).
  Future<DateTime?> tripUntil();
  Future<void> setTripUntil(DateTime? at);

  /// The preset the tile and the widget start with ("1 giờ" the first time). A phone setting: [forget] keeps it.
  Future<TripPreset> lastPreset();
  Future<void> setLastPreset(TripPreset p);

  /// Trip starts (`{"start": key, "at": ms, "name", "links", "friends"}`) and ends (`{"end": id}`, or `"pending"` and
  /// the name when the start had no answer) not on the server yet, in order, as JSON.
  Future<String?> tripPending();
  Future<void> setTripPending(String? p);

  /// The running trip's numbers so far (`TripMeter.encode`); null = no trip.
  Future<String?> tripMeter();
  Future<void> setTripMeter(String? m);
}

class SecureTrackerStore implements TrackerStore {
  SecureTrackerStore([FlutterSecureStorage? storage])
    : _secure = storage ?? backgroundSafeStorage;

  @visibleForTesting
  FlutterSecureStorage get storage => _secure;

  /// Read once, then kept: a locked phone's Keychain is never needed again while the app runs.
  IngestToken? _cached;

  static const _tokenKey = 'findme.ingest';

  /// A plain bool in the legacy SharedPreferences file: Android's boot receiver reads it natively as
  /// `flutter.findme.tracking` in `FlutterSharedPreferences`.
  static const _onKey = 'findme.tracking';
  static const _ownerKey = 'findme.trackerOwner';
  static const _indicatorKey = 'findme.trackerIndicator';
  static const _preciseKey = 'findme.trackerPrecise';
  static const _tripIdKey = 'findme.tripId';
  static const _liveKey = 'findme.live';
  static const _recordKey = 'findme.record';

  /// Written by the app before the switches: the running trip had turned recording on. Read as "both off".
  static const _oldStartedKey = 'findme.tripStartedTracking';
  static const _linksKey = 'findme.lastLinks';
  static const _friendsKey = 'findme.lastFriends';
  static const _untilKey = 'findme.tripUntil';
  static const _presetKey = 'findme.tripPreset';
  static const _pendingKey = 'findme.tripPending';
  static const _meterKey = 'findme.tripMeter';

  final FlutterSecureStorage _secure;

  @override
  Future<IngestToken?> token() async {
    if (_cached != null) return _cached;
    final String? raw;
    try {
      raw = await _secure.read(key: _tokenKey);
    } on PlatformException {
      throw const StorageUnreadable();
    }
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return _cached = (token: j['token'] as String, sub: j['sub'] as String);
    } on Object {
      return null; // garbled (restored backup): a new one is fetched
    }
  }

  @override
  Future<void> saveToken(String raw, String sub) async {
    final t = raw.trim();
    if (t.isEmpty) throw ArgumentError.value(raw, 'raw', 'empty token');
    await _secure.write(
      key: _tokenKey,
      value: jsonEncode({'token': t, 'sub': sub}),
    );
    _cached = (token: t, sub: sub);
  }

  @override
  Future<bool> enabled() async =>
      (await SharedPreferences.getInstance()).getBool(_onKey) ?? false;

  @override
  Future<void> setEnabled({required bool on}) async {
    await (await SharedPreferences.getInstance()).setBool(_onKey, on);
  }

  @override
  Future<void> forget() async {
    _cached = null;
    await _secure.delete(key: _tokenKey);
    final p = await SharedPreferences.getInstance();
    await p.remove(_onKey);
    await p.remove(_ownerKey);
    await p.remove(_tripIdKey);
    await p.remove(_liveKey);
    await p.remove(_recordKey);
    await p.remove(_oldStartedKey);
    await p.remove(_untilKey);
    await p.remove(_pendingKey);
    await p.remove(_meterKey);
  }

  static Future<void> _put(String key, String? v) async {
    final p = await SharedPreferences.getInstance();
    v == null ? await p.remove(key) : await p.setString(key, v);
  }

  @override
  Future<String?> tripId() async =>
      (await SharedPreferences.getInstance()).getString(_tripIdKey);

  @override
  Future<void> setTripId(String? id) => _put(_tripIdKey, id);

  @override
  Future<bool?> live() => _switch(_liveKey);

  /// A saved switch; null = never saved, unless the old app's running trip had started recording (then off).
  Future<bool?> _switch(String key) async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(key) ??
        ((p.getBool(_oldStartedKey) ?? false) ? false : null);
  }

  @override
  Future<void> setLive({required bool on}) async {
    await (await SharedPreferences.getInstance()).setBool(_liveKey, on);
  }

  @override
  Future<bool?> record() => _switch(_recordKey);

  @override
  Future<void> setRecord({required bool on}) async {
    await (await SharedPreferences.getInstance()).setBool(_recordKey, on);
  }

  @override
  Future<List<String>> lastFriends() async =>
      (await SharedPreferences.getInstance()).getStringList(_friendsKey) ??
      const [];

  @override
  Future<void> setLastFriends(List<String> ids) async {
    await (await SharedPreferences.getInstance()).setStringList(
      _friendsKey,
      ids,
    );
  }

  @override
  Future<List<String>> lastLinks() async =>
      (await SharedPreferences.getInstance()).getStringList(_linksKey) ??
      const [];

  @override
  Future<void> setLastLinks(List<String> ids) async {
    await (await SharedPreferences.getInstance()).setStringList(_linksKey, ids);
  }

  @override
  Future<DateTime?> tripUntil() async {
    final ms = (await SharedPreferences.getInstance()).getInt(_untilKey);
    return ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  @override
  Future<void> setTripUntil(DateTime? at) async {
    final p = await SharedPreferences.getInstance();
    at == null
        ? await p.remove(_untilKey)
        : await p.setInt(_untilKey, at.millisecondsSinceEpoch);
  }

  @override
  Future<TripPreset> lastPreset() async =>
      presetOf((await SharedPreferences.getInstance()).getString(_presetKey)) ??
      TripPreset.h1;

  @override
  Future<void> setLastPreset(TripPreset p) => _put(_presetKey, p.key);

  @override
  Future<String?> tripPending() async =>
      (await SharedPreferences.getInstance()).getString(_pendingKey);

  @override
  Future<void> setTripPending(String? p) => _put(_pendingKey, p);

  @override
  Future<String?> tripMeter() async =>
      (await SharedPreferences.getInstance()).getString(_meterKey);

  @override
  Future<void> setTripMeter(String? m) => _put(_meterKey, m);

  @override
  Future<String?> owner() async =>
      (await token())?.sub ??
      (await SharedPreferences.getInstance()).getString(_ownerKey);

  @override
  Future<bool> indicator() async =>
      (await SharedPreferences.getInstance()).getBool(_indicatorKey) ?? false;

  @override
  Future<void> setIndicator({required bool on}) async {
    await (await SharedPreferences.getInstance()).setBool(_indicatorKey, on);
  }

  @override
  Future<bool> precise() async =>
      (await SharedPreferences.getInstance()).getBool(_preciseKey) ?? false;

  @override
  Future<void> setPrecise({required bool on}) async {
    await (await SharedPreferences.getInstance()).setBool(_preciseKey, on);
  }

  @override
  Future<void> setOwner(String sub) async {
    await (await SharedPreferences.getInstance()).setString(_ownerKey, sub);
  }
}

final trackerStoreProvider = Provider<TrackerStore>(
  (_) => SecureTrackerStore(),
);
