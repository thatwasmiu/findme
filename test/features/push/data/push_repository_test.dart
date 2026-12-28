import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/features/push/data/push_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

const cfg = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
);
const token = 'fcm-token-abcdefghijklmnop';

void main() {
  late FakeAdapter adapter;
  PushRepository repo() =>
      PushRepository(ApiClient(cfg, () async => 't', dio: fakeDio(adapter)));

  test('register puts the token and the platform', () async {
    adapter = FakeAdapter((_) => (status: 204, body: null));
    await repo().register(token, TargetPlatform.android);
    await repo().register(token, TargetPlatform.iOS);
    expect(adapter.calls, [
      'PUT https://api.test/me/push',
      'PUT https://api.test/me/push',
    ]);
    expect(sentBody(adapter.requests.first), {
      'token': token,
      'platform': 'android',
      'lang': 'vi',
    });
    expect(sentBody(adapter.requests.last), {
      'token': token,
      'platform': 'ios',
      'lang': 'vi',
    });
  });

  test('a build with calls says that this phone can ring', () async {
    adapter = FakeAdapter((_) => (status: 204, body: null));
    await repo().register(token, TargetPlatform.android, calls: true);
    expect((sentBody(adapter.requests.single)! as Map)['calls'], true);
  });

  test('unregister deletes the token', () async {
    adapter = FakeAdapter((_) => (status: 204, body: null));
    await repo().unregister(token);
    expect(adapter.calls, ['DELETE https://api.test/me/push']);
    expect(sentBody(adapter.requests.single), {'token': token});
  });

  test('a refusal is an HttpError', () async {
    adapter = FakeAdapter((_) => (status: 400, body: {'error': 'token'}));
    await expectLater(
      repo().register('x', TargetPlatform.android),
      throwsA(isA<HttpError>().having((e) => e.status, 'status', 400)),
    );
  });
}
