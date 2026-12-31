import 'dart:async';
import 'dart:convert';

import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/data/sense_channel.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/data/trip_channel.dart';
import 'package:findme/features/tracker/data/wake_channel.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:geolocator/geolocator.dart'
    show LocationServiceDisabledException;
import 'package:mocktail/mocktail.dart';

class MockIngest extends Mock implements IngestClient;

/// A Cognito-shaped access token whose payload says `sub`.
String jwt(String sub) {
  final body = base64Url.encode(utf8.encode(jsonEncode({'sub': sub})));
  return 'h.${body.replaceAll('=', '')}.s';
}

class MemoryTrackerStore implements TrackerStore {
  IngestToken? saved;
  String? owned;
  bool on = false;
  bool indicatorOn = false;
  bool preciseOn = false;
  int forgets = 0;

  @override
  Future<bool> indicator() async => indicatorOn;
  @override
  Future<void> setIndicator({required bool on}) async => indicatorOn = on;
  @override
  Future<bool> precise() async => preciseOn;
  @override
  Future<void> setPrecise({required bool on}) async => preciseOn = on;

  @override
  Future<String?> owner() async => saved?.sub ?? owned;
  @override
  Future<void> setOwner(String sub) async => owned = sub;

  @override
  Future<IngestToken?> token() async {
    if (locked) throw const StorageUnreadable();
    return saved;
  }

  /// The iPhone's Keychain while locked: reading fails.
  bool locked = false;
  @override
  Future<void> saveToken(String raw, String sub) async {
    if (raw.trim().isEmpty) throw ArgumentError.value(raw);
    saved = (token: raw.trim(), sub: sub);
  }

  String? tripIdSaved;
  bool? liveSaved;
  bool? recordSaved;
  List<String> links = const [];
  List<String> friendIds = const [];
  DateTime? until;
  TripPreset preset = TripPreset.h1;
  String? pending;

  @override
  Future<String?> tripId() async => tripIdSaved;
  @override
  Future<void> setTripId(String? id) async => tripIdSaved = id;

  @override
  Future<bool?> live() async => liveSaved;

  @override
  Future<void> setLive({required bool on}) async => liveSaved = on;

  @override
  Future<bool?> record() async => recordSaved;

  @override
  Future<void> setRecord({required bool on}) async => recordSaved = on;

  @override
  Future<List<String>> lastFriends() async => friendIds;

  @override
  Future<void> setLastFriends(List<String> ids) async => friendIds = ids;

  @override
  Future<List<String>> lastLinks() async => links;

  @override
  Future<void> setLastLinks(List<String> ids) async => links = ids;
  @override
  Future<DateTime?> tripUntil() async => until;
  @override
  Future<void> setTripUntil(DateTime? at) async => until = at;
  @override
  Future<TripPreset> lastPreset() async => preset;
  @override
  Future<void> setLastPreset(TripPreset p) async => preset = p;
  @override
  Future<String?> tripPending() async => pending;
  @override
  Future<void> setTripPending(String? p) async => pending = p;

  String? meter;
  @override
  Future<String?> tripMeter() async => meter;
  @override
  Future<void> setTripMeter(String? m) async => meter = m;

  @override
  Future<bool> enabled() async => on;
  @override
  Future<void> setEnabled({required bool on}) async => this.on = on;
  @override
  Future<void> forget() async {
    forgets++;
    saved = null;
    owned = null;
    on = false;
    tripIdSaved = null;
    liveSaved = null;
    recordSaved = null;
    until = null;
    pending = null;
    meter = null;
  }
}

/// GPS driven by hand: [emit] a fix, set [granted].
class FakeLocation implements LocationSource {
  LocationAccess granted = LocationAccess.always;
  LocationAccess afterRequest = LocationAccess.always;

  /// The phone's own location switch.
  bool serviceOn = true;
  final ctl = StreamController<Fix>.broadcast();
  int listens = 0;
  int settingsOpened = 0;

  bool get listening => ctl.hasListener;

  void emit(Fix f) => ctl.add(f);

  /// How the plugin says GPS does not run, whatever the reason.
  void fail() => ctl.addError(const LocationServiceDisabledException());

  @override
  Future<LocationAccess> access() async => granted;
  @override
  Future<bool> enabled() async => serviceOn;
  @override
  Future<LocationAccess> request({required bool always}) async {
    lastAlways = always;
    return granted = afterRequest;
  }

  /// Whether the last [request] was for "Always".
  bool? lastAlways;

  @override
  Stream<Fix> fixes({
    bool indicator = false,
    bool keepWhenStill = false,
    bool precise = false,
  }) {
    lastPrecise = precise;
    listens++;
    lastIndicator = indicator;
    lastKeepWhenStill = keepWhenStill;
    return ctl.stream;
  }

