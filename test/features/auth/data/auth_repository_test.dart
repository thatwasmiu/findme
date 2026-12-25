import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/cognito_api.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/data/signup_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

const cfg = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.ap-southeast-1.amazonaws.com/pool',
  clientId: 'c',
  webOrigin: 'https://findme.test',
);
const api = 'https://cognito-idp.ap-southeast-1.amazonaws.com/';

class MemoryStore implements SessionStore {
  Session? s;
  @override
  Future<Session?> load() async => s;
  @override
  Future<void> save(Session? next) async => s = next;
}

Reply ok(Map<String, Object?> b) => (status: 200, body: b);
Reply fail(String type) =>
    (status: 400, body: {'__type': 'com.amazonaws#$type'});
Map<String, Object?> tokens(
  String access, {
  int expiresIn = 3600,
  String? refresh,
}) => {
  'AuthenticationResult': {
    'AccessToken': access,
    'ExpiresIn': expiresIn,
    'RefreshToken': ?refresh,
  },
};

void main() {
  late FakeAdapter adapter;
  late FakeAdapter apiAdapter; // the Find Me API (sign-up routes)
  late MemoryStore store;
  late AuthRepository repo;

  void answer(Reply Function(dynamic r) h) => adapter.handler = h;
  Map<String, Object?> sent([int i = 0]) => {
    'target': adapter.requests[i].headers['X-Amz-Target'],
    'body': sentBody(adapter.requests[i]),
  };
  void signedIn(int expiresInMs) => store.s = Session(
    access: 'old',
    refresh: 'R',
    expiresAt: DateTime.now().millisecondsSinceEpoch + expiresInMs,
  );

  setUp(() {
    adapter = FakeAdapter((_) => ok({}))
      ..contentType = 'application/x-amz-json-1.1'; // what Cognito really sends
    apiAdapter = FakeAdapter((_) => (status: 200, body: {'sent': true}));
    store = MemoryStore();
    repo = AuthRepository(
      CognitoApi(cfg, dio: fakeDio(adapter)),
      store,
      SignupApi(cfg, dio: fakeDio(apiAdapter)),
    );
  });

  group('login', () {
    test(
      'sends trimmed email + password to Cognito and stores the session',
      () async {
        answer((_) => ok(tokens('A', refresh: 'R')));
        await repo.login(' me@x.vn ', 'pw');
        expect(adapter.calls, ['POST $api']);
        expect(
          adapter.requests.single.headers['Content-Type'],
          'application/x-amz-json-1.1',
        );
        expect(sent(), {
          'target': 'AWSCognitoIdentityProviderService.InitiateAuth',
          'body': {
            'AuthFlow': 'USER_PASSWORD_AUTH',
            'ClientId': 'c',
            'AuthParameters': {'USERNAME': 'me@x.vn', 'PASSWORD': 'pw'},
          },
        });
        // What Cognito really receives: JSON text, not dio's form encoding.
        expect(jsonDecode(adapter.wire.single), sent()['body']);
        expect(store.s?.access, 'A');
        expect(store.s?.refresh, 'R');
        expect(await repo.getAccessToken(), 'A');
      },
    );

    test("wrong password / a challenge: AuthError with Cognito's code, "
        'nothing stored', () async {
      answer((_) => fail('NotAuthorizedException'));
      await expectLater(
        repo.login('a', 'b'),
        throwsA(
          isA<AuthError>().having(
            (e) => e.code,
            'code',
            'NotAuthorizedException',
          ),
        ),
      );
      answer((_) => ok({'ChallengeName': 'NEW_PASSWORD_REQUIRED'}));
      await expectLater(
        repo.login('a', 'b'),
        throwsA(
          isA<AuthError>().having(
            (e) => e.code,
            'code',
            'NEW_PASSWORD_REQUIRED',
          ),
        ),
      );
      expect(store.s, isNull);
    });
  });

  group('getAccessToken', () {
    test('none stored: null; fresh: returned without a call', () async {
      expect(await repo.getAccessToken(), isNull);
      signedIn(3600000);
      expect(await repo.getAccessToken(), 'old');
      expect(adapter.requests, isEmpty);
    });

    test('nearly expired: renewed once for concurrent callers; '
        'refresh token kept', () async {
      signedIn(10000);
      answer((_) => ok(tokens('new')));
      expect(
        await Future.wait([repo.getAccessToken(), repo.getAccessToken()]),
        ['new', 'new'],
      );
      expect(adapter.requests, hasLength(1));
      expect(sent()['body'], {
        'AuthFlow': 'REFRESH_TOKEN_AUTH',
        'ClientId': 'c',
        'AuthParameters': {'REFRESH_TOKEN': 'R'},
      });
      expect(store.s?.access, 'new');
      expect(store.s?.refresh, 'R');
    });

    test(
      'offline refresh keeps session and says "offline", not "signed out"',
      () async {
        signedIn(-1);
        answer((r) => throw offline(r));
        await expectLater(repo.getAccessToken(), throwsA(isA<NetworkError>()));
        expect(store.s, isNotNull);
      },
    );

    test('Cognito hiccup (5xx, throttling) keeps the session', () async {
      signedIn(-1);
      answer((_) => fail('TooManyRequestsException'));
      await expectLater(repo.getAccessToken(), throwsA(isA<NetworkError>()));
      answer((_) => (status: 500, body: null));
      await expectLater(repo.getAccessToken(), throwsA(isA<NetworkError>()));
      expect(store.s, isNotNull);
    });

    test('refresh refused: signed out (session dropped)', () async {
      signedIn(-1);
      answer((_) => fail('NotAuthorizedException'));
      expect(await repo.getAccessToken(), isNull);
      expect(store.s, isNull);
    });

    /// A renewal is on its way while [by] happens; its answer, [late], comes after.
    Future<void> overtaken(Future<void> Function() by, Reply late) async {
      signedIn(-1);
      final hold = Completer<Reply>();
      adapter.handler = (r) => '${sentBody(r)}'.contains('REFRESH_TOKEN_AUTH')
          ? hold.future
          : ok(tokens('B', refresh: 'R-b'));
      final renewing = repo.getAccessToken();
      await Future<void>.delayed(Duration.zero);
      await by();
      hold.complete(late);
      await renewing;
    }

    test('signed out while renewing: the late answer does not sign back '
        'in', () async {
      await overtaken(repo.logout, ok(tokens('late')));
      expect(store.s, isNull);
    });

    for (final (what, late) in [
      ('renewed', ok(tokens('late'))),
      ('refused', fail('NotAuthorizedException')),
    ]) {
      test('someone else signed in while renewing, then $what: they stay '
          'signed in', () async {
        await overtaken(() => repo.login('b', 'pw'), late);
        expect(store.s?.refresh, 'R-b');
      });
    }
  });

  test(
    'logout drops the session and revokes the refresh token (best effort)',
    () async {
      signedIn(3600000);
      answer((_) => fail('InternalErrorException'));
      await repo.logout();
      expect(store.s, isNull);
      expect(sent(), {
        'target': 'AWSCognitoIdentityProviderService.RevokeToken',
        'body': {'Token': 'R', 'ClientId': 'c'},
      });
    },
  );

  test('logout does not wait long for a provider that does not answer', () {
    fakeAsync((async) {
      signedIn(3600000);
      adapter.handler = (_) => Completer<Reply>().future;
      var done = false;
      unawaited(repo.logout().then((_) => done = true));
      async.elapse(const Duration(seconds: 6));
      expect(store.s, isNull);
      expect(done, isTrue);
    });
  });

  test('signInMessage maps Cognito codes to the web wording', () {
    expect(
      signInMessage(const AuthError('NotAuthorizedException')),
      'Sai email hoặc mật khẩu.',
    );
    expect(
      signInMessage(const AuthError('NEW_PASSWORD_REQUIRED')),
      'Tài khoản cần mật khẩu mới: nhờ admin đặt lại giúp nhé.',
    );
    expect(signInMessage(const AuthError('Weird')), 'Chưa được (Weird).');
    expect(
      signInMessage(const NetworkError()),
      'Không kết nối được, thử lại sau chút nhé.',
    );
  });

  group('sign-up', () {
    test('POST /signup sends the trimmed name and email, no password, stores nothing', () async {
      await repo.signUp(' me@x.vn ', ' Bơ ');
      expect(apiAdapter.calls, ['POST https://api.test/signup']);
      expect(sentBody(apiAdapter.requests.single), {
        'name': 'Bơ',
        'email': 'me@x.vn',
        'lang': 'vi',
      });
      expect(apiAdapter.requests.single.headers['Authorization'], isNull);
      expect(adapter.requests, isEmpty); // nothing to Cognito
      expect(store.s, isNull);
    });

    test(
      'POST /signup/verify sends the email, trimmed code and password',
      () async {
        apiAdapter.handler = (_) => (status: 201, body: {'created': true});
        await repo.confirmSignUp(' me@x.vn ', ' 123456 ', ' pw ');
        expect(apiAdapter.calls, ['POST https://api.test/signup/verify']);
        expect(sentBody(apiAdapter.requests.single), {
          'email': 'me@x.vn',
          'code': '123456',
          'password': ' pw ', // as typed: spaces may be part of it
        });
        expect(store.s, isNull); // signed in by login() after
      },
    );

    test(
      "the server's {error} becomes the code, with the web's words",
      () async {
        final cases = <(int, Object?), (String, String)>{
          (400, {'error': 'name'}): ('name', 'Tên cần từ 1 đến 40 ký tự.'),
          (400, {'error': 'bad-email'}): (
            'bad-email',
            'Email chưa đúng, xem lại nhé.',
          ),
          (409, {'error': 'email'}): ('email', 'Email này đã có tài khoản.'),
          (429, {'error': 'too-many'}): (
            'too-many',
            'Đã gửi quá nhiều email tới địa chỉ này hôm nay. Thử lại ngày mai.',
          ),
          (503, {'error': 'mail'}): (
            'mail',
            'Chưa gửi được email, thử lại sau.',
          ),
          (400, {'error': 'code'}): ('code', 'Mã không đúng hoặc đã hết hạn.'),
          (400, {'error': 'password', 'message': 'x'}): (
            'InvalidPasswordException',
            'Mật khẩu cần ít nhất 8 ký tự, có chữ hoa, chữ thường, số và ký tự đặc biệt.',
          ),
          (429, {'message': 'Too Many Requests'}): (
            'TooManyRequestsException',
            'Thử nhiều quá rồi, đợi vài phút nhé.',
          ),
          (500, null): ('HTTP 500', 'Chưa được (HTTP 500).'),
        };
        for (final MapEntry(key: (status, body), value: (code, words))
            in cases.entries) {
          apiAdapter.handler = (_) => (status: status, body: body);
          Object? got;
          try {
            await repo.confirmSignUp('a@x.vn', '1', 'pw');
          } on Object catch (e) {
            got = e;
          }
          expect(got, isA<AuthError>().having((e) => e.code, 'code', code));
          expect(signInMessage(got!), words);
        }
      },
    );

    test(
      'offline is a NetworkError: the form says it could not connect',
      () async {
        apiAdapter.handler = (r) => throw offline(r);
        await expectLater(
          repo.signUp('a@x.vn', 'B'),
          throwsA(isA<NetworkError>()),
        );
      },
    );

    test(
      'a sign-in left unconfirmed by the old sign-up says to sign up again',
      () {
        expect(
          signInMessage(const AuthError('UserNotConfirmedException')),
          'Email này chưa xác nhận: đăng ký lại để nhận mã mới nhé.',
        );
      },
    );
  });

  group('password (Cognito)', () {
    const has = PasswordInfo(has: true);

    test('everyone has one; a change keeps this session', () async {
      signedIn(3600000);
      expect((await repo.passwordInfo())!.offered, isTrue);
      expect(adapter.requests, isEmpty);
      await repo.changePassword(has, 'Old-1234', 'New-1234');
      expect(sent(), {
        'target': 'AWSCognitoIdentityProviderService.ChangePassword',
        'body': {
          'AccessToken': 'old',
          'PreviousPassword': 'Old-1234',
          'ProposedPassword': 'New-1234',
        },
      });
      expect(store.s?.refresh, 'R');
    });

    test('what the form says when it fails', () async {
      signedIn(3600000);
      for (final (type, code) in [
        ('NotAuthorizedException', 'current-password'),
        ('InvalidPasswordException', 'InvalidPasswordException'),
        ('InvalidParameterException', 'InvalidPasswordException'),
        ('LimitExceededException', 'LimitExceededException'),
      ]) {
        answer((_) => fail(type));
        await expectLater(
          repo.changePassword(has, 'a', 'b'),
          throwsA(isA<AuthError>().having((e) => e.code, 'code', code)),
        );
      }
      answer((r) => throw offline(r));
      await expectLater(
        repo.changePassword(has, 'a', 'b'),
        throwsA(
          isA<AuthError>().having((e) => e.code, 'code', 'password-unsure'),
        ),
      );
      expect(store.s?.refresh, 'R');
    });

    test('the debug console never shows either password', () async {
      signedIn(3600000);
      final log = DebugLog();
      final dio = fakeDio(adapter)..interceptors.add(DebugHttpLog(log));
      await CognitoApi(
        cfg,
        dio: dio,
      ).changePassword('token-1', has, 'Old-1234', 'New-1234');
      final entry = log.http.single;
      expect(entry.what, 'Cognito ChangePassword');
      for (final secret in ['Old-1234', 'New-1234', 'token-1']) {
        expect('${entry.url} ${entry.request}', isNot(contains(secret)));
      }
    });
  });
}
