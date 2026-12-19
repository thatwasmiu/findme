import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/domain/streak.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

const cfg = AppConfig(
  apiUrl: 'https://checkin.test/v1',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
);

Map<String, dynamic> body(RequestOptions r) =>
    sentBody(r)! as Map<String, dynamic>;

void main() {
  late FakeAdapter adapter;
  CheckinRepository repo() =>
      CheckinRepository(ApiClient(cfg, () async => 't', dio: fakeDio(adapter)));

  test('a check-in says how, where in time and in which language', () async {
    adapter = FakeAdapter(
      (_) => (
        status: 200,
        body: {
          'streak': 2,
          'best': 2,
          'total': 5,
          'today': true,
          'counted': true,
        },
      ),
    );
    final r = await repo().checkIn(CheckinSource.pin);
    expect(r.counted, isTrue);
    expect(r.streak.streak, 2);
    expect(adapter.calls, ['POST https://checkin.test/v1/checkins']);
    final b = body(adapter.requests.single);
    expect(b['source'], 'pin');
    expect(b['lang'], 'vi');
    expect(b['tz'], matches(RegExp(r'^[+-]\d\d:\d\d$')));
  });

  test(
    'settings send the phone and the reminder hour only when asked',
    () async {
      adapter = FakeAdapter((_) => (status: 200, body: {'remindHour': null}));
      final st = await repo().settings(remind: true);
      expect(st.remindHour, isNull);
      expect(body(adapter.requests.last).containsKey('remindHour'), isTrue);
      await repo().settings(token: 'fcm', platform: TargetPlatform.iOS);
      final b = body(adapter.requests.last);
      expect(b.containsKey('remindHour'), isFalse);
      expect(b['device'], {'token': 'fcm', 'platform': 'ios'});
    },
  );

  test('sign-out and delete', () async {
    adapter = FakeAdapter((_) => (status: 204, body: null));
    await repo().dropDevice('fcm');
    await repo().forget();
    expect(adapter.calls, [
      'DELETE https://checkin.test/v1/me/devices',
      'DELETE https://checkin.test/v1/me',
    ]);
  });

  test('a refusal is an HttpError, a lapsed sign-in AuthExpired', () async {
    adapter = FakeAdapter((_) => (status: 429, body: {'error': 'slow down'}));
    await expectLater(
      repo().me(),
      throwsA(isA<HttpError>().having((e) => e.status, 'status', 429)),
    );
    adapter = FakeAdapter((_) => (status: 401, body: null));
    await expectLater(repo().me(), throwsA(isA<AuthExpired>()));
  });

  test('no CHECKIN_URL, no check-ins', () {
    expect(Streak.fromJson(const {}).streak, 0);
    expect(
      AppConfig.fromMap(const {
        'API_URL': 'https://api.test',
        'AUTHORITY': 'a',
        'CLIENT_ID': 'c',
        'WEB_ORIGIN': 'https://w',
        'CHECKIN_URL': '',
      }).checkin,
      isNull,
    );
    expect(
      () => AppConfig.fromMap(const {
        'API_URL': 'https://api.test',
        'AUTHORITY': 'a',
        'CLIENT_ID': 'c',
        'WEB_ORIGIN': 'https://w',
        'CHECKIN_URL': 'http://plain.test',
      }),
      throwsStateError,
    );
  });
}
