import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Google's own account picker. An interface so tests never touch the plugin.
abstract interface class GoogleLogin {
  /// Google's ID token for Firebase; null when it ended without one. Mostly the person closed the picker, but Android
  /// says the same when Google turns the app down (a signing key Firebase does not know), so null never proves which.
  Future<String?> idToken();
  Future<void> signOut();
}

/// Android.
class PluginGoogleLogin implements GoogleLogin {
  PluginGoogleLogin(this._clientId);

  final String _clientId;
  Future<void>? _ready;

  Future<void> _init() =>
      _ready ??= GoogleSignIn.instance.initialize(serverClientId: _clientId);

  @override
  Future<String?> idToken() async {
    await _init();
    try {
      return (await GoogleSignIn.instance.authenticate())
          .authentication
          .idToken;
    } on GoogleSignInException catch (e, st) {
      if (e.code != GoogleSignInExceptionCode.canceled) rethrow;
      if (googleRefused(e)) reportQuiet('sign-in: Google refused', e, st);
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    await _init();
    await GoogleSignIn.instance.signOut();
  }
}

/// A "canceled" that came after an account was picked: `[16] Account reauth failed.` A signing key or package name that
/// Google does not know, or no internet. Only for our reports; Google does not promise this text.
@visibleForTesting
bool googleRefused(GoogleSignInException e) =>
    e.code == GoogleSignInExceptionCode.canceled &&
    (e.description ?? '').contains('reauth failed');

/// The iPhone: Google's page in the system's sign-in sheet, OAuth with PKCE. The plugin does the same there, but wants
/// the client id and its URL scheme fixed in Info.plist; this way both stay in the config file.
class IosGoogleLogin implements GoogleLogin {
  IosGoogleLogin(this._clientId, this._open, {Dio? dio})
    : _dio = dio ?? appDio();

  final String _clientId;
  final OpenLogin _open;
  final Dio _dio;

  @override
  Future<String?> idToken() async {
    final scheme = _clientId.split('.').reversed.join('.');
    final verifier = newVerifier();
    final state = newVerifier();
    final shared = {'client_id': _clientId, 'redirect_uri': '$scheme:/oauth'};
    final back = await _open(
      Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        ...shared,
        'response_type': 'code',
        'scope': 'openid email profile',
        'state': state,
        'prompt': 'select_account',
        'code_challenge_method': 'S256',
        'code_challenge': base64Url
            .encode(sha256.convert(utf8.encode(verifier)).bytes)
            .replaceAll('=', ''),
      }),
      scheme,
    );
    final q = back?.queryParameters ?? const {};
    if (q['code'] == null || q['state'] != state) return null;
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        'https://oauth2.googleapis.com/token',
        data: {
          ...shared,
          'grant_type': 'authorization_code',
          'code': q['code'],
          'code_verifier': verifier,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      return r.data!['id_token'] as String;
    } on DioException catch (e) {
      if (e.response == null) throw const NetworkError();
      throw const AuthError('again');
    }
  }

  /// Nothing is kept: the page asks which account every time.
  @override
  Future<void> signOut() async {}
}

/// Null = no Google button: Cognito, or no client id for this kind of phone.
final googleLoginProvider = Provider<GoogleLogin?>((ref) {
  final cfg = ref.watch(appConfigProvider);
  return switch (defaultTargetPlatform) {
    TargetPlatform.android when cfg.googleClientId != null => PluginGoogleLogin(
      cfg.googleClientId!,
    ),
    TargetPlatform.iOS when cfg.googleIosClientId != null => IosGoogleLogin(
      cfg.googleIosClientId!,
      ref.watch(openLoginProvider),
    ),
    _ => null,
  };
});
