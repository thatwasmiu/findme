import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:findme/features/auth/data/google_login.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

const cfg = AppConfig(
  apiUrl: 'https://api.test/api/',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
);

void main() {
  late Uri page;
  late String scheme;
  Uri? Function() back = () => null;
  Future<Uri?> open(Uri p, String s) async {
    page = p;
    scheme = s;
    return back();
  }

  group('GitHub, Facebook, Discord', () {
    test(
      'only the hash of the secret goes out; the ticket comes back',
      () async {
        back = () => Uri.parse('app.findme.mobile.dev://auth?social=T');
        final p = await SocialPage(cfg, open, dev: true).ask('github');
        expect(p!.ticket, 'T');
        expect(
          '${page.replace(query: '')}',
          'https://api.test/api/auth/social/github?',
        );
        expect(page.queryParameters, {
          'to': 'dev',
          'challenge': '${sha256.convert(utf8.encode(p.verifier))}',
        });
        expect(scheme, 'app.findme.mobile.dev');
        expect(newVerifier(), isNot(newVerifier()));
      },
    );

    test(
      'closed, or refused there: nothing; failed: an empty ticket',
      () async {
        final s = SocialPage(cfg, open, dev: false);
        back = () => null;
        expect(await s.ask('github'), isNull);
        expect(
          (page.queryParameters['to'], scheme),
          ('app', 'app.findme.mobile'),
        );
        back = () => Uri.parse('app.findme.mobile://auth?social_error=denied');
        expect(await s.ask('github'), isNull);
        back = () => Uri.parse('app.findme.mobile://auth?social_error=failed');
        expect((await s.ask('github'))!.ticket, '');
      },
    );
  });

  group('Google on the iPhone', () {
    late FakeAdapter net;
    late IosGoogleLogin google;
    setUp(() {
      net = FakeAdapter((_) => (status: 200, body: {'id_token': 'G'}));
      google = IosGoogleLogin(
        '1-ab.apps.googleusercontent.com',
        open,
        dio: fakeDio(net),
      );
    });

    test("Google's page, then the code for an ID token (PKCE, no secret)", () async {
      back = () => Uri.parse(
        'com.googleusercontent.apps.1-ab:/oauth?code=4%2FC&state=${page.queryParameters['state']}',
      );
      expect(await google.idToken(), 'G');
      expect(page.host, 'accounts.google.com');
      expect(scheme, 'com.googleusercontent.apps.1-ab');
      expect(net.calls, ['POST https://oauth2.googleapis.com/token']);
      final sent = Uri.splitQueryString(net.wire.single);
      expect(sent, containsPair('code', '4/C'));
      expect(sent['redirect_uri'], page.queryParameters['redirect_uri']);
      expect(
        page.queryParameters['code_challenge'],
        base64Url
            .encode(sha256.convert(utf8.encode(sent['code_verifier']!)).bytes)
            .replaceAll('=', ''),
      );
    });

    test(
      'closed or refused: null; an answer to another question: refused',
      () async {
        back = () => null;
        expect(await google.idToken(), isNull);
        back = () => Uri.parse(
          'com.googleusercontent.apps.1-ab:/oauth?error=access_denied',
        );
        expect(await google.idToken(), isNull);
        back = () =>
            Uri.parse('com.googleusercontent.apps.1-ab:/oauth?code=C&state=x');
        expect(await google.idToken(), isNull);
        expect(net.requests, isEmpty);
      },
    );
  });
}
