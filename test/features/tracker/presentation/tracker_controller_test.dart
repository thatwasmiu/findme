import 'dart:async';
import 'dart:io';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/checkin/data/checkin_point.dart';
import 'package:findme/features/pins/domain/pin.dart' show FixOk;
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/data/point_queue.dart';
import 'package:findme/features/tracker/data/wake_channel.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

var _s = 0;

/// [north]: metres north of the usual spot.
Fix fx({double north = 0}) => Fix(
  at: DateTime.utc(2026, 11, 4).add(Duration(seconds: _s++)),
  lat: 10.77 + north / 111195,
  lon: 106.7,
  acc: 9,
);

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class FakeTrailWidget implements TrailWidget {
  int starts = 0;
  int stops = 0;
  int refreshes = 0;
  int clears = 0;
  bool throwOnFix = false;
  void Function(Fix)? onFixHook;

  @override
  void onFix(Fix f) {
    if (throwOnFix) throw StateError('widget broke');
    onFixHook?.call(f);
  }

  @override
  void start() => starts++;
  @override
  void stop() => stops++;
  @override
  Future<void> refresh() async => refreshes++;
  @override
  Future<void> clear() async => clears++;
}

void main() {
  setUpAll(() {
    registerFallbackValue(<Fix>[]);
    registerFallbackValue(<String, Object>{});
  });

  late MockFriends friends;
  late MockTrips trips;
  late MockShares shares;
  late FakeTripChannel trip;

  late Directory dir;
  late PointQueue queue;
  late MemoryTrackerStore store;
  late FakeLocation gps;
  late FakeWake wake;
  late FakeSenseChannel sense;
  late MockIngest ingest;
  late DateTime now;
  late ProviderContainer c;
  late FakeTrailWidget trail;
  late StreamController<bool> power;
  late List<Override> base;
  var saving = false;
  var shown = true; // the app is on the screen

  TrackerController ctl() => c.read(trackerControllerProvider.notifier);
  TrackerState st() => c.read(trackerControllerProvider);
  void answer(IngestResult r) =>
      when(() => ingest.send(any(), any(), any())).thenAnswer((_) async => r);
  Future<void> emit(int n, {bool waitUploads = true}) async {
    for (var i = 0; i < n; i++) {
      gps.emit(fx());
      await settle();
      await ctl().idle(uploads: waitUploads);
    }
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tracker');
    queue = PointQueue(dir);
    store = MemoryTrackerStore()..saved = (token: 'tok', sub: 'sub-1');
    gps = FakeLocation();
    wake = FakeWake();
    sense = FakeSenseChannel();
    ingest = MockIngest();
    now = DateTime.utc(2026, 11, 4, 12);
    shown = true;
    answer(IngestResult.ok);
    when(() => ingest.newToken()).thenAnswer((_) async => 'issued');
    trail = FakeTrailWidget();
    friends = quietFriends();
    trips = quietTrips();
    shares = MockShares();
    when(shares.list).thenAnswer((_) async => []);
    trip = FakeTripChannel();
    power = StreamController<bool>.broadcast();
    base = [
      ...baseOverrides(
        auth: fakeAuth(token: jwt('sub-1')),
        trackerStore: store,
        friends: friends,
        shares: shares,
        trips: trips,
        trip: trip,
        charging: power.stream,
        sense: sense,
        fakeTracker: false,
        powerSaving: () => saving,
        gpsMayStart: () => shown,
        onScreen: () => shown,
      ),
      pointQueueProvider.overrideWith((_) async => queue),
      locationSourceProvider.overrideWithValue(gps),
      wakeChannelProvider.overrideWithValue(wake),
      ingestClientProvider.overrideWithValue(ingest),
      trackerClockProvider.overrideWithValue(() => now),
      trailWidgetProvider.overrideWithValue(trail),
    ];
    c = ProviderContainer(overrides: base);
  });
  tearDown(() {
    c.dispose();
    dir.deleteSync(recursive: true);
  });

  test('turnOn without always -> needAlways, not listening', () async {
    gps.afterRequest = LocationAccess.whileInUse;
    await ctl().turnOn();
    expect(st().problem, TrackerProblem.needAlways);
    expect(st().on, isFalse);
    expect(gps.listening, isFalse);
    expect(store.on, isFalse);
  });

  test('power saving on when GPS starts -> saving; off -> not', () async {
    addTearDown(() => saving = false);
    await ctl().turnOn();
    expect(st().saving, isFalse);
    await ctl().turnOff();
    saving = true;
    await ctl().turnOn();
    expect(st().on, isTrue);
    expect(st().saving, isTrue);
  });

  test(
    'fixes are queued and the 50th triggers an upload; ok commits',
    () async {
      await ctl().turnOn();
      expect(store.on, isTrue);
      expect(st().on, isTrue);
      // The very first fix uploads (nothing sent yet); after that, wait for 50.
      await emit(1);
      verify(() => ingest.send('tok', any(), any())).called(1);
      await emit(49);
      verifyNever(() => ingest.send(any(), any(), any()));
      expect(st().queued, 49);
      await emit(1);
      verify(() => ingest.send('tok', any(that: hasLength(50)), any()))
          .called(1);
      expect(st().queued, 0);
      expect(st().lastOk, now);
      expect(st().lastFix, isNotNull);
    },
  );

  test(
    'while the GPS drifts, the held spot; gone with a believed fix',
    () async {
      c.listen(heldSpotProvider, (_, _) {});
      Fix? held() => c.read(heldSpotProvider);
      await ctl().turnOn();
      await emit(1);
      expect(held(), isNull);
      final spot = fx().heldAt(fx());
      gps.emit(spot);
      await settle();
      await ctl().idle();
      expect(held(), spot);
      await emit(1);
      expect(held(), isNull);
      gps.emit(spot);
      await settle();
      await ctl().idle();
      await ctl().turnOff();
      expect(held(), isNull); // nobody watches the drift any more
    },
  );

  test('drifting: a pin and a check-in go where you stand', () async {
    await ctl().turnOn();
    final spot = fx().heldAt(fx());
    gps.emit(spot);
    await settle();
    await ctl().idle();
    final pin = await c.read(pinFixProvider)();
    expect(pin, isA<FixOk>());
    expect(((pin as FixOk).lat, pin.lon), (spot.lat, spot.lon));
    final point = await c.read(checkinFixProvider)();
    expect(point, Fix(at: now, lat: spot.lat, lon: spot.lon, acc: spot.acc));
  });

  void issues(Future<String> Function() f) =>
      when(() => ingest.newToken()).thenAnswer((_) => f());
  void signedInAs(String? token) =>
      when(() => c.read(authRepositoryProvider).getAccessToken())
          .thenAnswer((_) async => token);

  test('no token -> turnOn asks the server for one and keeps it', () async {
    store.saved = null;
    issues(() async => 'fresh');
    await ctl().turnOn();
    await ctl().idle();
    expect(store.saved, (token: 'fresh', sub: 'sub-1'));
    expect(st().problem, TrackerProblem.none);
    await emit(1);
    verify(() => ingest.send('fresh', any(), any())).called(1);
  });

  test(
    'no token while offline -> noToken, queued, asked again after the backoff',
    () async {
      store.saved = null;
      issues(() async => throw const NetworkError());
      await ctl().turnOn();
      await emit(3);
      expect(st().problem, TrackerProblem.noToken);
      expect(st().queued, 3);
      verify(() => ingest.newToken())
          .called(1); // the backoff holds the next fixes back
      verifyNever(() => ingest.send(any(), any(), any()));
      issues(() async => 'fresh');
      now = now.add(const Duration(minutes: 2));
      await emit(1);
      expect(st().problem, TrackerProblem.none);
      verify(() => ingest.send('fresh', any(that: hasLength(4)), any()))
          .called(1);
    },
  );

  test('no token, signed out -> noToken, nothing asked', () async {
    store
      ..saved = null
      ..owned = 'sub-1'
      ..on = true;
    signedInAs(null);
    await ctl().resume();
    await emit(2);
    expect(st().problem, TrackerProblem.noToken);
    verifyNever(() => ingest.newToken());
  });

  test('someone else signed in -> no token is asked for them', () async {
    store
      ..saved = null
      ..owned = 'sub-1'
      ..on = true;
    signedInAs(jwt('sub-2'));
    await ctl().resume();
    await emit(1);
    expect(st().problem, TrackerProblem.noToken);
    verifyNever(() => ingest.newToken());
  });

  test('403 -> noAccount, not asked again until Gửi ngay', () async {
    store.saved = null;
    issues(() async => throw const AccountMissing());
    await ctl().turnOn();
    await emit(3);
    expect(st().problem, TrackerProblem.noAccount);
    verify(() => ingest.newToken()).called(1);
    await ctl().sendNow();
    verify(() => ingest.newToken()).called(1);
  });

  test('sign-in 401 -> noToken and the usual signed-out screen', () async {
    store.saved = null;
    issues(() async => throw const AuthExpired());
    c.read(authControllerProvider.notifier).state = AuthPhase.signedIn;
    await ctl().turnOn();
    await ctl().idle();
    expect(st().problem, TrackerProblem.noToken);
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
  });

  test('ingest 401 -> a new token once, and the batch goes out', () async {
    var n = 0;
    when(() => ingest.send(any(), any(), any())).thenAnswer(
      (_) async => n++ == 0 ? IngestResult.unauthorized : IngestResult.ok,
    );
    issues(() async => 'new');
    await ctl().turnOn();
    await emit(1);
    verify(() => ingest.send('tok', any(), any())).called(1);
    verify(() => ingest.send('new', any(that: hasLength(1)), any())).called(1);
    expect(store.saved, (token: 'new', sub: 'sub-1'));
    expect(st().problem, TrackerProblem.none);
    expect(st().queued, 0);
  });

  test(
    'a fresh token refused too -> badToken, asked again after the backoff',
    () async {
      answer(IngestResult.unauthorized);
      issues(() async => 'new');
      await ctl().turnOn();
      await emit(1);
      expect(st().problem, TrackerProblem.badToken);
      verify(() => ingest.newToken()).called(1);
      await emit(5);
      verifyNever(() => ingest.newToken());
      answer(IngestResult.ok);
      now = now.add(const Duration(minutes: 2));
      await emit(1);
      verify(() => ingest.newToken()).called(1);
      expect(st().problem, TrackerProblem.none);
      expect(st().queued, 0);
    },
  );

  test('400 -> that batch is rejected, the rest is still sent', () async {
    for (var i = 0; i < 600; i++) {
      await queue.append(fx());
    }
    var calls = 0;
    when(() => ingest.send(any(), any(), any())).thenAnswer(
      (_) async => calls++ == 0 ? IngestResult.rejected : IngestResult.ok,
    );
    await ctl().resume();
    await ctl().sendNow();
    expect(calls, 2);
    expect(st().rejected, 500);
    expect(st().queued, 0);
  });

  test('retry -> backoff: no send for 1 min, then send', () async {
    answer(IngestResult.retry);
    await ctl().turnOn();
    await emit(1);
    verify(() => ingest.send(any(), any(), any())).called(1);
    now = now.add(const Duration(seconds: 30));
    await emit(60);
    verifyNever(() => ingest.send(any(), any(), any()));
    now = now.add(const Duration(seconds: 31));
    answer(IngestResult.ok);
    await emit(1);
    verify(() => ingest.send(any(), any(), any())).called(1);
    expect(st().queued, 0);
  });

  test('no overlapping uploads, every fix sent exactly once', () async {
    final hold = Completer<IngestResult>();
    final sent = <Fix>[];
    when(() => ingest.send(any(), any(), any())).thenAnswer((i) {
      sent.addAll(i.positionalArguments[1] as List<Fix>);
      return sent.length <= 2 ? hold.future : Future.value(IngestResult.ok);
    });
    await ctl().turnOn();
    await emit(61, waitUploads: false);
    // One upload is in flight; the other fixes only queue.
    verify(() => ingest.send(any(), any(), any())).called(1);
    expect(st().queued, 61);
    hold.complete(IngestResult.ok);
    await ctl().idle();
    expect(sent.toSet().length, 61);
    expect(sent.length, 61);
    expect(st().queued, 0);
  });

  test('sendNow ignores the backoff window', () async {
    answer(IngestResult.retry);
    await ctl().turnOn();
    await emit(1);
    answer(IngestResult.ok);
    await ctl().sendNow();
    expect(st().queued, 0);
  });

  test('resume: flag on + always -> listening; after turnOff -> not', () async {
    store.on = true;
    await ctl().resume();
    expect(gps.listening, isTrue);
    expect(st().on, isTrue);
    await ctl().turnOff();
    expect(gps.listening, isFalse);
    expect(store.on, isFalse);
    await ctl().resume();
    expect(gps.listening, isFalse);
  });

  test('resume with flag on but access lost -> needAlways', () async {
    store.on = true;
    gps.granted = LocationAccess.whileInUse;
    await ctl().resume();
    expect(gps.listening, isFalse);
    expect(st().problem, TrackerProblem.needAlways);
  });

  group('live with "While using the app"', () {
    setUp(
      () => gps
        ..granted = LocationAccess.denied
        ..afterRequest = LocationAccess.whileInUse,
    );

    test('live runs, and "Always" is not asked for', () async {
      await ctl().setLive(on: true);
      expect(gps.lastAlways, isFalse);
      expect(gps.listening, isTrue);
      expect(st().on, isTrue);
      expect(st().problem, TrackerProblem.none);
    });

    test('refused altogether: says location, not "Always"', () async {
      gps.afterRequest = LocationAccess.denied;
      await ctl().setLive(on: true);
      expect(st().live, isFalse);
      expect(st().problem, TrackerProblem.needLocation);
    });

    test('recording or a trip on top is refused, live goes on; the status says '
        'it for a minute', () async {
      await ctl().setLive(on: true);
      await ctl().setRecord(on: true);
      expect(gps.lastAlways, isTrue);
      expect(st().record, isFalse);
      expect(st().problem, TrackerProblem.needAlways);
      await ctl().startTrip(TripPreset.h1);
      expect(st().onTrip, isFalse);
      expect(st().on, isTrue);
      expect(gps.listens, 1);
      await ctl().recover(); // back from the permission box
      expect(st().problem, TrackerProblem.needAlways);
      now = now.add(const Duration(minutes: 1));
      await ctl().recover();
      expect(st().problem, TrackerProblem.none);
      expect(st().live, isTrue);
    });

    test(
      '"Always" allowed after a refusal: recording starts, no red',
      () async {
        await ctl().setLive(on: true);
        await ctl().setRecord(on: true);
        gps.afterRequest = LocationAccess.always;
        await ctl().setRecord(on: true);
        expect(st().record, isTrue);
        expect(st().problem, TrackerProblem.none);
      },
    );

    test('after a reboot nothing starts off the screen; opening the app '
        'does', () async {
      gps.granted = LocationAccess.whileInUse;
      store
        ..on = true
        ..liveSaved = true
        ..recordSaved = false;
      shown = false;
      await ctl().resume();
      expect(gps.listens, 0);
      shown = true;
      await ctl().recover();
      expect(gps.listens, 1);
      expect(st().on, isTrue);
      expect(st().problem, TrackerProblem.none);
    });

    test('location off and on again off the screen: live comes back', () async {
      await ctl().setLive(on: true);
      gps.emit(fx());
      await settle();
      shown = false;
      gps
        ..serviceOn = false
        ..fail();
      await settle();
      expect(st().problem, TrackerProblem.locationOff);
      gps.serviceOn = true;
      await ctl().recover();
      expect(gps.listens, 1); // the kept stream
      expect(st().on, isTrue);
    });
  });

  test('review: access lost, then both switches off: no red chip, the tile is told GPS is off', () async {
    store.on = true;
    gps.granted = LocationAccess.whileInUse;
    await ctl().resume();
    await ctl().setLive(on: false); // record still on: GPS still needs "Always"
    expect(gps.listening, isFalse);
    expect(st().problem, TrackerProblem.needAlways);
    await ctl().setRecord(on: false);
    expect(st().problem, TrackerProblem.none);
    expect(store.on, isFalse);
  });

  test('live only, no ingest token: one is asked for, none uploaded', () async {
    store.saved = null;
    issues(() async => 'fresh');
    await ctl().resume();
    await ctl().setLive(on: true);
    await emit(2);
    now = now.add(const Duration(minutes: 5));
    await emit(1);
    await ctl().idle();
    expect(st().problem, TrackerProblem.none);
    verify(() => ingest.newToken()).called(1);
    expect(store.saved, (token: 'fresh', sub: 'sub-1'));
    verifyNever(() => ingest.send(any(), any(), any()));
  });

  test('review: live on redraws the tile (trip channel synced)', () async {
    await ctl().resume();
    trip.synced.clear();
    await ctl().setLive(on: true);
    expect(trip.synced, isNotEmpty);
  });

  test(
    'review: after a GPS error, turning a switch on starts GPS again',
    () async {
      await ctl().resume();
      await ctl().setRecord(on: true);
      gps.ctl.addError(StateError('location off'));
      await settle();
      expect(st().on, isFalse);
      await ctl().setLive(on: true);
      expect(gps.listens, 2);
      expect(st().on, isTrue);
      expect(st().problem, TrackerProblem.none);
    },
  );

  group('GPS stops: the status names what is really missing', () {
    test('location is off, "Always" allowed', () async {
      gps.serviceOn = false;
      await ctl().resume();
      await ctl().startTrip(TripPreset.h1);
      gps.fail();
      await settle();
      expect(st().problem, TrackerProblem.locationOff);
      expect(st().on, isFalse);
      expect(st().onTrip, isTrue);
      expect(gps.listening, isFalse); // never ran: nothing to keep
    });

    test('the permission is gone, whatever the switch says', () async {
      await ctl().turnOn();
      gps
        ..granted = LocationAccess.whileInUse
        ..serviceOn = false
        ..fail();
      await settle();
      expect(st().problem, TrackerProblem.needAlways);
    });

    test(
      'allowed and on, stopped all the same: tried again each time',
      () async {
        await ctl().turnOn();
        gps.fail();
        await settle();
        expect(st().problem, TrackerProblem.gpsFailed);
        expect(gps.listening, isFalse);
        await ctl().recover();
        expect(gps.listens, 2);
        expect(st().problem, TrackerProblem.none);
        expect(st().on, isTrue);
      },
    );

    test('the switch goes off after the permission came back: the status '
        'follows', () async {
      store.on = true;
      gps.granted = LocationAccess.whileInUse;
      await ctl().resume();
      expect(st().problem, TrackerProblem.needAlways);
      gps
        ..granted = LocationAccess.always
        ..serviceOn = false;
      await ctl().recover();
      expect(st().problem, TrackerProblem.locationOff);
      gps.serviceOn = true;
      await ctl().recover();
      expect(st().problem, TrackerProblem.none);
      expect(gps.listening, isTrue);
    });

    test('refused while the start still waits: not shown as running', () async {
      gps.serviceOn = false;
      await ctl().resume();
      wake.onStart = () async {
        gps.fail();
        await settle();
      };
      await ctl().setLive(on: true);
      expect(st().on, isFalse);
      expect(st().problem, TrackerProblem.locationOff);
    });

    test(
      'switched off, then everything turned off: no red line stays',
      () async {
        gps.serviceOn = false;
        await ctl().turnOn();
        gps.fail();
        await settle();
        await ctl().turnOff();
        expect(st().problem, TrackerProblem.none);
        expect(gps.listening, isFalse);
      },
    );
  });

  group('location off while the app is off the screen', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    /// Running with a fix, then location goes off.
    Future<void> off() async {
      await ctl().turnOn();
      await emit(1);
      shown = false;
      gps
        ..serviceOn = false
        ..fail();
      await settle();
      expect(st().problem, TrackerProblem.locationOff);
      // Kept: with it the foreground service, which Android would not let the app start again from there.
      expect(gps.listening, isTrue);
      expect(gps.listens, 1);
    }

    test(
      'back on: goes on with the same stream; opened: starts afresh',
      () async {
        await off();
        await ctl().recover();
        expect(st().on, isFalse); // still off
        gps.serviceOn = true;
        await ctl().recover();
        expect(st().on, isTrue);
        expect(st().problem, TrackerProblem.none);
        expect(gps.listens, 1);
        await ctl().recover(); // the next minute: nothing to do
        expect(gps.listens, 1);
        shown = true;
        await ctl().recover();
        expect(gps.listens, 2);
        expect(gps.listening, isTrue);
        await ctl().recover();
        expect(gps.listens, 2);
      },
    );

    test('a fix comes before the minute is up: back at once', () async {
      await off();
      gps.serviceOn = true;
      await emit(1);
      expect(st().on, isTrue);
      expect(st().problem, TrackerProblem.none);
      expect(await queue.count(), 1); // kept; the first one is sent
    });

    test('opened before location is on, then switched on there', () async {
      await off();
      shown = true;
      await ctl().recover();
      expect(st().problem, TrackerProblem.locationOff);
      gps.serviceOn = true;
      await ctl().recover();
      expect(gps.listens, 2);
      expect(st().on, isTrue);
    });
  });

  test('review: off and on at the same moment: GPS ends up running', () async {
    await ctl().resume();
    await ctl().setRecord(on: true);
    final off = ctl().setRecord(on: false);
    final on = ctl().setLive(on: true);
    await off;
    await on;
    await settle();
    expect(gps.listening, isTrue);
    expect(st().on, isTrue);
    expect(store.on, isTrue);
  });

  test('forget tries one last upload, then clears queue and token', () async {
    answer(IngestResult.retry);
    await ctl().turnOn();
    await emit(3);
    await ctl().forget();
    expect(gps.listening, isFalse);
    expect(await queue.count(), 0);
    expect(store.saved, isNull);
    expect(store.forgets, 1);
    expect(st().on, isFalse);
  });

  test('forget(upload: false): nothing more is sent, no token asked', () async {
    answer(IngestResult.retry);
    await ctl().turnOn();
    await emit(3);
    clearInteractions(ingest);
    await ctl().forget(upload: false);
    verifyNever(() => ingest.send(any(), any(), any()));
    verifyNever(() => ingest.newToken());
    expect(gps.listening, isFalse);
    expect(await queue.count(), 0);
    expect(store.saved, isNull);
  });

  test('the account moved to another phone: the upload ends quietly, no second '
      'token, and leaving from inside it does not hang', () async {
    answer(IngestResult.unauthorized);
    Future<void>? left;
    when(() => ingest.newToken()).thenAnswer((_) async {
      left ??= ctl().forget(upload: false); // as the API client's callback does
      throw const OtherPhone();
    });
    await ctl().turnOn();
    gps.emit(fx());
    await settle();
    await ctl().idle();
    await left!.timeout(const Duration(seconds: 5));
    verify(() => ingest.newToken()).called(1);
    verify(() => ingest.send(any(), any(), any())).called(1);
    expect(st().problem, TrackerProblem.none);
    expect(await queue.count(), 0);
  });

  test('each fix goes to the widget after it is in the queue', () async {
    final counts = <Future<int>>[];
    trail.onFixHook = (_) => counts.add(queue.count());
    await ctl().turnOn();
    await emit(2);
    // Never 0: the fix is queued first. 1 and 1: the first fix goes up at once, the second waits for its minute.
    expect(await Future.wait(counts), [1, 1]);
  });

  test('turnOn starts the widget and turnOff stops it', () async {
    await ctl().turnOn();
    expect(trail.starts, 1);
    await ctl().turnOff();
    expect(trail.stops, 1);
  });

  test('resume refreshes the widget even with tracking off', () async {
    await ctl().resume();
    expect(trail.refreshes, 1);
    expect(trail.starts, 0);
  });

  test('forget clears the widget before its upload wait', () async {
    await ctl().turnOn();
    await emit(3);
    final sending = Completer<IngestResult>();
    when(() => ingest.send(any(), any(), any()))
        .thenAnswer((_) => sending.future);
    final done = ctl().forget();
    await settle();
    expect(trail.clears, 1);
    expect(
      await queue.count(),
      2,
    ); // the first fix went up at once; the last upload is still pending
    sending.complete(IngestResult.ok);
    await done;
  });

  test(
    'a widget that throws on onFix does not stop the fix being queued',
    () async {
      trail.throwOnFix = true;
      await ctl().turnOn();
      await emit(2);
      expect(await queue.count(), 1); // the first went up at once
      await ctl().sendNow();
      expect(await queue.count(), 0); // and uploads still work
    },
  );

  test('significant-change monitoring follows the switch', () async {
    await ctl().turnOn();
    expect(wake.starts, 1);
    await ctl().turnOff();
    expect(wake.stops, 1);
    store
      ..on = true
      ..recordSaved = true; // left recording
    await ctl().resume();
    expect(wake.starts, 2); // iOS wants it restarted after a relaunch
    await ctl().forget();
    expect(wake.stops, 2);
  });

  test('a wake re-subscribes to GPS while on (iOS paused it)', () async {
    await ctl().turnOn();
    expect(gps.listens, 1);
    wake.fire();
    await settle();
    expect(gps.listens, 2);
    expect(gps.listening, isTrue);
    await ctl().turnOff();
    wake.fire();
    await settle();
    expect(gps.listens, 2);
  });

  test('forget waits for a running upload, then sends the rest', () async {
    final hold = Completer<IngestResult>();
    var calls = 0;
    when(() => ingest.send(any(), any(), any())).thenAnswer((_) {
      calls++;
      return calls == 1 ? hold.future : Future.value(IngestResult.ok);
    });
    await ctl().turnOn();
    await emit(
      4,
      waitUploads: false,
    ); // 1st fix in flight, 3 more queue behind it
    final gone = ctl().forget();
    hold.complete(IngestResult.ok);
    await gone;
    expect(calls, 2);
    expect(store.saved, isNull);
  });

  test('a fix still being written does not survive forget', () async {
    store.saved = null;
    await ctl().turnOn();
    gps.emit(fx()); // not awaited: forget races the append
    await ctl().forget();
    await settle();
    expect(await queue.count(), 0);
  });

  test('turnOn remembers whose tracking this is', () async {
    store.saved = null;
    await ctl().turnOn();
    expect(await store.owner(), 'sub-1');
  });

  test(
    'the location indicator restarts GPS with it and is remembered',
    () async {
      await ctl().turnOn();
      expect(gps.lastIndicator, isFalse);
      await ctl().setIndicator(on: true);
      expect(gps.listens, 2);
      expect(gps.lastIndicator, isTrue);
      expect(gps.listening, isTrue);
      expect(store.indicatorOn, isTrue);
      expect(st().indicator, isTrue);
    },
  );

  test(
    'live keeps the iPhone GPS on when still; switching it restarts GPS',
    () async {
      await ctl().setRecord(on: true);
      expect(gps.lastKeepWhenStill, isFalse);
      await ctl().setLive(on: true);
      expect(gps.listens, 2);
      expect(gps.lastKeepWhenStill, isTrue);
      await ctl().setLive(on: false);
      expect(gps.listens, 3);
      expect(gps.lastKeepWhenStill, isFalse);
      expect(gps.listening, isTrue);
      await ctl().setRecord(on: true); // nothing changed: no restart
      expect(gps.listens, 3);
    },
  );

  test('more accurate: off at first; on asks once and restarts GPS', () async {
    await ctl().turnOn();
    expect(gps.lastPrecise, isFalse);
    expect(sense.asked, 0);
    await ctl().setPrecise(on: true);
    expect(sense.asked, 1);
    expect(gps.listens, 2);
    expect(gps.lastPrecise, isTrue);
    expect(gps.listening, isTrue);
    expect([store.preciseOn, st().precise], [true, true]);
    await ctl().setPrecise(on: false);
    expect(sense.asked, 1);
    expect(gps.lastPrecise, isFalse);
    expect([store.preciseOn, st().precise], [false, false]);
  });

  test('more accurate, refused: stays off and says so', () async {
    sense.allow = false;
    await ctl().turnOn();
    await ctl().setPrecise(on: true);
    expect(gps.listens, 1);
    expect([store.preciseOn, st().precise], [false, false]);
    expect(st().preciseRefused, isTrue);
    sense.allow = true;
    await ctl().setPrecise(on: true);
    expect([st().precise, st().preciseRefused], [true, false]);
  });

  test('more accurate while GPS is off: saved, and used at resume', () async {
    await ctl().setPrecise(on: true);
    expect(gps.listens, 0);
    store.on = true;
    await ctl().resume();
    expect(gps.lastPrecise, isTrue);
    expect(st().precise, isTrue);
  });

  test('more accurate is a phone setting: signing out keeps it', () async {
    await ctl().setPrecise(on: true);
    await ctl().forget(upload: false);
    expect([store.preciseOn, st().precise], [true, true]);
  });

  test('indicator while off: saved, GPS not started', () async {
    await ctl().setIndicator(on: true);
    expect(gps.listens, 0);
    expect(store.indicatorOn, isTrue);
  });

  test('resume uses the saved indicator setting', () async {
    store
      ..on = true
      ..indicatorOn = true;
    await ctl().resume();
    expect(gps.lastIndicator, isTrue);
    expect(st().indicator, isTrue);
  });

  test('still: what waits goes after 5 min, not 1', () async {
    await ctl().turnOn();
    await emit(1); // first upload: lastOk = now
    await emit(3); // same spot: standing still
    verify(() => ingest.send(any(), any(), any())).called(1);
    now = now.add(const Duration(minutes: 2));
    await emit(1);
    verifyNever(() => ingest.send(any(), any(), any()));
    now = now.add(const Duration(minutes: 3));
    await emit(1);
    verify(() => ingest.send(any(), any(that: hasLength(5)), any())).called(1);
  });

  test('moving: what waits goes after 1 min', () async {
    await ctl().turnOn();
    await emit(1);
    verify(() => ingest.send(any(), any(), any())).called(1);
    gps.emit(fx(north: 20)); // moved 20 m
    await settle();
    await ctl().idle();
    now = now.add(const Duration(seconds: 61));
    gps.emit(fx(north: 40));
    await settle();
    await ctl().idle();
    verify(() => ingest.send(any(), any(that: hasLength(2)), any())).called(1);
  });

  test('plugged in: what waits goes at once', () async {
    await ctl().turnOn();
    await emit(1);
    await emit(2);
    clearInteractions(ingest);
    power.add(true);
    await settle();
    await ctl().idle();
    verify(() => ingest.send(any(), any(that: hasLength(2)), any())).called(1);
  });

  test('flush: sends what waits, but not inside a backoff', () async {
    await ctl().turnOn();
    await emit(1);
    await emit(2);
    clearInteractions(ingest);
    await ctl().flush();
    verify(() => ingest.send(any(), any(that: hasLength(2)), any())).called(1);
    answer(IngestResult.retry);
    await emit(1);
    await ctl()
        .flush(); // the first try failed: nothing more until the backoff is up
    await ctl().flush();
    verify(() => ingest.send(any(), any(), any())).called(1);
  });

  test('flush with nothing queued asks for nothing', () async {
    store.saved = null;
    await ctl().flush();
    verifyNever(() => ingest.newToken());
  });

  test('turning off sends what waits', () async {
    await ctl().turnOn();
    await emit(1);
    await emit(2);
    clearInteractions(ingest);
    await ctl().turnOff();
    // Turning off starts the upload without waiting for it (after reading the queue), so wait for the send itself:
    // a fixed number of event-loop turns was too few on a busy CI runner.
    await untilCalled(() => ingest.send(any(), any(), any()))
        .timeout(const Duration(seconds: 5));
    await ctl().idle();
    verify(() => ingest.send(any(), any(that: hasLength(2)), any())).called(1);
  });

  group('live (MQTT)', () {
    late FakeLink link;
    late Set<String> refused; // ingest tokens /mqtt-pass answers 401 to
    setUp(() {
      link = FakeLink();
      refused = {};
      c.dispose();
      c = ProviderContainer(
        overrides: [
          ...base,
          liveSenderProvider.overrideWithValue(
            LiveSender(
              link,
              store.token,
              (t) async => refused.contains(t)
                  ? throw const TokenRefused()
                  : 'pass-for-$t',
              now: () => now,
            ),
          ),
        ],
      );
    });

    test('recording without live: uploaded, never a word to MQTT', () async {
      await ctl().resume();
      await ctl().setRecord(on: true);
      await emit(1);
      await ctl().sendNow();
      await ctl().idle();
      verify(() => ingest.send(any(), any(), any())).called(greaterThan(0));
      expect(link.connects, isEmpty);
      // Live on and off again: recording does not stop with it.
      await ctl().setLive(on: true);
      await ctl().setLive(on: false);
      expect(st().record, isTrue);
      expect(st().on, isTrue);
      await settle();
      link
        ..connects.clear()
        ..sent.clear();
      await emit(2);
      expect(link.connects, isEmpty);
      expect(link.sent, isEmpty);
    });

    test('live only, no token yet: live connects once it comes', () async {
      store.saved = null;
      issues(() async => 'fresh');
      await ctl().resume();
      await ctl().setLive(on: true);
      await settle();
      expect(link.connects, hasLength(1));
      expect(link.connects.single.password, 'pass-for-fresh');
    });

    test(
      'live only, token refused for the pass: a new one is asked for, once',
      () async {
        refused = {'tok'};
        issues(() async => 'fresh');
        await ctl().resume();
        await ctl().setLive(on: true);
        await settle();
        await ctl().idle();
        verify(() => ingest.newToken()).called(1);
        expect(store.saved, (token: 'fresh', sub: 'sub-1'));
        expect(st().problem, TrackerProblem.none);
        // Connects at once, or at the sender's first retry (2 s) if the token came before that was set.
        await Future<void>.delayed(const Duration(milliseconds: 2100));
        expect(link.connects.last.password, 'pass-for-fresh');
      },
    );

    test('live only, the new token is refused too: asks again only after the backoff', () async {
      refused = {'tok', 'fresh'};
      issues(() async => 'fresh');
      await ctl().resume();
      await ctl().setLive(on: true);
      await Future<void>.delayed(const Duration(milliseconds: 2100));
      await ctl().idle();
      verify(() => ingest.newToken()).called(1);
      expect(st().problem, TrackerProblem.badToken);
      expect(link.connects, isEmpty);
    });

    test(
      'GPS dies: the live position is cleared; location back: both start again',
      () async {
        await ctl().resume();
        await ctl().setLive(on: true);
        await settle();
        await emit(1);
        gps.serviceOn = false;
        gps.ctl.addError(StateError('location off'));
        await Future<void>.delayed(const Duration(milliseconds: 1100));
        expect(link.sent.last.payload, ''); // no old spot sent on as "now"
        expect(link.up, isFalse);
        expect(st().live, isTrue); // the switch stays on
        await ctl().recover();
        expect(gps.listens, 1); // still off: not even tried
        expect(st().problem, TrackerProblem.locationOff);
        gps.serviceOn = true;
        await ctl().recover();
        await settle();
        expect(gps.listens, 2);
        expect(st().on, isTrue);
        expect(st().problem, TrackerProblem.none);
        expect(link.up, isTrue);
        now = now.add(const Duration(seconds: 5));
        await emit(1);
        expect(link.sent.last.payload, isNotEmpty);
      },
    );

    test('recover: nothing on, or GPS running: does nothing', () async {
      await ctl().resume();
      await ctl().recover();
      expect(gps.listens, 0);
      await ctl().setLive(on: true);
      await ctl().recover();
      expect(gps.listens, 1);
    });

    test('recording: each new spot goes live; off: cleared', () async {
      await ctl().turnOn();
      await settle();
      expect(link.connects.single.clientId, startsWith('sub-1/phone-'));
      await emit(1);
      now = now.add(const Duration(seconds: 5));
      gps.emit(fx(north: 20));
      await settle();
      expect(link.sent.map((s) => s.topic), ['live/sub-1', 'live/sub-1']);
      await ctl().turnOff();
      await settle();
      await ctl().idle();
      expect(link.sent.last.payload, '');
    });

    TripView made4(String id, DateTime? until) =>
        TripView(id: id, name: 'x', from: now, until: until, running: true);
    void trips4() => when(
      () => trips.start(
        any(),
        name: any(named: 'name'),
        links: any(named: 'links'),
        at: any(named: 'at'),
        friends: any(named: 'friends'),
      ),
    ).thenAnswer((_) async => made4('t1', now.add(const Duration(hours: 1))));

    test(
      'step 4: live only: positions go live, nothing is queued or uploaded',
      () async {
        await ctl().resume();
        await ctl().setLive(on: true);
        await settle();
        expect(link.connects, hasLength(1));
        await emit(1);
        expect(link.sent.map((s) => s.topic), ['live/sub-1']);
        expect(st().queued, 0);
        verifyNever(() => ingest.send(any(), any(), any()));
        expect(st().on, isTrue);
        expect(st().live, isTrue);
        expect(st().record, isFalse);
      },
    );

    test(
      'step 4: record only: uploads, the live sender never connects',
      () async {
        await ctl().resume();
        await ctl().setRecord(on: true);
        await emit(1);
        expect(link.connects, isEmpty);
        verify(() => ingest.send('tok', any(), any())).called(1);
      },
    );

    test('step 4: live off during a trip: the marker clears, the trip keeps uploading', () async {
      registerFallbackValue(TripPreset.h1);
      trips4();
      await ctl().resume();
      await ctl().setLive(on: true);
      await ctl().startTrip(TripPreset.open);
      await ctl().setLive(on: false);
      await settle();
      await ctl().idle();
      expect(link.sent.last.payload, '');
      await emit(1);
      verify(() => ingest.send('tok', any(), any())).called(greaterThan(0));
      expect(gps.listening, isTrue);
    });

    test('step 4: a trip ends while live is on and record off: GPS keeps running, uploads stop', () async {
      registerFallbackValue(TripPreset.h1);
      trips4();
      await ctl().resume();
      await ctl().setLive(on: true);
      await ctl().startTrip(TripPreset.m15);
      now = now.add(
        const Duration(minutes: 70),
      ); // trips4 ends the trip after an hour
      await emit(1); // past the end: the trip ends
      clearInteractions(ingest);
      await emit(1);
      expect(gps.listening, isTrue);
      expect(st().onTrip, isFalse);
      expect(st().queued, 0);
      verifyNever(() => ingest.send(any(), any(), any()));
    });

    test('step 4: the switches come back as saved after a restart', () async {
      store
        ..on = true
        ..liveSaved = true
        ..recordSaved = false;
      await ctl().resume();
      await settle();
      expect(st().live, isTrue);
      expect(st().record, isFalse);
      expect(link.connects, hasLength(1));
    });

    test(
      'step 4: a phone tracking from before the switches: both on',
      () async {
        store.on =
            true; // findme.enabled from the old app, no live/record saved yet
        await ctl().resume();
        expect(st().live, isTrue);
        expect(st().record, isTrue);
      },
    );

    test('step 4: the tile toggle with live on and no trip starts a trip, live untouched', () async {
      registerFallbackValue(TripPreset.h1);
      trips4();
      await ctl().resume();
      await ctl().setLive(on: true);
      await ctl().toggleTrip();
      expect(st().onTrip, isTrue);
      expect(st().live, isTrue);
    });

    test('a broker that is down never holds up /ingest', () async {
      link.accept = false;
      await ctl().turnOn();
      await emit(1);
      verify(() => ingest.send(any(), any(), any())).called(1);
      expect(link.sent, isEmpty);
    });

    test('sign-out clears the live position too', () async {
      await ctl().turnOn();
      await emit(1);
      await ctl().forget();
      await settle();
      expect(link.sent.last.payload, '');
    });
  });

  test(
    'token unreadable (locked iPhone): fixes wait, no new token asked',
    () async {
      await ctl().turnOn();
      await emit(1);
      clearInteractions(ingest);
      store.locked = true;
      now = now.add(const Duration(minutes: 5));
      await emit(3);
      verifyNever(() => ingest.newToken());
      verifyNever(() => ingest.send(any(), any(), any()));
      expect(st().problem, isNot(TrackerProblem.noToken));
      expect(st().queued, 3);
      store.locked = false;
      await emit(1);
      verify(() => ingest.send('tok', any(that: hasLength(4)), any()))
          .called(1);
    },
  );

  test('resume while locked does not say "no token"', () async {
    store
      ..on = true
      ..locked = true;
    await ctl().resume();
    expect(st().on, isTrue);
    expect(st().problem, TrackerProblem.none);
  });

  group('trip', () {
    TripView made(String id, DateTime? until) =>
        TripView(id: id, name: 'x', from: now, until: until, running: true);
    void serverStarts({String id = 't1'}) => when(
      () => trips.start(
        any(),
        name: any(named: 'name'),
        links: any(named: 'links'),
      ),
    ).thenAnswer((_) async => made(id, now.add(const Duration(hours: 1))));

    setUpAll(() => registerFallbackValue(TripPreset.h1));
    setUp(serverStarts);

    test('start: POST /trips (auto name, last links), then what is queued; '
        "GPS until the answer's end", () async {
      store.links = ['l1'];
      await ctl().resume();
      await queue.append(fx());
      await ctl().startTrip(TripPreset.h1);
      verifyInOrder([
        () => trips.start(TripPreset.h1, name: autoName(now), links: ['l1']),
        () => ingest.send('tok', any(that: hasLength(1)), any()),
      ]);
      final end = now.add(const Duration(hours: 1));
      expect(st().on, isTrue);
      expect(st().onTrip, isTrue);
      expect(store.tripIdSaved, 't1');
      expect(st().tripUntil, end);
      expect(trip.synced.last, end);
      expect(store.preset, TripPreset.h1);
    });

    test('a fix after the end: the trip ends and GPS goes off (the trip '
        'started it)', () async {
      await ctl().resume();
      await ctl().startTrip(TripPreset.m15);
      now = now.add(const Duration(hours: 2));
      await emit(1);
      expect(st().on, isFalse);
      expect(st().onTrip, isFalse);
      expect(gps.listening, isFalse);
      expect(store.until, isNull);
      expect(trip.synced.last, isNull);
    });

    test('a trip counts its distance, keeps it on the phone, and forgets it '
        'at its end', () async {
      await ctl().resume();
      await ctl().setRecord(on: true);
      gps.emit(fx()); // before the trip: not part of it
      await settle();
      expect(st().meter, isNull);
      await ctl().startTrip(TripPreset.open);
      expect(st().meter!.startedAt, now);
      for (final n in [0.0, 20.0, 40.0, 60.0]) {
        gps.emit(fx(north: n));
        await settle();
      }
      await ctl().idle();
      expect(st().meter!.metres, closeTo(60, 1));
      expect(TripMeter.decode(store.meter)!.metres, closeTo(60, 1));
      await ctl().endTrip();
      expect(st().meter, isNull);
      expect(store.meter, isNull);
      gps.emit(fx(north: 90)); // still recording, no trip
      await settle();
      await ctl().idle();
      expect(st().meter, isNull);
    });

    test('the app restarted mid-trip: the numbers go on', () async {
      final from = now.subtract(const Duration(minutes: 30));
      store
        ..on = true
        ..tripIdSaved = 't1'
        ..meter = TripMeter(startedAt: from, metres: 5000).encode();
      when(trips.list).thenAnswer(
        (_) async => [
          TripView(id: 't1', name: 'x', from: from, until: null, running: true),
        ],
      );
      await ctl().resume();
      expect(st().meter!.metres, 5000);
      expect(st().meter!.startedAt, from);
    });

    test('a trip from before the app counted: starts at 0, its clock where '
        'the trip began', () async {
      final from = now.subtract(const Duration(minutes: 30));
      store
        ..on = true
        ..tripIdSaved = 't1';
      when(trips.list).thenAnswer(
        (_) async => [
          TripView(id: 't1', name: 'x', from: from, until: null, running: true),
        ],
      );
      await ctl().resume();
      expect(st().meter!.metres, 0);
      expect(st().meter!.startedAt, from);
    });

    test('a trip started while already recording: its end keeps recording '
        'on', () async {
      await ctl().resume();
      await ctl().turnOn();
      await ctl().startTrip(TripPreset.h1);
      now = now.add(const Duration(hours: 2));
      await emit(1);
      expect(st().onTrip, isFalse);
      expect(st().on, isTrue);
    });

    test(
      'the alarm (expire) ends the trip only once the end has passed',
      () async {
        await ctl().resume();
        await ctl().startTrip(TripPreset.h1);
        trip.fire('expire');
        await settle();
        expect(st().on, isTrue);
        now = now.add(const Duration(hours: 1));
        trip.fire('expire');
        await settle();
        expect(st().on, isFalse);
      },
    );

    test(
      '/ingest says no running trip (ended on the web) -> the trip ends',
      () async {
        await ctl().resume();
        await ctl().startTrip(TripPreset.open);
        answer(IngestResult.tripOver);
        await emit(1);
        expect(st().onTrip, isFalse);
        expect(st().on, isFalse);
        expect(st().queued, 0); // stored all the same
      },
    );

    test('/ingest says no running trip while recording without one: '
        'nothing changes', () async {
      await ctl().resume();
      await ctl().turnOn();
      answer(IngestResult.tripOver);
      await emit(1);
      expect(st().on, isTrue);
    });

    test('offline start: GPS on with the local end; the POST is retried '
        'with the next upload', () async {
      var online = false;
      answer(IngestResult.retry);
      when(
        () => trips.start(
          any(),
          name: any(named: 'name'),
          links: any(named: 'links'),
          at: any(named: 'at'),
          friends: any(named: 'friends'),
        ),
      ).thenAnswer((_) async {
        if (!online) throw const NetworkError();
        return made('t1', now.add(const Duration(hours: 1)));
      });
      await ctl().resume();
      await ctl().startTrip(TripPreset.m15);
      expect(st().on, isTrue);
      expect(store.tripIdSaved, 'pending');
      expect(store.until, now.add(const Duration(minutes: 15)));
      expect(store.pending, isNotNull);
      await emit(1);
      online = true;
      answer(IngestResult.ok);
      await ctl().sendNow();
      expect(st().queued, 0);
      expect(store.pending, isNull);
      expect(store.tripIdSaved, 't1');
      expect(store.until, now.add(const Duration(hours: 1))); // the server's
    });

    test('offline start whose own end passed before the retry: dropped, '
        'never made late', () async {
      when(
        () => trips.start(
          any(),
          name: any(named: 'name'),
          links: any(named: 'links'),
        ),
      ).thenThrow(const NetworkError());
      await ctl().resume();
      await ctl().startTrip(TripPreset.m15);
      serverStarts();
      now = now.add(const Duration(minutes: 20));
      await ctl().syncTrip();
      expect(store.pending, isNull);
      verify(
        () => trips.start(
          any(),
          name: any(named: 'name'),
          links: any(named: 'links'),
        ),
      ).called(
        1,
      ); // the offline try in startTrip only: none once its end has passed
    });

    test(
      'app open: the server has no such running trip -> the trip ends',
      () async {
        await ctl().resume();
        await ctl().startTrip(TripPreset.h1);
        when(trips.list).thenAnswer((_) async => []);
        await ctl().resume();
        expect(st().onTrip, isFalse);
        expect(st().on, isFalse);
        expect(store.until, isNull);
        expect(gps.listening, isFalse);
      },
    );

    test(
      'end: GPS off, PATCH end; offline -> retried before the next upload',
      () async {
        await ctl().resume();
        await ctl().startTrip(TripPreset.h1);
        when(() => trips.end('t1')).thenThrow(const NetworkError());
        await ctl().endTrip();
        expect(st().on, isFalse);
        expect(st().onTrip, isFalse);
        expect(store.pending, contains('"end":"t1"'));
        when(() => trips.end('t1')).thenAnswer((_) async => made('t1', now));
        await ctl().syncTrip();
        verify(() => trips.end('t1')).called(2);
        expect(store.pending, isNull);
      },
    );

    test(
      'tile / widget toggle: starts with the last preset, then ends',
      () async {
        store.preset = TripPreset.m15;
        when(() => trips.end('t1')).thenAnswer((_) async => made('t1', now));
        await ctl().resume();
        trip.fire('toggle');
        await settle();
        await ctl().idle();
        verify(
          () => trips.start(
            TripPreset.m15,
            name: any(named: 'name'),
            links: any(named: 'links'),
          ),
        ).called(1);
        expect(st().on, isTrue);
        trip.fire('toggle');
        await settle();
        await ctl().idle();
        expect(st().on, isFalse);
        verify(() => trips.end('t1')).called(1);
      },
    );

    test(
      'review: the offline retry sends the time the trip was started',
      () async {
        when(
          () => trips.start(
            any(),
            name: any(named: 'name'),
            links: any(named: 'links'),
            at: any(named: 'at'),
            friends: any(named: 'friends'),
          ),
        ).thenThrow(const NetworkError());
        await ctl().resume();
        final started = now;
        await ctl().startTrip(TripPreset.h1);
        serverStarts();
        now = now.add(const Duration(minutes: 10));
        await ctl().syncTrip();
        verify(
          () => trips.start(
            TripPreset.h1,
            name: any(named: 'name'),
            links: any(named: 'links'),
            at: started,
          ),
        ).called(1);
      },
    );

    test('review: an offline end, then an offline start: both are sent, '
        'the end first', () async {
      var online = true;
      when(
        () => trips.start(
          any(),
          name: any(named: 'name'),
          links: any(named: 'links'),
          at: any(named: 'at'),
          friends: any(named: 'friends'),
        ),
      ).thenAnswer((i) async {
        if (!online) throw const NetworkError();
        return made(
          i.namedArguments[#at] == null ? 't1' : 't2',
          now.add(const Duration(hours: 1)),
        );
      });
      when(() => trips.end('t1')).thenAnswer((_) async {
        if (!online) throw const NetworkError();
        return made('t1', now);
      });
      await ctl().resume();
      await ctl().startTrip(TripPreset.open); // t1 on the server
      online = false;
      await ctl().endTrip();
      await ctl().startTrip(TripPreset.h1);
      online = true;
      now = now.add(const Duration(minutes: 1));
      when(trips.list).thenAnswer(
        (_) async => [made('t2', now.add(const Duration(hours: 1)))],
      );
      await ctl().syncTrip();
      verifyInOrder([
        () => trips.end('t1'),
        () => trips.start(
          TripPreset.h1,
          name: any(named: 'name'),
          links: any(named: 'links'),
          at: any(named: 'at', that: isNotNull),
          friends: any(named: 'friends'),
        ),
      ]);
      expect(store.pending, isNull);
      expect(st().tripId, 't2');
    });

    test(
      'review: a pending start the server refuses ends the local trip',
      () async {
        when(
          () => trips.start(
            any(),
            name: any(named: 'name'),
            links: any(named: 'links'),
            at: any(named: 'at'),
            friends: any(named: 'friends'),
          ),
        ).thenThrow(const NetworkError());
        await ctl().resume();
        await ctl().startTrip(TripPreset.open);
        when(
          () => trips.start(
            any(),
            name: any(named: 'name'),
            links: any(named: 'links'),
            at: any(named: 'at'),
            friends: any(named: 'friends'),
          ),
        ).thenThrow(const TripError('running'));
        await ctl().syncTrip();
        expect(st().onTrip, isFalse);
        expect(st().on, isFalse);
        expect(store.pending, isNull);
      },
    );

    test('review: a pending value saved by the old app (plain text) is '
        'cleared and uploads go on', () async {
      store.pending = 'end';
      await ctl().resume();
      await ctl().turnOn();
      await emit(1);
      expect(store.pending, isNull);
      verify(() => ingest.send('tok', any(), any())).called(greaterThan(0));
    });

    test('step 3: a started trip goes to the remembered friends too', () async {
      store.friendIds = ['b'];
      await ctl().resume();
      await ctl().startTrip(TripPreset.h1);
      verify(
        () => trips.start(
          TripPreset.h1,
          name: any(named: 'name'),
          links: any(named: 'links'),
          at: any(named: 'at'),
          friends: ['b'],
        ),
      ).called(1);
    });

    test('review: a remembered friend who is no longer one: the trip starts '
        'without friends and the list is cleared', () async {
      store.friendIds = ['gone'];
      when(
        () => trips.start(
          any(),
          name: any(named: 'name'),
          links: any(named: 'links'),
          at: any(named: 'at'),
          friends: any(named: 'friends'),
        ),
      ).thenAnswer((i) async {
        if ((i.namedArguments[#friends] as List<String>).isNotEmpty) {
          throw const TripError('friends');
        }
        return made('t1', now.add(const Duration(hours: 1)));
      });
      await ctl().resume();
      await ctl().startTrip(TripPreset.h1);
      expect(st().tripId, 't1');
      expect(store.friendIds, isEmpty);
    });

    test(
      'one remembered link has expired: only that one is forgotten',
      () async {
        Share link(String id, Duration left) => Share(
          id: id,
          label: id,
          createdAt: now.toIso8601String(),
          expiresAt: now.add(left).toIso8601String(),
        );
        when(shares.list).thenAnswer(
          (_) async => [
            link('old', const Duration(hours: -1)),
            link('new', const Duration(hours: 5)),
          ],
        );
        store.links = ['old', 'new'];
        final sent = <List<String>>[];
        when(
          () => trips.start(
            any(),
            name: any(named: 'name'),
            links: any(named: 'links'),
          ),
        ).thenAnswer((i) async {
          final ids = i.namedArguments[#links] as List<String>;
          sent.add(ids);
          if (ids.contains('old')) throw const TripError('links');
          return made('t1', now.add(const Duration(hours: 1)));
        });
        await ctl().resume();
        await ctl().startTrip(TripPreset.h1);
        expect(sent, [
          ['old', 'new'],
          ['new'],
        ]);
        expect(store.links, ['new']);
        expect(st().tripId, 't1');
      },
    );

    test('long-press while open: picker counter goes up', () async {
      st(); // built: the channel handler is set
      trip.fire('picker');
      await settle();
      expect(st().picker, 1);
    });
  });

  test('recording without a trip: no end, fixes never stop it', () async {
    await ctl().resume();
    await ctl().turnOn();
    now = now.add(const Duration(days: 2));
    await emit(1);
    expect(st().on, isTrue);
    expect(st().onTrip, isFalse);
  });
}
