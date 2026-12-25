import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/push/data/push_repository.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:findme/features/push/presentation/push_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/push_fakes.dart';

Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUpAll(() => registerFallbackValue(TargetPlatform.android));

  late FakePushService push;
  late MockPushRepo repo;

  setUp(() {
    push = FakePushService();
    repo = MockPushRepo();
    when(() => repo.register(any(), any())).thenAnswer((_) async {});
    when(() => repo.unregister(any())).thenAnswer((_) async {});
  });

  ProviderContainer container({String? token = 't'}) {
    final c = ProviderContainer(
      overrides: [
        ...baseOverrides(
          auth: fakeAuth(token: token),
          push: push,
        ),
        pushRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);
    c.listen(pushControllerProvider, (_, _) {});
    return c;
  }

  test('signed in: asks once, registers the token, again on refresh', () async {
    final c = container();
    c.read(authControllerProvider);
    await settle();
    expect(push.starts, 1);
    verify(() => repo.register('token-1', TargetPlatform.android)).called(1);
    push.refresh.add('token-2');
    await settle();
    verify(() => repo.register('token-2', TargetPlatform.android)).called(1);
  });

  test('signed out or permission denied: nothing is registered', () async {
    container(token: null).read(authControllerProvider);
    await settle();
    expect(push.starts, 0);

    push = FakePushService(granted: false);
    container().read(authControllerProvider);
    await settle();
    expect(push.starts, 1);
    verifyNever(() => repo.register(any(), any()));
  });

  test('a failed register does not break the app', () async {
    when(() => repo.register(any(), any())).thenThrow(const HttpError(500));
    final c = container();
    c.read(authControllerProvider);
    await settle();
    expect(c.read(pushControllerProvider), isNull);
  });

  test('a tap waits for the map, which takes it once', () async {
    final c = container();
    c.read(authControllerProvider);
    await settle();
    push.tapped.add(const PushNote(kind: PushKind.link));
    await settle();
    expect(c.read(pushControllerProvider)?.kind, PushKind.link);
    expect(c.read(pushControllerProvider.notifier).take()?.kind, PushKind.link);
    expect(c.read(pushControllerProvider), isNull);
  });

  test('sign-out leaves the server, then FCM forgets the token', () async {
    final c = container();
    await c.read(pushSignOutProvider)();
    verify(() => repo.unregister('token-1')).called(1);
    expect(push.forgets, 1);
  });

  test('sign-out offline: still forgets, never throws', () async {
    when(() => repo.unregister(any())).thenThrow(const HttpError(503));
    final c = container();
    await c.read(pushSignOutProvider)();
    expect(push.forgets, 1);
  });

  test('sign-out does not hang on a token that never comes', () {
    fakeAsync((async) {
      push.slowToken = Completer<String?>();
      final c = container();
      var done = false;
      unawaited(c.read(pushSignOutProvider)().then((_) => done = true));
      async.elapse(const Duration(seconds: 4));
      expect(done, isTrue);
      expect(push.forgets, 1);
      verifyNever(() => repo.unregister(any()));
    });
  });

  test('sign-out does not hang on FCM dropping its token', () {
    fakeAsync((async) {
      push.slowForget = Completer<void>();
      final c = container();
      var done = false;
      unawaited(c.read(pushSignOutProvider)().then((_) => done = true));
      async.elapse(const Duration(seconds: 6));
      expect(done, isTrue);
    });
  });

  test(
    'a push service that throws never stops the app (push just stays off)',
    () async {
      final c = ProviderContainer(
        overrides: [
          ...baseOverrides(auth: fakeAuth(), push: _BrokenPush()),
          pushRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(c.dispose);
      c.listen(pushControllerProvider, (_, _) {});
      c.read(authControllerProvider);
      await settle();
      expect(c.read(pushControllerProvider), isNull);
      verifyNever(() => repo.register(any(), any()));
    },
  );
}

/// Throws the way the real service did before start: `[core/no-app]`.
class _BrokenPush extends FakePushService {
  @override
  Stream<String> get tokenRefresh => throw StateError('no Firebase app');
}
