import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/google_login.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/push/data/push_repository.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/push_fakes.dart';
import '../../../helpers/tracker_fakes.dart';

/// An account-scoped value: rebuilt (empty) whenever the user leaves the signed-in phase.
final _scoped = NotifierProvider<_Bag, List<String>>(_Bag.new);

class _Bag extends Notifier<List<String>> {
  @override
  List<String> build() {
    ref.watch(signedInProvider);
    return [];
  }
}

/// Google's sign-out never answers.
class _StuckGoogle extends Fake implements GoogleLogin {
  @override
  Future<void> signOut() => Completer<void>().future;
}

Future<void> settle(ProviderContainer c) async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('stored token -> signedIn; none -> signedOut', () async {
    var c = ProviderContainer(overrides: baseOverrides(auth: fakeAuth()));
    expect(c.read(authControllerProvider), AuthPhase.loading);
    await settle(c);
    expect(c.read(authControllerProvider), AuthPhase.signedIn);
    c = ProviderContainer(
      overrides: baseOverrides(auth: fakeAuth(token: null)),
    );
    c.read(authControllerProvider);
    await settle(c);
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
  });

  test(
    'signIn success -> signedIn; failure rethrows and stays signedOut',
    () async {
      final auth = fakeAuth(token: null);
      final c = ProviderContainer(overrides: baseOverrides(auth: auth));
      c.read(authControllerProvider);
      await settle(c);
      when(() => auth.login(any(), any()))
          .thenThrow(const AuthError('NotAuthorizedException'));
      await expectLater(
        c.read(authControllerProvider.notifier).signIn('a', 'b'),
        throwsA(isA<AuthError>()),
      );
      expect(c.read(authControllerProvider), AuthPhase.signedOut);
      when(() => auth.login(any(), any())).thenAnswer((_) async {});
      await c.read(authControllerProvider.notifier).signIn('a', 'b');
      expect(c.read(authControllerProvider), AuthPhase.signedIn);
    },
  );

  test('sign out wipes account state', () async {
    final auth = fakeAuth();
    final c = ProviderContainer(overrides: baseOverrides(auth: auth));
    c.listen(_scoped, (_, _) {});
    c.read(authControllerProvider);
    await settle(c);
    c.read(_scoped.notifier).state = ['friend data'];
    await c.read(authControllerProvider.notifier).signOut();
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
    expect(c.read(_scoped), isEmpty);
    verify(auth.logout).called(1);
  });

  test('expired and noAccount move the phase and also wipe', () async {
    final c = ProviderContainer(overrides: baseOverrides(auth: fakeAuth()));
    c.listen(_scoped, (_, _) {});
    c.read(authControllerProvider);
    await settle(c);
    c.read(_scoped.notifier).state = ['x'];
    c.read(authControllerProvider.notifier).noAccount();
    expect(c.read(authControllerProvider), AuthPhase.noAccount);
    expect(c.read(_scoped), isEmpty);
    c.read(authControllerProvider.notifier).expired();
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
  });

  test('cold start offline with a stored session: stay signed in', () async {
    final auth = fakeAuth();
    when(auth.getAccessToken).thenThrow(const NetworkError());
    final c = ProviderContainer(overrides: baseOverrides(auth: auth));
    c.read(authControllerProvider);
    await settle(c);
    expect(c.read(authControllerProvider), AuthPhase.signedIn);
  });

  test(
    "leaving the account forgets this phone's map start and shown friends",
    () async {
      for (final leave in [
        (AuthController c) => c.signOut(),
        (AuthController c) async => c.expired(),
      ]) {
        final prefs = MemoryPrefs()
          ..start = (1, 2)
          ..shown = ['b'];
        final c = ProviderContainer(
          overrides: baseOverrides(auth: fakeAuth(), prefs: prefs),
        );
        c.read(authControllerProvider);
        await settle(c);
        await leave(c.read(authControllerProvider.notifier));
        await settle(c);
        expect(prefs.start, isNull);
        expect(prefs.shown, isEmpty);
      }
    },
  );

  test('the fly-to target is dropped on sign out', () async {
    final c = ProviderContainer(overrides: baseOverrides(auth: fakeAuth()));
    c.listen(flyToProvider, (_, _) {});
    c.read(authControllerProvider);
    await settle(c);
    c.read(flyToProvider.notifier).go(1, 2);
    await c.read(authControllerProvider.notifier).signOut();
    expect(c.read(flyToProvider), isNull);
  });

  test('signOut leaves push while the session still works', () async {
    final auth = fakeAuth();
    final repo = MockPushRepo();
    final order = <String>[];
    when(() => repo.unregister(any()))
        .thenAnswer((_) async => order.add('push'));
    when(auth.logout).thenAnswer((_) async => order.add('logout'));
    final push = FakePushService();
    final c = ProviderContainer(
      overrides: [
        ...baseOverrides(auth: auth, push: push),
        pushRepositoryProvider.overrideWithValue(repo),
      ],
    );
    c.read(authControllerProvider);
    await settle(c);
    await c.read(authControllerProvider.notifier).signOut();
    expect(order, ['push', 'logout']);
    expect(push.forgets, 1);
  });

  group('the next sign-in waits for the sign-out, but', () {
    late MemoryPrefs prefs;
    setUp(() => prefs = MemoryPrefs());

    ProviderContainer app(MockAuth auth) {
      when(() => auth.login(any(), any())).thenAnswer((_) async {});
      final c = ProviderContainer(
        overrides: [
          ...baseOverrides(auth: auth, prefs: prefs),
          googleLoginProvider.overrideWithValue(_StuckGoogle()),
        ],
      );
      addTearDown(c.dispose);
      return c..read(authControllerProvider);
    }

    void signsIn(ProviderContainer c, FakeAsync async) {
      async.flushMicrotasks();
      final auth = c.read(authControllerProvider.notifier);
      auth.signOut().ignore();
      Object? error;
      unawaited(
        auth.signIn('b', 'pw').catchError((Object e) {
          error = e;
        }),
      );
      async.elapse(const Duration(seconds: 6));
      expect(error, isNull);
      expect(c.read(authControllerProvider), AuthPhase.signedIn);
      expect(prefs.left, isFalse); // else the next start signs them out
    }

    test(
      'not for ever',
      () => fakeAsync((async) {
        signsIn(app(fakeAuth()), async);
      }),
    );

    test(
      'does not fail with it',
      () => fakeAsync((async) {
        final auth = fakeAuth();
        when(auth.logout).thenAnswer((_) async => throw StateError('broken'));
        signsIn(app(auth), async);
      }),
    );
  });

  group('one phone per account', () {
    Future<(ProviderContainer, AuthController)> start(
      MockAuth auth, {
      FakePhone? phone,
      FakeNotice? notice,
      MemoryPrefs? prefs,
      MemoryTrackerStore? store,
    }) async {
      when(() => auth.login(any(), any())).thenAnswer((_) async {});
      final c = ProviderContainer(
        overrides: baseOverrides(
          auth: auth,
          phone: phone,
          notice: notice,
          prefs: prefs,
          trackerStore: store,
        ),
      );
      addTearDown(c.dispose);
      c.read(authControllerProvider);
      await settle(c);
      return (c, c.read(authControllerProvider.notifier));
    }

    FakeTracker tracker(ProviderContainer c) =>
        c.read(trackerControllerProvider.notifier) as FakeTracker;

    test('on another phone: the switch step, then the code lets this one in; '
        "only then does another account's tracking here end", () async {
      final phone = FakePhone()..other = 'b•••@x.vn';
      final (c, ctl) = await start(
        fakeAuth(token: jwt('sub-2')),
        phone: phone,
        store: MemoryTrackerStore()..owned = 'sub-1',
      );
      await ctl.signIn('a', 'b');
      expect(c.read(authControllerProvider), AuthPhase.otherPhone);
      expect(ctl.codeTo, 'b•••@x.vn');
      expect(c.read(signedInProvider), isFalse);
      expect(tracker(c).forgets, 0);
      phone.fail = const AuthError('code');
      await expectLater(ctl.switchPhone('0'), throwsA(isA<AuthError>()));
      expect(c.read(authControllerProvider), AuthPhase.otherPhone);
      phone.fail = null;
      await ctl.switchPhone('123456');
      expect(c.read(authControllerProvider), AuthPhase.signedIn);
      expect(phone.calls.last, 'confirm:123456');
      expect(tracker(c).forgets, 1);
    });

    test(
      'no answer about the phone: signed out again, the form says why',
      () async {
        final auth = fakeAuth(token: null);
        final (c, ctl) = await start(
          auth,
          phone: FakePhone()..fail = const NetworkError(),
        );
        await expectLater(ctl.signIn('a', 'b'), throwsA(isA<NetworkError>()));
        expect(c.read(authControllerProvider), AuthPhase.signedOut);
        verify(auth.logout).called(1);
      },
    );

    test('a login without a map: noAccount', () async {
      final (c, ctl) = await start(
        fakeAuth(token: null),
        phone: FakePhone()..fail = const AccountMissing(),
      );
      await ctl.signIn('a', 'b');
      expect(c.read(authControllerProvider), AuthPhase.noAccount);
    });

    test('the account moved away: tracking ends without a last upload, signed '
        'out, told once', () async {
      final auth = fakeAuth();
      final notice = FakeNotice();
      final prefs = MemoryPrefs()..shown = ['b'];
      final (c, ctl) = await start(auth, notice: notice, prefs: prefs);
      final first = ctl.otherPhone();
      expect(c.read(authControllerProvider), AuthPhase.signedOut);
      await Future.wait([
        first,
        ctl.otherPhone(),
      ]); // several calls hear it at once
      expect(tracker(c).forgets, 1);
      expect(tracker(c).lastUpload, isFalse);
      expect(prefs.shown, isEmpty);
      expect(ctl.movedAway, isTrue);
      expect(notice.shown, hasLength(1));
      verify(auth.logout).called(1);
      await ctl.signIn('a', 'b');
      expect(ctl.movedAway, isFalse);
    });

    test('closed at the code step: the next start is there again, the code '
        'already sent; done, it is forgotten', () async {
      final prefs = MemoryPrefs();
      final phone = FakePhone()..other = 'b•••@x.vn';
      final (_, first) = await start(
        fakeAuth(token: null),
        phone: phone,
        prefs: prefs,
      );
      await first.signIn('a', 'b');
      await first.sendCode();
      expect(phone.calls, ['claim', 'send']);
      final (c, ctl) = await start(fakeAuth(), phone: phone, prefs: prefs);
      expect(c.read(authControllerProvider), AuthPhase.otherPhone);
      expect(ctl.codeTo, 'b•••@x.vn');
      expect(ctl.codeSent, isTrue);
      await ctl.switchPhone('123456');
      expect(prefs.move, isNull);
      final (after, _) = await start(fakeAuth(), prefs: prefs);
      expect(after.read(authControllerProvider), AuthPhase.signedIn);
    });

    test('a code that was not sent does not count as sent', () async {
      final phone = FakePhone()..other = 'x';
      final (_, ctl) = await start(fakeAuth(token: null), phone: phone);
      await ctl.signIn('a', 'b');
      phone.fail = const NetworkError();
      await expectLater(ctl.sendCode(), throwsA(isA<NetworkError>()));
      expect(ctl.codeSent, isFalse);
    });

    test(
      'while moving the account here, the refusal changes nothing',
      () async {
        final notice = FakeNotice();
        final (c, ctl) = await start(
          fakeAuth(token: null),
          phone: FakePhone()..other = 'x',
          notice: notice,
        );
        await ctl.signIn('a', 'b');
        await ctl.otherPhone();
        expect(c.read(authControllerProvider), AuthPhase.otherPhone);
        expect(notice.shown, isEmpty);
      },
    );
  });

  group('tracking ends only on a deliberate sign-out', () {
    FakeTracker tracker(ProviderContainer c) =>
        c.read(trackerControllerProvider.notifier) as FakeTracker;

    test('signOut forgets the tracker', () async {
      final c = ProviderContainer(overrides: baseOverrides(auth: fakeAuth()));
      c.read(authControllerProvider);
      await settle(c);
      await c.read(authControllerProvider.notifier).signOut();
      expect(tracker(c).forgets, 1);
    });

    test('expired and noAccount do not', () async {
      final c = ProviderContainer(overrides: baseOverrides(auth: fakeAuth()));
      c.read(authControllerProvider);
      await settle(c);
      c.read(authControllerProvider.notifier).noAccount();
      c.read(authControllerProvider.notifier).expired();
      await settle(c);
      expect(tracker(c).forgets, 0);
    });

    test('sign-in as another account forgets a queue with no token', () async {
      final auth = fakeAuth(token: jwt('sub-2'));
      when(() => auth.login(any(), any())).thenAnswer((_) async {});
      final store = MemoryTrackerStore()..owned = 'sub-1';
      final c = ProviderContainer(
        overrides: baseOverrides(auth: auth, trackerStore: store),
      );
      c.read(authControllerProvider);
      await settle(c);
      await c.read(authControllerProvider.notifier).signIn('a', 'b');
      expect(tracker(c).forgets, 1);
    });

    test('signOut still signs out when the tracker fails', () async {
      final auth = fakeAuth();
      final c = ProviderContainer(overrides: baseOverrides(auth: auth));
      c.read(authControllerProvider);
      await settle(c);
      tracker(c).failForget = true;
      await c.read(authControllerProvider.notifier).signOut();
      verify(auth.logout).called(1);
      expect(c.read(authControllerProvider), AuthPhase.signedOut);
    });

    for (final (who, forgets) in [('sub-1', 0), ('sub-2', 1)]) {
      test(
        'sign-in as $who after sub-1 pasted the token: forgets $forgets',
        () async {
          final auth = fakeAuth(token: jwt(who));
          when(() => auth.login(any(), any())).thenAnswer((_) async {});
          final store = MemoryTrackerStore()
            ..saved = (token: 't', sub: 'sub-1');
          final c = ProviderContainer(
            overrides: baseOverrides(auth: auth, trackerStore: store),
          );
          c.read(authControllerProvider);
          await settle(c);
          await c.read(authControllerProvider.notifier).signIn('a', 'b');
          expect(tracker(c).forgets, forgets);
        },
      );
    }
  });
}