  /// What the last [fixes] call asked for (the sensors' help).
  bool? lastPrecise;

  /// What the last [fixes] call asked for (iOS blue location indicator).
  bool? lastIndicator;

  /// What the last [fixes] call asked for (iOS: no pause when still).
  bool? lastKeepWhenStill;

  @override
  Future<void> openSettings() async => settingsOpened++;
  int locationSettingsOpened = 0;
  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
}

/// "More accurate location"'s sensors: [allow] is what the person answers.
class FakeSenseChannel extends SenseChannel {
  bool allow = true;
  int asked = 0;
  SenseParts has = (allowed: true, steps: true, air: true);

  @override
  Future<bool> ask() async {
    asked++;
    return allow;
  }

  @override
  Future<SenseParts> parts() async => has;
}

/// The tracker as other features see it: counts [forget] calls, does nothing else.
class FakeTracker extends TrackerController {
  FakeTracker([this.initial = const TrackerState()]);
  final TrackerState initial;
  int forgets = 0;
  int resumes = 0;
  bool failForget = false;

  /// Whether the last [forget] was to send what is left.
  bool? lastUpload;

  /// Every other action, by name (`turnOn`, `sendNow`…).
  final calls = <String>[];

  @override
  TrackerState build() => initial;
  @override
  Future<void> forget({bool upload = true}) async {
    forgets++;
    lastUpload = upload;
    if (failForget) throw StateError('storage broken');
  }

  @override
  Future<void> resume() async => resumes++;
  @override
  Future<void> turnOn() async => calls.add('turnOn');
  @override
  Future<void> turnOff() async => calls.add('turnOff');
  @override
  Future<void> setLive({required bool on}) async => calls.add('setLive:$on');
  @override
  Future<void> setRecord({required bool on}) async =>
      calls.add('setRecord:$on');
  @override
  Future<void> sendNow() async => calls.add('sendNow');
  @override
  Future<void> setIndicator({required bool on}) async =>
      calls.add('setIndicator:$on');
  @override
  Future<void> setPrecise({required bool on}) async =>
      calls.add('setPrecise:$on');
  @override
  Future<void> flush() async => calls.add('flush');
  @override
  Future<void> syncTrip() async => calls.add('syncTrip');
  @override
  Future<void> recover() async => calls.add('recover');
  @override
  Future<void> startTrip(TripPreset p) async => calls.add('startTrip:${p.key}');
  @override
  Future<void> endTrip() async => calls.add('endTrip');
  @override
  Future<void> toggleTrip() async => calls.add('toggleTrip');
}

/// The iOS significant-change bridge, by hand: counts start/stop, [fire] a wake.
class FakeWake implements WakeChannel {
  int starts = 0;
  int stops = 0;
  void Function()? _onWake;

  void fire() => _onWake?.call();

  /// Runs while the tracker waits for [start].
  Future<void> Function()? onStart;

  @override
  Future<void> start() async {
    starts++;
    await onStart?.call();
  }

  @override
  Future<void> stop() async => stops++;
  @override
  void onWake(void Function() f) => _onWake = f;
}

/// The Android trip bridge, by hand: records [synced] ends, [fire] a command from the tile / widget / alarm.
class FakeTripChannel implements TripChannel {
  final synced = <DateTime?>[];
  void Function(String)? _on;
  bool picker = false;

  void fire(String c) => _on?.call(c);

  @override
  Future<void> sync(DateTime? until) async => synced.add(until);
  @override
  void onCommand(void Function(String) f) => _on = f;
  @override
  Future<bool> takePicker() async {
    final p = picker;
    picker = false;
    return p;
  }
}

/// The broker, by hand: [accept] decides each connect, [drop] kicks us, [sent] keeps what was published.
class FakeLink implements LiveLink {
  bool accept = true;
  bool up = false;
  final connects = <({String clientId, String password})>[];
  final sent = <({String topic, String payload})>[];
  int disconnects = 0;
  Completer<bool>? hold;

  /// Each connect while true never answers (a socket stuck in Android's background network cut).
  bool hang = false;

  @override
  void Function()? onDrop;

  @override
  Future<bool> connect({
    required String clientId,
    required String password,
  }) async {
    connects.add((clientId: clientId, password: password));
    if (hang) return await Completer<bool>().future;
    final ok = hold != null ? await hold!.future : accept;
    up = ok;
    return ok;
  }

  @override
  void publish(String topic, String payload) {
    if (!up) throw StateError('not connected');
    sent.add((topic: topic, payload: payload));
  }

  @override
  void disconnect() {
    up = false;
    disconnects++;
  }

  void drop() {
    up = false;
    onDrop?.call();
  }
}
