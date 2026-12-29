import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:findme/core/crash/crash_reports.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/sentry_fake.dart';

void main() {
  setUp(forgetQuiet);

  test('everyday failures stay on the phone', () async {
    final sentry = await FakeSentry.start();
    final o = RequestOptions(path: '/x');
    for (final e in <Object>[
      const NetworkError(),
      const AuthExpired(),
      const OtherPhone(),
      const AccountMissing(),
      TimeoutException('x'),
      const SocketException('x'),
      DioException.connectionError(requestOptions: o, reason: 'x'),
      FirebaseException(
        plugin: 'messaging',
        code: 'unknown',
        message: 'java.io.IOException: SERVICE_NOT_AVAILABLE',
      ),
    ]) {
      reportQuiet('push: register failed', e);
    }
    expect(await sentry.events(), isEmpty);
  });

  test(
    'others go out once a day, with their codes and none of their text',
    () async {
      final sentry = await FakeSentry.start();
      setLabel('tracking', 'on');
      for (var i = 0; i < 3; i++) {
        reportQuiet(
          'push: register failed',
          PlatformException(
            code: 'token_failed',
            message: 'AUTHENTICATION_FAILED for Lan Nguyen, lan@example.com',
            details: 'at 10.762622,106.660172',
          ),
          StackTrace.current,
        );
        reportQuiet(
          'checkin: refresh failed',
          const FormatException('bad', '{"name":"Lan Nguyen"}'),
        );
      }
      final events = await sentry.events();
      expect(events, hasLength(2));
      final push = events.first;
      expect(push['level'], 'warning');
      expect(push['tags'], containsPair('area', 'push'));
      expect(push['tags'], containsPair('tracking', 'on'));
      expect(
        ((push['exception'] as Map)['values'] as List)
            .cast<Map<dynamic, dynamic>>()
            .first['value'],
        'push: register failed: PlatformException token_failed AUTHENTICATION_FAILED',
      );
      for (final secret in ['Lan', 'lan@', '10.762622']) {
        expect(sentry.sent, isNot(contains(secret)), reason: secret);
      }
    },
  );

  test('quietDue: once a day each, and a limit on how many kinds', () {
    final t = DateTime(2026, 12, 25);
    expect(quietDue('a', t), isTrue);
    expect(quietDue('a', t.add(const Duration(hours: 23))), isFalse);
    expect(quietDue('a', t.add(const Duration(hours: 24))), isTrue);
    forgetQuiet();
    final out = [for (var i = 0; i < 30; i++) quietDue('$i', t)];
    expect(out.where((x) => x), hasLength(quietMax));
  });

  test('describe', () {
    expect(describe(const ApiStatus(500, {'error': 'x'})), 'HTTP 500');
    expect(describe(const AuthError('INTERNAL', 'Lan')), 'AuthError INTERNAL');
    expect(describe(const AuthError('chào Lan')), 'AuthError');
    expect(describe(StateError('Lan')), 'StateError');
    expect(describe(const QuietFailure('GPS', 'why')), 'why');
  });

  test(
    'sign-in: a wrong password is no failure of the app, an unknown code is',
    () {
      expect(
        signInExplained(const AuthError('NotAuthorizedException')),
        isTrue,
      );
      expect(signInExplained(const AuthError('X', 'our own words')), isTrue);
      expect(signInExplained(const AuthError('mail')), isFalse);
      expect(
        signInExplained(const AuthError('CONFIGURATION_NOT_FOUND')),
        isFalse,
      );
      expect(signInExplained(PlatformException(code: 'x')), isFalse);
    },
  );
}
