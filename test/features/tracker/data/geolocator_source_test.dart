import 'dart:io';

import 'package:findme/features/tracker/data/geolocator_source.dart';
import 'package:findme/features/tracker/data/motion_channel.dart';
import 'package:findme/features/tracker/data/sense_channel.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/motion_sense.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

/// The platform side as Android really answers: [granted] is what the phone has; [requestAnswers] what each
/// requestPermission() returns (geolocator_android 5.2.1 says whileInUse when "all the time" was already granted).
class FakeGeolocator extends GeolocatorPlatform {
  FakeGeolocator(this.granted, this.requestAnswers);

  LocationPermission granted;
  final List<LocationPermission> requestAnswers;
  int requests = 0;

  @override
  Future<LocationPermission> checkPermission() async => granted;

  @override
  Future<LocationPermission> requestPermission() async {
    final a = requestAnswers[requests.clamp(0, requestAnswers.length - 1)];
    requests++;
    return a;
  }

  LocationSettings? asked;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    asked = locationSettings;
    return const Stream.empty();
  }
}

void main() {
  test('already "all the time": always, without asking again', () async {
    final g = FakeGeolocator(LocationPermission.always, [
      LocationPermission.whileInUse,
    ]);
    GeolocatorPlatform.instance = g;
    expect(
      await GeolocatorSource().request(always: true),
      LocationAccess.always,
    );
    expect(g.requests, 0);
  });

  test('the phone, not the request answer, decides', () async {
    final g = FakeGeolocator(LocationPermission.denied, [
      LocationPermission.whileInUse,
    ]);
    GeolocatorPlatform.instance = g;
    // The user picks "all the time" in the second prompt, but the answer still says whileInUse.
    final r = GeolocatorSource().request(always: true).then((r) => r);
    g.granted = LocationPermission.always;
    expect(await r, LocationAccess.always);
  });

  test('for live alone: asked once, and not at all when allowed', () async {
    final g = FakeGeolocator(LocationPermission.denied, [
      LocationPermission.whileInUse,
    ]);
    GeolocatorPlatform.instance = g;
    final r = GeolocatorSource().request(always: false);
    g.granted = LocationPermission.whileInUse;
    expect(await r, LocationAccess.whileInUse);
    final asked = g.requests;
    expect(asked, lessThanOrEqualTo(1));
    await GeolocatorSource().request(always: false);
    expect(g.requests, asked);
  });

  test('only while using: whileInUse after asking twice', () async {
    final g = FakeGeolocator(LocationPermission.denied, [
      LocationPermission.whileInUse,
    ]);
    GeolocatorPlatform.instance = g;
    final r = GeolocatorSource().request(always: true);
    g.granted = LocationPermission.whileInUse;
    expect(await r, LocationAccess.whileInUse);
    expect(g.requests, 2);
  });

  // Without a wake lock Android sleeps with the screen off: fixes arrive in a batch at the next wake, and the Dart
  // timers stop with the CPU, so the MQTT keep-alive ping never leaves and the broker drops the link at 1.5 x 60 s.
  test('Android keeps the CPU awake while recording', () async {
    final g = FakeGeolocator(LocationPermission.always, [
      LocationPermission.always,
    ]);
    GeolocatorPlatform.instance = g;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await GeolocatorSource().fixes().drain<void>();
    final s = g.asked! as AndroidSettings;
    expect(s.foregroundNotificationConfig!.enableWakeLock, isTrue);
  });

  // The plugin looks the icon up by name when the notification shows, so a wrong name builds fine and fails there.
  test("the location notification uses Ferr's one-colour icon", () async {
    final g = FakeGeolocator(LocationPermission.always, [
      LocationPermission.always,
    ]);
    GeolocatorPlatform.instance = g;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await GeolocatorSource().fixes().drain<void>();
    final s = g.asked! as AndroidSettings;
    final icon = s.foregroundNotificationConfig!.notificationIcon;
    expect(icon.defType, 'drawable');
    expect(
      File('android/app/src/main/res/drawable/${icon.name}.xml').existsSync(),
      isTrue,
    );
  });

  stillTests();
}

/// The motion watch, by hand: [since] is what "stillSince" answers.
class FakeMotion extends MotionChannel {
  DateTime? since;
  int starts = 0;
  int stops = 0;

  @override
  Future<void> start() async => starts++;
  @override
  Future<void> stop() async => stops++;
  @override
  Future<DateTime?> stillSince() async => since;
}

/// The other sensors, by hand: [now] is what they say. [log]: the calls in order.
class FakeSense extends SenseChannel {
  Sensed now = const Sensed();
  final log = <String>[];

