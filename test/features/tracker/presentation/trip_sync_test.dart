import 'dart:async';
import 'dart:io';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/data/signup_api.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/point_queue.dart';
import 'package:findme/features/tracker/data/wake_channel.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

/// `/trips` with the server's own rules (travel-heatmap `lambdas/src/trips.ts`): one running trip, else 409
/// `running`; an `at` in the future, over a day old or whose end has passed is 400 `window`.
class _Server extends MockTrips {
  _Server(this.now);

  /// The server's clock.
  final DateTime Function() now;
  bool online = true;

  /// The start gets there, its answer never comes back.
  bool loseAnswer = false;

  /// Holds a start before the server handles it, holds its answer, holds the answer of a list.
  Completer<void>? beforeStart;
  Completer<void>? afterStart;
  Completer<void>? afterList;
  int posts = 0;
  final all = <TripView>[];

  TripView? get running =>
      all.where((t) => t.until == null || now().isBefore(t.until!)).firstOrNull;

  @override
  Future<TripView> start(
    TripPreset p, {
    required String name,
    List<String> links = const [],
    DateTime? at,
    List<String> friends = const [],
  }) async {
    if (!online) throw const NetworkError();
    posts++;
    await beforeStart?.future;
    final from = at ?? now();
    if (from.isAfter(now()) ||
        now().difference(from) > const Duration(days: 1) ||
        tripOver(localEnd(p, from), now())) {
      throw const TripError('window');
    }
    if (running != null) throw const TripError('running');
    final t = TripView(
      id: 't${all.length + 1}',
      name: name,
      from: from,
      until: localEnd(p, from),
      running: true,
    );
    all.add(t);
    await afterStart?.future;
    if (loseAnswer) throw const NetworkError();
    return t;
  }

  @override
  Future<TripView> end(String id) async {
    if (!online) throw const NetworkError();
    final i = all.indexWhere((t) => t.id == id);
    if (i < 0) throw const TripError('not found');
    if (all[i] != running) throw const TripError('end');
    return all[i] = TripView(
      id: id,
      name: all[i].name,
      from: all[i].from,
      until: now(),
      running: false,
    );
  }

  @override
  Future<List<TripView>> list() async {
    if (!online) throw const NetworkError();
    final list = [
      for (final t in all)
        TripView(
          id: t.id,
          name: t.name,
          from: t.from,
          until: t.until,
          running: t == running,
        ),
    ];
    await afterList?.future;
    return list;
  }
}

/// A login that cannot be renewed: no network.
class _Unreachable extends Fake implements IdpApi {
  @override
  Future<Session> renew(String refresh) => throw const NetworkError();
}

class _NoSignup extends Fake implements SignupApi;

/// The system takes its time to say whether location is allowed.
class _Gps extends FakeLocation {
  Completer<void>? answering;
  @override
  Future<LocationAccess> access() async {
    await answering?.future;
    return await super.access();
  }
}

var _s = 0;

Fix _fix() => Fix(
  at: DateTime.utc(2026, 11, 4).add(Duration(seconds: _s++)),
  lat: 10.77,
  lon: 106.7,
  acc: 9,
);

