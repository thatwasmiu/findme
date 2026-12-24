import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

/// Opens a sign-in page in the phone's own browser sheet and waits for the link back into the app, `<scheme>:…`.
/// Null when the person closed it.
typedef OpenLogin = Future<Uri?> Function(Uri page, String scheme);

final openLoginProvider = Provider<OpenLogin>(
  (_) => (page, scheme) async {
    try {
      return Uri.parse(
        await FlutterWebAuth2.authenticate(
          url: '$page',
          callbackUrlScheme: scheme,
        ),
      );
    } on PlatformException catch (e) {
      if (e.code == 'CANCELED') return null;
      rethrow;
    }
  },
);

/// A secret that never leaves the app until the end: only its hash goes out with the page, so whoever catches the
/// link back can do nothing with it.
String newVerifier() {
  final r = Random.secure();
  return base64Url
      .encode([for (var i = 0; i < 32; i++) r.nextInt(256)])
      .replaceAll('=', '');
}

/// A first sign-in with a login the server does not know yet: the person proves an email by code. [email] is what the
/// provider said (may be empty), or where a code went ([sent]).
class SocialProof {
  const SocialProof({
    required this.ticket,
    required this.verifier,
    this.email = '',
    this.sent = false,
  });

  final String ticket;
  final String verifier;
  final String email;
  final bool sent;
}

/// GitHub, Facebook and Discord, asked by the server (travel-heatmap `socialLogin.ts`): the page's address, and what
/// came back.
class SocialPage {
  SocialPage(this._cfg, this._open, {required bool dev})
    : _to = dev ? 'dev' : 'app',
      _scheme = dev ? 'app.findme.mobile.dev' : 'app.findme.mobile';

  final AppConfig _cfg;
  final OpenLogin _open;
  final String _to;

  /// The same as the Android application id (AndroidManifest `CallbackActivity`); the server knows both by [_to].
  final String _scheme;

  /// Null when the person closed the page or said no there.
  Future<SocialProof?> ask(String provider) async {
    final verifier = newVerifier();
    final back = await _open(
      Uri.parse('${_cfg.api}/auth/social/$provider').replace(
        queryParameters: {
          'to': _to,
          'challenge': '${sha256.convert(utf8.encode(verifier))}',
        },
      ),
      _scheme,
    );
    final q = back?.queryParameters ?? const {};
    if (back == null || q['social_error'] == 'denied') return null;
    // No ticket: the server answers "again" for an empty one, which has words already.
    return SocialProof(ticket: q['social'] ?? '', verifier: verifier);
  }
}

final socialPageProvider = Provider<SocialPage>(
  (ref) => SocialPage(
    ref.watch(appConfigProvider),
    ref.watch(openLoginProvider),
    dev: appFlavor == 'dev',
  ),
);
