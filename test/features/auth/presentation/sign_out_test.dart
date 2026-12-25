import 'dart:async';
import 'dart:io';

import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/data/signup_api.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/point_queue.dart';
import 'package:findme/features/tracker/data/wake_channel.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_adapter.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/push_fakes.dart';
import '../../../helpers/tracker_fakes.dart';

int _inAnHour() => DateTime.now().millisecondsSinceEpoch + 3600000;

/// Signs in whoever asks: the email is the account's id.
class _Idp implements IdpApi {
  @override
  Future<Session> login(String email, String password) async =>
      Session(access: jwt(email), refresh: 'R-$email', expiresAt: _inAnHour());
  @override
  Future<Session> renew(String refresh) async =>
      Session(access: jwt('a'), refresh: refresh, expiresAt: _inAnHour());
  @override
  Future<void> revoke(String refresh) async {}
  @override
  Future<PasswordInfo> passwordInfo(String access) async =>
      const PasswordInfo(has: true);
  @override
  Future<Session?> changePassword(
    String access,
    PasswordInfo info,
    String current,
    String next,
  ) async => null;
}

Future<void> _settle() async {
  for (var i = 0; i < 40; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Signing out sends the last points and leaves push before the login goes, which takes seconds on a bad network.
/// What the app closed in that gap, or a quick sign-in as someone else, finds: the real login code and the real
/// tracker over a phone storage that outlives the app.
void main() {
  setUpAll(() => registerFallbackValue(<Fix>[]));

  late Directory dir;
  late MemorySessions sessions;
  late MemoryPrefs prefs;
  late MemoryTrackerStore store;
  late MockIngest ingest;
  late FakePushService push;

  /// The last upload's answer: it waits until the test gives one.
  late Completer<IngestResult> answer;

  /// One run of the app: its state is new, the phone's storage is the same.
  ProviderContainer app(FakeLocation gps) {
    final c = ProviderContainer(
      overrides: [
        ...baseOverrides(
          auth: AuthRepository(
            _Idp(),
            sessions,
            SignupApi(
              testConfig,
              dio: fakeDio(FakeAdapter((_) => (status: 200, body: null))),
            ),
          ),
          prefs: prefs,
          trackerStore: store,
          push: push,
          fakeTracker: false,
        ),
        pointQueueProvider.overrideWith((_) async => PointQueue(dir)),
        locationSourceProvider.overrideWithValue(gps),
        wakeChannelProvider.overrideWithValue(FakeWake()),
        ingestClientProvider.overrideWithValue(ingest),
      ],
    )..listen(trackerControllerProvider, (_, _) {});
    addTearDown(c.dispose);
    return c;
  }

  /// "a" is signed in and records; a point waits for the server.
  Future<(ProviderContainer, FakeLocation)> recording() async {
    final gps = FakeLocation();
    final c = app(gps)..read(authControllerProvider);
    await _settle();
    await c.read(trackerControllerProvider.notifier).resume();
    gps.emit(Fix(at: DateTime.now().toUtc(), lat: 10.77, lon: 106.7, acc: 9));
    await _settle();
    await c.read(trackerControllerProvider.notifier).idle(uploads: false);
    expect(c.read(authControllerProvider), AuthPhase.signedIn);
    expect(gps.listening, isTrue);
    return (c, gps);
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('signout');
    sessions = MemorySessions(
      Session(access: jwt('a'), refresh: 'R-a', expiresAt: _inAnHour()),
    );
    prefs = MemoryPrefs();
    store = MemoryTrackerStore()
      ..saved = (token: 'tok', sub: 'a')
      ..on = true
      ..recordSaved = true
      ..liveSaved = false;
    push = FakePushService();
    answer = Completer();
    ingest = MockIngest();
    when(() => ingest.send(any(), any(), any()))
        .thenAnswer((_) => answer.future);
    when(() => ingest.newToken()).thenAnswer((_) async => 'issued');
  });
  tearDown(() async {
    if (!answer.isCompleted) answer.complete(IngestResult.ok);
    await _settle();
    dir.deleteSync(recursive: true);
  });

  test('app closed before the sign-out ended: the next start is signed out, '
      'records nothing, and finishes it', () async {
    final (c, gps) = await recording();
    c.read(authControllerProvider.notifier).signOut().ignore();
    await _settle();
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
    expect(gps.listening, isFalse);
    expect(sessions.s, isNotNull); // the last calls still need it

    // Swiped away here: its last upload never answers. The next start:
    answer = Completer();
    final gps2 = FakeLocation();
    final c2 = app(gps2);
    final phases = <AuthPhase>[];
    c2.listen(
      authControllerProvider,
      (_, p) => phases.add(p),
      fireImmediately: true,
    );
    await c2.read(trackerControllerProvider.notifier).resume();
    await _settle();
    expect(phases, [AuthPhase.loading, AuthPhase.signedOut]);
    expect(gps2.listening, isFalse);

    answer.complete(IngestResult.ok);
    for (var i = 0; i < 200 && prefs.left; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(sessions.s, isNull);
    expect(store.saved, isNull);
    expect(push.forgets, 2); // both runs: no more pushes for that account

    // Finished: the start after that one has nothing left to do.
    app(FakeLocation()).read(authControllerProvider);
    await _settle();
    expect(push.forgets, 2);
  });

  test('signing in as someone else before the sign-out ended: the new login '
      'and their recording stay', () async {
    final (c, _) = await recording();
    final auth = c.read(authControllerProvider.notifier);
    final out = auth.signOut();
    await _settle();
    final signIn = auth.signIn('b', 'pw');
    await _settle();
    answer.complete(IngestResult.ok);
    await out;
    await signIn;
    expect(c.read(authControllerProvider), AuthPhase.signedIn);
    await c.read(trackerControllerProvider.notifier).setRecord(on: true);
    await _settle();
    expect(sessions.s?.refresh, 'R-b');
    expect(await store.owner(), 'b');
    expect(store.on, isTrue);
  });
}