Future<void> _settle() async {
  for (var i = 0; i < 40; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// The phone and the server agree on which trip runs, whatever the network does to the calls in between.
void main() {
  setUpAll(() => registerFallbackValue(<Fix>[]));

  late Directory dir;
  late MemoryTrackerStore store;
  late _Gps gps;
  late MockIngest ingest;
  late DateTime now;
  late _Server server;
  late ProviderContainer c;

  /// Holds the answer of `/ingest`, which says what the server knew when the batch came in.
  Completer<void>? ingestAnswer;
  var sent = 0;

  TrackerController ctl() => c.read(trackerControllerProvider.notifier);
  TrackerState st() => c.read(trackerControllerProvider);

  Future<void> emit(int n) async {
    for (var i = 0; i < n; i++) {
      gps.emit(_fix());
      await _settle();
      await ctl().idle();
    }
  }

  ProviderContainer app({AuthRepository? auth}) {
    final c = ProviderContainer(
      overrides: [
        ...baseOverrides(
          auth: auth ?? fakeAuth(token: jwt('sub-1')),
          trackerStore: store,
          trips: server,
          fakeTracker: false,
        ),
        pointQueueProvider.overrideWith((_) async => PointQueue(dir)),
        locationSourceProvider.overrideWithValue(gps),
        wakeChannelProvider.overrideWithValue(FakeWake()),
        ingestClientProvider.overrideWithValue(ingest),
        trackerClockProvider.overrideWithValue(() => now),
      ],
    )..listen(trackerControllerProvider, (_, _) {});
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    ingestAnswer = null;
    sent = 0;
    dir = Directory.systemTemp.createTempSync('trips');
    addTearDown(() => dir.deleteSync(recursive: true));
    store = MemoryTrackerStore()..saved = (token: 'tok', sub: 'sub-1');
    gps = _Gps();
    now = DateTime.utc(2026, 11, 4, 12);
    server = _Server(() => now);
    ingest = MockIngest();
    when(() => ingest.newToken()).thenAnswer((_) async => 'issued');
    when(() => ingest.send(any(), any(), any())).thenAnswer((_) async {
      sent++;
      if (!server.online) return IngestResult.retry;
      final r = server.running == null
          ? IngestResult.tripOver
          : IngestResult.ok;
      await ingestAnswer?.future;
      return r;
    });
    c = app();
  });

  test('started offline, ended back online: the server does not run it, and '
      'the next trip starts', () async {
    await ctl().resume();
    server.online = false;
    await ctl().startTrip(TripPreset.open);
    await emit(3);
    server.online = true;
    await ctl().endTrip();
    await ctl().idle();
    expect(st().onTrip, isFalse);
    expect(server.running, isNull);
    expect(store.pending, isNull);

    now = now.add(const Duration(hours: 3));
    await ctl().startTrip(TripPreset.h1);
    expect(st().tripId, server.running!.id);
  });

  test('the answer to the start is lost: the phone takes that trip, no second '
      'one', () async {
    await ctl().resume();
    server.loseAnswer = true;
    await ctl().startTrip(TripPreset.h1);
    server.loseAnswer = false;
    now = now.add(const Duration(minutes: 5));
    await ctl().syncTrip();
    expect(server.all, hasLength(1));
    expect(server.running?.id, 't1');
    expect(st().tripId, 't1');
    expect(st().tripUntil, server.running!.until);
    expect(gps.listening, isTrue);
  });

  test('the answer to the start is lost, then the trip ends: the server ends '
      'it too', () async {
    await ctl().resume();
    server.loseAnswer = true;
    await ctl().startTrip(TripPreset.open);
    expect(server.running?.id, 't1');
    await ctl().endTrip();
    await ctl().idle();
    expect(server.running, isNull);
    expect(store.pending, isNull);
  });

  test('ended while the start is still on its way: the server ends it '
      'too', () async {
    await ctl().resume();
    server.beforeStart = Completer();
    final starting = ctl().startTrip(TripPreset.open);
    await _settle();
    final ending = ctl().endTrip();
    await _settle();
    server.beforeStart!.complete();
    await starting;
    await ending;
    await ctl().idle();
    await _settle();
    expect(st().onTrip, isFalse);
    expect(gps.listening, isFalse);
    expect(server.running, isNull);
    expect(store.pending, isNull);
  });

  test('app opened while an upload runs: an offline start is sent '
      'once', () async {
    await ctl().resume();
    server.online = false;
    await ctl().startTrip(TripPreset.h1);
    await emit(2);
    server
      ..online = true
      ..afterStart = Completer();
    final opened = ctl().syncTrip();
    final upload = ctl().sendNow();
    await _settle();
    server.afterStart!.complete();
    await opened;
    await upload;
    await ctl().idle();
    expect(server.posts, 1);
    expect(st().tripId, 't1');
  });

  for (final startFirst in [true, false]) {
    test('an upload from before the trip answers last: the trip goes on '
        '(${startFirst ? 'start' : 'upload'} sent first)', () async {
      await ctl().resume();
      await ctl().setRecord(on: true);
      await emit(1);
      server.beforeStart = Completer();
      ingestAnswer = Completer();
      Future<void>? starting;
      if (startFirst) {
        starting = ctl().startTrip(TripPreset.h1);
        await _settle();
      }
      final before = sent;
      gps.emit(_fix());
      await _settle();
      await ctl().idle(uploads: false);
      unawaited(ctl().flush());
      for (var i = 0; i < 50 && sent == before; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      if (!startFirst) {
        starting = ctl().startTrip(TripPreset.h1);
        await _settle();
      }
      server.beforeStart!.complete(); // the trip is made
      await _settle();
      ingestAnswer!.complete(); // "no trip runs", from before
      await starting;
      await ctl().idle();
      expect(server.running?.id, 't1');
      expect(st().tripId, 't1');
    });
  }

  test('a trip list from before the next trip answers last: that trip goes '
      'on', () async {
    await ctl().resume();
    await ctl().startTrip(TripPreset.open);
    server.afterList = Completer();
    final opened = ctl().syncTrip();
    await _settle();
    await ctl().endTrip();
    await ctl().startTrip(TripPreset.h1);
    server.afterList!.complete();
    await opened;
    expect(st().tripId, 't2');
    expect(st().tripUntil, now.add(const Duration(hours: 1)));
  });

  test('a trip the phone knows nothing of still runs on the server (signed '
      'out, reinstalled): it ends, the new one starts', () async {
    await server.start(TripPreset.open, name: 'cũ');
    now = now.add(const Duration(days: 2));
    await ctl().resume();
    await ctl().startTrip(TripPreset.h1);
    expect(server.all.first.until, now);
    expect(server.running?.id, 't2');
    expect(st().tripId, 't2');
    expect(st().tripUntil, now.add(const Duration(hours: 1)));
  });

  for (final (what, wait) in [
    ("the phone's clock runs ahead", const Duration(minutes: 1)),
    ('no network for over a day', const Duration(days: 2)),
  ]) {
    test('$what: a trip started offline still reaches the server', () async {
      if (wait < const Duration(hours: 1)) {
        server = _Server(() => now.subtract(const Duration(minutes: 5)));
        c = app();
      }
      await ctl().resume();
      server.online = false;
      await ctl().startTrip(TripPreset.open);
      now = now.add(wait);
      server.online = true;
      await ctl().syncTrip();
      expect(server.running?.id, 't1');
      expect(st().tripId, 't1');
      expect(gps.listening, isTrue);
    });
  }

  test('the server does not answer: GPS runs all the same', () async {
    await ctl().resume();
    server.beforeStart = Completer();
    final starting = ctl().startTrip(TripPreset.h1);
    await _settle();
    expect(st().onTrip, isTrue);
    expect(st().tripUntil, now.add(const Duration(hours: 1)));
    expect(gps.listening, isTrue);
    server.beforeStart!.complete();
    await starting;
  });

  test('offline for so long that the login needs renewing: GPS runs, for this '
      'account', () async {
    store.saved = null;
    c = app(
      auth: AuthRepository(
        _Unreachable(),
        MemorySessions(
          Session(access: jwt('sub-1'), refresh: 'R', expiresAt: 0),
        ),
        _NoSignup(),
      ),
    );
    server.online = false;
    await ctl().resume();
    await ctl().startTrip(TripPreset.h1);
    expect(gps.listening, isTrue);
    expect(await store.owner(), 'sub-1');
  });

  for (final online in [true, false]) {
    test('a second start on a trip changes nothing '
        '(${online ? 'online' : 'offline'})', () async {
      await ctl().resume();
      await ctl().startTrip(TripPreset.open);
      server.online = online;
      await ctl().startTrip(TripPreset.h1);
      expect(st().tripId, 't1');
      expect(st().tripUntil, isNull);
      server.online = true;
      await ctl().syncTrip();
      expect(server.running?.id, 't1');
      expect(st().tripId, 't1');
      expect(server.posts, 1);
    });
  }

  group('sign-out', () {
    test('ends the trip on the server too', () async {
      await ctl().resume();
      await ctl().startTrip(TripPreset.open);
      await ctl().forget();
      expect(server.running, isNull);
    });

    test('while the last upload runs, coming back to the app starts nothing '
        'again', () async {
      await ctl().resume();
      await ctl().setRecord(on: true);
      ingestAnswer = Completer();
      gps.emit(_fix());
      await _settle();
      final leaving = ctl().forget();
      await _settle();
      await ctl().recover();
      expect(gps.listening, isFalse);
      ingestAnswer!.complete();
      await leaving;
      expect(gps.listening, isFalse);
    });

    test('the last upload hears that the trip ended on the web: GPS stays '
        'off', () async {
      await ctl().resume();
      await ctl().setRecord(on: true);
      await ctl().startTrip(TripPreset.open);
      await emit(1);
      await server.end('t1');
      final before = sent;
      gps.emit(_fix()); // waits: one has just been sent
      await _settle();
      await ctl().idle();
      expect(sent, before);
      await ctl().forget();
      await _settle();
      expect(sent, before + 1);
      expect(gps.listening, isFalse);
    });

    test('someone else signed in: a trip waiting to be sent does not become '
        'theirs', () async {
      await ctl().resume();
      server.online = false;
      await ctl().startTrip(TripPreset.open);
      await emit(1);
      server.online = true;
      sent = 0;
      c.dispose();
      c = app(auth: fakeAuth(token: jwt('sub-2')));
      await ctl().resume();
      await ctl().forget();
      expect(server.all, isEmpty);
      expect(sent, 1); // the points still go, with their own token
    });

    test("the iPhone's location indicator stays as chosen", () async {
      await ctl().resume();
      await ctl().setIndicator(on: true);
      await ctl().forget();
      expect(st().indicator, isTrue);
    });
  });

  test('switched off while GPS is still starting: it ends up off', () async {
    await ctl().resume();
    gps.answering = Completer();
    final on = ctl().setRecord(on: true);
    await _settle();
    expect(st().record, isTrue);
    await ctl().setRecord(on: false);
    gps.answering!.complete();
    await on;
    expect(gps.listening, isFalse);
    expect(st().on, isFalse);
  });
}