  @override
  Future<void> start() async => log.add('start');
  @override
  Future<void> stop() async => log.add('stop');
  @override
  Future<Sensed> read() async {
    log.add('read');
    return now;
  }
}

/// Hands out [positions] as the GPS stream.
class ListGeolocator extends FakeGeolocator {
  ListGeolocator(this.positions)
    : super(LocationPermission.always, [LocationPermission.always]);
  final List<Position> positions;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      Stream.fromIterable(positions);
}

Position pos(
  int sec,
  double lat,
  double acc, [
  double speed = 0,
  double speedAcc = 0,
]) => Position(
  latitude: lat,
  longitude: 105.78,
  timestamp: DateTime.utc(2026, 12, 23, 10).add(Duration(seconds: sec)),
  accuracy: acc,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: speed,
  speedAccuracy: speedAcc,
);

void stillTests() {
  test("the GPS's speed comes along; 0 with no accuracy is unknown", () async {
    GeolocatorPlatform.instance = ListGeolocator([
      pos(0, 21.03, 6, 9.5),
      pos(5, 21.031, 6),
      pos(10, 21.032, 6, -1),
      pos(15, 21.032, 6, 0, 0.3),
    ]);
    final got = await GeolocatorSource(motion: FakeMotion()).fixes().toList();
    expect(got.map((f) => f.speed), [9.5, null, null, 0]);
  });

  test('lying still: a Wi-Fi guess goes out as the GPS spot', () async {
    GeolocatorPlatform.instance = ListGeolocator([
      pos(0, 21.03, 6),
      pos(120, 21.033, 60),
    ]);
    final m = FakeMotion()..since = DateTime.utc(2026, 12, 23, 9, 55);
    final got = await GeolocatorSource(motion: m).fixes().toList();
    expect(got.map((f) => (f.lat, f.acc)), [(21.03, 6.0), (21.03, 6.0)]);
    expect(got.last.at, DateTime.utc(2026, 12, 23, 10, 2));
    expect([m.starts, m.stops], [1, 1]);
  });

  test('drift the speed does not account for stays at the last spot', () async {
    GeolocatorPlatform.instance = ListGeolocator([
      pos(0, 21.03, 6, 0.1, 0.3),
      pos(5, 21.0301, 9, 0, 0.3),
      pos(10, 21.0302, 9, 0.1, 0.3),
    ]);
    final got = await GeolocatorSource(motion: FakeMotion()).fixes().toList();
    expect(got.map((f) => f.lat), everyElement(21.03));
    expect(got.map((f) => f.held), [false, true, true]);
  });

  test('moving: the Wi-Fi guess goes out as it came', () async {
    GeolocatorPlatform.instance = ListGeolocator([
      pos(0, 21.03, 6),
      pos(120, 21.033, 60),
    ]);
    final got = await GeolocatorSource(motion: FakeMotion()).fixes().toList();
    expect(got.map((f) => (f.lat, f.acc)), [(21.03, 6.0), (21.033, 60.0)]);
  });

  test('more accurate: a walk the steps deny stays at the last spot', () async {
    final walk = [
      pos(0, 21.03, 6, 0.1, 0.3),
      pos(5, 21.0301, 9, 2.2, 0.3),
      pos(10, 21.0302, 9, 2.2, 0.3),
      pos(15, 21.0303, 9, 2.2, 0.3),
    ];
    GeolocatorPlatform.instance = ListGeolocator(walk);
    final sense = FakeSense()
      ..now = Sensed(lastStep: DateTime.utc(2026, 12, 23, 9, 59));
    final source = GeolocatorSource(motion: FakeMotion(), sensors: sense);
    final plain = await source.fixes().toList();
    expect(plain.map((f) => f.held), everyElement(isFalse));
    expect(sense.log, isEmpty, reason: 'off: the sensors stay off');

    final got = await source.fixes(precise: true).toList();
    expect(got.map((f) => f.lat), everyElement(21.03));
    expect(got.last.sense, 'standing');
    expect(sense.log.first, 'start');
    expect(sense.log.last, 'stop');
  });

  test('a restart stops the old watch before the new one starts', () async {
    GeolocatorPlatform.instance = ListGeolocator([pos(0, 21.03, 6)]);
    final sense = FakeSense();
    final source = GeolocatorSource(motion: FakeMotion(), sensors: sense);
    final old = source.fixes(precise: true).listen((_) {});
    final gone = old.cancel();
    final next = source.fixes(precise: true).listen((_) {});
    expect(sense.log, ['start', 'stop', 'start']);
    await gone;
    expect(sense.log.where((x) => x == 'stop'), hasLength(1));
    await next.cancel();
  });
}
