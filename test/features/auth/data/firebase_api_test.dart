import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:findme/features/auth/data/firebase_api.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/data/signup_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

const cfg = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
  firebaseAuthKey: 'K',
);

class _Store implements SessionStore {
  Session? s;
  @override
  Future<Session?> load() async => s;
  @override
  Future<void> save(Session? next) async => s = next;
}

Reply no(String message, [int status = 400]) => (
  status: status,
  body: {
    'error': {'code': status, 'message': message},
  },
);
const Reply signedIn = (
  status: 200,
  body: {'idToken': 'ID', 'refreshToken': 'R', 'expiresIn': '3600'},
);

void main() {
  late FakeAdapter google;
  late FakeAdapter api;
  late _Store store;
  late AuthRepository repo;

  setUp(() {
    google = FakeAdapter((_) => signedIn);
    api = FakeAdapter((_) => (status: 201, body: {'ok': true}));
    store = _Store();
    repo = AuthRepository(
      FirebaseApi(cfg, dio: fakeDio(google)),
      store,
      SignupApi(cfg, dio: fakeDio(api)),
    );
  });
  Matcher auth(String code) =>
      throwsA(isA<AuthError>().having((e) => e.code, 'code', code));
  void old() =>
      store.s = const Session(access: 'old', refresh: 'R', expiresAt: 0);

  test('login: the ID token becomes the access token', () async {
    await repo.login(' me@x.vn ', 'pw');
    expect(google.calls, [
      'POST https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword',
    ]);
    expect(google.requests.single.uri.queryParameters, {'key': 'K'});
    expect(sentBody(google.requests.single), {
      'email': 'me@x.vn',
      'password': 'pw',
      'returnSecureToken': true,
    });
    expect(store.s?.refresh, 'R');
    expect(await repo.getAccessToken(), 'ID');
  });

  test('refusals become the codes the form knows; nothing is kept', () async {
    for (final (message, code) in [
      ('INVALID_LOGIN_CREDENTIALS', 'NotAuthorizedException'),
      ('USER_DISABLED', 'disabled'),
      ('TOO_MANY_ATTEMPTS_TRY_LATER : Access to…', 'TooManyRequestsException'),
      ('NEW_THING', 'NEW_THING'),
    ]) {
      google.handler = (_) => no(message);
      await expectLater(repo.login('a@x.vn', 'b'), auth(code));
    }
    google.handler = (r) => throw offline(r);
    await expectLater(repo.login('a', 'b'), throwsA(isA<NetworkError>()));
    expect(store.s, isNull);
  });

  test('renews with the refresh token', () async {
    old();
    google.handler = (_) => (
      status: 200,
      body: {'id_token': 'new', 'refresh_token': 'R2', 'expires_in': '3600'},
    );
    expect(await repo.getAccessToken(), 'new');
    expect(google.calls, ['POST https://securetoken.googleapis.com/v1/token']);
    expect(google.wire.single, 'grant_type=refresh_token&refresh_token=R');
    expect(store.s?.refresh, 'R2');
  });

  test('only a refused refresh token ends the session', () async {
    for (final reply in [
      no('QUOTA_EXCEEDED : x', 429),
      no('INTERNAL', 503),
      no('API key not valid. Please pass a valid API key.'),
      (status: 502, body: null),
    ]) {
      old();
      google.handler = (_) => reply;
      await expectLater(repo.getAccessToken(), throwsA(isA<NetworkError>()));
      expect(store.s, isNotNull);
    }
    for (final m in [
      'TOKEN_EXPIRED',
      'USER_DISABLED',
      'USER_NOT_FOUND',
      'INVALID_REFRESH_TOKEN',
    ]) {
      old();
      google.handler = (_) => no(m);
      expect(await repo.getAccessToken(), isNull);
      expect(store.s, isNull);
    }
  });

  test('logout forgets the session, no call', () async {
    old();
    await repo.logout();
    expect(store.s, isNull);
    expect(google.requests, isEmpty);
  });

  test(
    'reset: a mail in the app language; an unknown address looks the same',
    () async {
      await repo.resetPassword(' me@x.vn ');
      expect(sentBody(google.requests.single), {
        'requestType': 'PASSWORD_RESET',
        'email': 'me@x.vn',
      });
      expect(google.requests.single.headers['X-Firebase-Locale'], 'vi');
      google.handler = (_) => no('EMAIL_NOT_FOUND');
      await repo.resetPassword('nobody@x.vn');
      google.handler = (_) => no('INVALID_EMAIL');
      await expectLater(repo.resetPassword('x'), auth('bad-email'));
    },
  );

  group('Google', () {
    test(
      'signs in, then has the API make the account, then keeps it',
      () async {
        api.handler = (_) {
          expect(store.s, isNull); // not before the API agreed
          return (status: 201, body: {'ok': true});
        };
        await repo.googleSignIn('G+/=');
        expect(google.calls.single, endsWith('accounts:signInWithIdp'));
        final body = sentBody(google.requests.single)! as Map;
        expect(Uri.splitQueryString(body['postBody'] as String), {
          'id_token': 'G+/=',
          'providerId': 'google.com',
        });
        expect(api.calls, ['POST https://api.test/me']);
        expect(api.requests.single.headers['Authorization'], 'Bearer ID');
        expect(store.s?.access, 'ID');
      },
    );

    test(
      'sign-up is off (404): someone with an account still gets in',
      () async {
        api.handler = (_) => (status: 404, body: {'message': 'Not Found'});
        await repo.googleSignIn('G');
        expect(store.s?.access, 'ID');
      },
    );

    test('the API says no, or cannot be reached: not signed in', () async {
      for (final (status, code) in [
        (409, 'again'),
        (403, 'prove-email'),
        (403, 'account'),
      ]) {
        api.handler = (_) => (status: status, body: {'error': code});
        await expectLater(repo.googleSignIn('G'), auth(code));
      }
      api.handler = (r) => throw offline(r);
      await expectLater(repo.googleSignIn('G'), throwsA(isA<NetworkError>()));
      google.handler = (_) => (status: 200, body: {'needConfirmation': true});
      await expectLater(repo.googleSignIn('G'), auth('prove-email'));
      expect(store.s, isNull);
    });
  });

  group('GitHub, Facebook, Discord', () {
    const proof = SocialProof(ticket: 'T', verifier: 'V');

    test('a known login: the server token becomes the session', () async {
      api.handler = (_) => (status: 200, body: {'token': 'CT'});
      expect(await repo.socialSignIn(proof), isNull);
      expect(api.calls, ['POST https://api.test/auth/social']);
      expect(sentBody(api.requests.single), {'ticket': 'T', 'verifier': 'V'});
      expect(google.calls.single, endsWith('accounts:signInWithCustomToken'));
      expect((sentBody(google.requests.single)! as Map)['token'], 'CT');
      expect(store.s?.access, 'ID');
    });

    test('a new one: email, then code; not signed in before', () async {
      api.handler = (_) =>
          (status: 200, body: {'email': 'a@x.vn', 'sent': false});
      final p = (await repo.socialSignIn(proof))!;
      expect((p.ticket, p.email, p.sent), ('T', 'a@x.vn', false));
      api.handler = (_) =>
          (status: 200, body: {'email': 'b@x.vn', 'sent': true});
      expect((await repo.socialSignIn(p, email: ' b@x.vn '))!.sent, isTrue);
      expect(sentBody(api.requests.last), {
        'ticket': 'T',
        'verifier': 'V',
        'email': 'b@x.vn',
        'lang': 'vi',
      });
      api.handler = (_) => (status: 400, body: {'error': 'code'});
      await expectLater(repo.socialSignIn(p, code: '1'), auth('code'));
      expect(store.s, isNull);
    });
  });

  group('password', () {
    String token(String sub, {String by = 'google.com'}) =>
        'h.${base64Url.encode(utf8.encode(jsonEncode({
          'sub': sub,
          'firebase': {'sign_in_provider': by},
        })))}.s';
    Reply session(String access, String refresh) => (
      status: 200,
      body: {'idToken': access, 'refreshToken': refresh, 'expiresIn': '3600'},
    );
    Reply user(List<Map<String, Object?>> logins, {bool proven = true}) => (
      status: 200,
      body: {
        'users': [
          {
            'localId': 'me',
            'email': 'a@x.vn',
            'emailVerified': proven,
            'providerUserInfo': logins,
          },
        ],
      },
    );
    const byGoogle = {'providerId': 'google.com', 'rawId': 'g1'};
    const byPassword = {'providerId': 'password', 'rawId': 'a@x.vn'};
    const onlyGoogle = PasswordInfo(
      has: false,
      email: 'a@x.vn',
      googleId: 'g1',
    );
    const both = PasswordInfo(has: true, email: 'a@x.vn', googleId: 'g1');

    void here({int left = 3600000, String by = 'google.com'}) =>
        store.s = Session(
          access: token('me', by: by),
          refresh: 'R',
          expiresAt: DateTime.now().millisecondsSinceEpoch + left,
        );
    List<String> actions() => [
      for (final r in google.requests) r.uri.path.split(RegExp('[:/]')).last,
    ];

    test('who has one', () async {
      here();
      google.handler = (_) => user([byGoogle]);
      var i = (await repo.passwordInfo())!;
      expect(sentBody(google.requests.single), {'idToken': token('me')});
      expect((i.has, i.email, i.googleId), (false, 'a@x.vn', 'g1'));
      expect((i.social, i.offered), (false, true));

      google.handler = (_) => user([byGoogle, byPassword]);
      expect((await repo.passwordInfo())!.has, isTrue);

      // Never proved the address: a password would open nothing.
      google.handler = (_) => user([byGoogle], proven: false);
      expect((await repo.passwordInfo())!.offered, isFalse);

      // GitHub and the like: the server gave it a password nobody knows.
      here(by: 'custom');
      google.handler = (_) => user([byPassword]);
      i = (await repo.passwordInfo())!;
      expect((i.has, i.social), (true, true));

      store.s = null;
      expect(await repo.passwordInfo(), isNull);
    });

    test('a first one: this phone goes on with the new session', () async {
      here();
      google.handler = (_) => session(token('me', by: 'password'), 'R2');
      await repo.setPassword(onlyGoogle, 'Abc-1234');
      expect(actions(), ['update']);
      expect(sentBody(google.requests.single), {
        'idToken': token('me'),
        'password': 'Abc-1234',
        'returnSecureToken': true,
      });
      expect(store.s?.refresh, 'R2');
    });

    test('signed in long ago: again with Google, the same account', () async {
      here();
      google.handler = (_) => no('CREDENTIAL_TOO_OLD_LOGIN_AGAIN');
      await expectLater(
        repo.setPassword(onlyGoogle, 'Abc-1234'),
        auth('too-old'),
      );
      expect(store.s?.refresh, 'R');

      google.requests.clear();
      google.handler = (r) => r.uri.path.endsWith('signInWithIdp')
          ? session(token('me'), 'G')
          : session(token('me', by: 'password'), 'R2');
      await repo.setPassword(onlyGoogle, 'Abc-1234', googleToken: token('g1'));
      expect(actions(), ['signInWithIdp', 'update']);
      expect(store.s?.refresh, 'R2');
    });

    test('another Google account never reaches Firebase', () async {
      here();
      await expectLater(
        repo.setPassword(onlyGoogle, 'Abc-1234', googleToken: token('g2')),
        auth('other-google'),
      );
      expect(google.requests, isEmpty);
      expect(store.s?.refresh, 'R');
    });

    test('a change proves the current one first', () async {
      here();
      google.handler = (r) => r.uri.path.endsWith('signInWithPassword')
          ? session(token('me', by: 'password'), 'L')
          : session(token('me', by: 'password'), 'R2');
      await repo.changePassword(both, 'Old-1234', 'New-1234');
      expect(actions(), ['signInWithPassword', 'update']);
      expect((sentBody(google.requests.first)! as Map)['password'], 'Old-1234');
      expect((sentBody(google.requests.last)! as Map)['password'], 'New-1234');
      expect(store.s?.refresh, 'R2');

      google.requests.clear();
      google.handler = (_) => no('INVALID_LOGIN_CREDENTIALS');
      await expectLater(
        repo.changePassword(both, 'x', 'New-1234'),
        auth('current-password'),
      );
      expect(actions(), ['signInWithPassword']); // nothing changed
      expect(store.s?.refresh, 'R2');
    });

    test('too weak for the provider: the usual words', () async {
      here();
      for (final m in [
        'WEAK_PASSWORD : Password should be at least 6 characters',
        'PASSWORD_DOES_NOT_MEET_REQUIREMENTS : Missing password requirements',
      ]) {
        google.handler = (_) => no(m);
        await expectLater(
          repo.setPassword(onlyGoogle, 'a'),
          auth('InvalidPasswordException'),
        );
      }
    });

    test('the answer got lost: the new password tells if it is done', () async {
      Reply lost(RequestOptions r, Reply Function() login) =>
          r.uri.path.endsWith('update') ? throw offline(r) : login();
      here();
      google.handler = (r) =>
          lost(r, () => session(token('me', by: 'password'), 'R2'));
      await repo.setPassword(onlyGoogle, 'Abc-1234');
      expect(store.s?.refresh, 'R2');

      here();
      google.handler = (r) => lost(r, () => no('INVALID_LOGIN_CREDENTIALS'));
      await expectLater(
        repo.setPassword(onlyGoogle, 'Abc-1234'),
        throwsA(isA<NetworkError>()),
      );
      google.handler = (r) => throw offline(r);
      await expectLater(
        repo.setPassword(onlyGoogle, 'Abc-1234'),
        auth('password-unsure'),
      );
      expect(store.s?.refresh, 'R');
    });

    test('a token that runs out during the change waits for the new '
        'session', () async {
      here();
      final answer = Completer<Reply>();
      google.handler = (_) => answer.future;
      final change = repo.setPassword(onlyGoogle, 'Abc-1234');
      await pumpEventQueue();
      here(left: 0); // R is dead at Firebase by now
      final asked = repo.getAccessToken();
      await pumpEventQueue();
      expect(actions(), ['update']); // no renewal
      final next = token('me', by: 'password');
      answer.complete(session(next, 'R2'));
      await change;
      expect(await asked, next);
      expect(store.s?.refresh, 'R2');

      // A change that failed: renewed as always.
      here();
      google.handler = (_) => no('WEAK_PASSWORD : x');
      await expectLater(
        repo.setPassword(onlyGoogle, 'a'),
        throwsA(isA<AuthError>()),
      );
      here(left: 0);
      google.handler = (_) => (
        status: 200,
        body: {'id_token': 'n', 'refresh_token': 'R3', 'expires_in': '3600'},
      );
      expect(await repo.getAccessToken(), 'n');
    });

    test('a refused renewal does not end a session that replaced it', () async {
      here(left: 0);
      google.handler = (_) {
        store.s = Session(
          access: 'fresh',
          refresh: 'R2',
          expiresAt: DateTime.now().millisecondsSinceEpoch + 3600000,
        );
        return no('TOKEN_EXPIRED');
      };
      expect(await repo.getAccessToken(), 'fresh');
      expect(store.s?.refresh, 'R2');
    });

    test('signed out during the change: stays signed out', () async {
      here();
      final answer = Completer<Reply>();
      google.handler = (_) => answer.future;
      final change = repo.setPassword(onlyGoogle, 'Abc-1234');
      await pumpEventQueue();
      await repo.logout();
      answer.complete(session(token('me'), 'R2'));
      await change;
      expect(store.s, isNull);

      await expectLater(
        repo.setPassword(onlyGoogle, 'Abc-1234'),
        throwsA(isA<AuthExpired>()),
      );
    });
  });

  test('every new code has words', () {
    expect(
      signInMessage(const AuthError('again')),
      'Chưa xong, đăng nhập lại một lần nữa nhé.',
    );
    for (final c in [
      'disabled',
      'account',
      'prove-email',
      'signup',
      'current-password',
      'other-google',
      'too-old',
      'password-unsure',
    ]) {
      expect(signInMessage(AuthError(c)), isNot(contains(c)));
    }
  });
}
