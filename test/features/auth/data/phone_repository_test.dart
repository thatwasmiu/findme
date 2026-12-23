import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/features/auth/data/phone_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';
import '../../../helpers/fakes.dart';

void main() {
  late FakeAdapter adapter;
  PhoneRepository repo(int status, Object? body) {
    adapter = FakeAdapter((_) => (status: status, body: body));
    return PhoneRepository(
      ApiClient(testConfig, () async => 't', dio: fakeDio(adapter)),
    );
  }

  test(
    'claim: null when this phone is the one, else where a code would go',
    () async {
      expect(await repo(200, {'bound': true}).claim(), isNull);
      expect(adapter.calls, ['POST https://api.test/me/phone']);
      expect(
        await repo(202, {'verify': 'email', 'to': 'b•••@x.vn'}).claim(),
        'b•••@x.vn',
      );
    },
  );

  test('sendCode and confirm send what the server reads', () async {
    await repo(200, {'sent': true}).sendCode();
    expect(sentBody(adapter.requests.single), {'send': true, 'lang': 'vi'});
    await repo(200, {'bound': true}).confirm(' 123456 ');
    expect(sentBody(adapter.requests.single), {'code': '123456'});
  });

  test('the server says no: an AuthError the form can word', () async {
    for (final (status, body, code) in [
      (400, {'error': 'code'}, 'code'),
      (409, {'error': 'retry'}, 'retry'),
      (429, {'error': 'too-many'}, 'too-many'),
      (429, {'message': 'Too Many Requests'}, 'TooManyRequestsException'),
      (500, null, 'HTTP 500'),
    ]) {
      await expectLater(
        repo(status, body).confirm('1'),
        throwsA(isA<AuthError>().having((e) => e.code, 'code', code)),
      );
    }
  });
}
