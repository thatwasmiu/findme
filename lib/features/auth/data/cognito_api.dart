import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/session_store.dart';

/// Cognito's user pool API, called directly (no hosted login page), like the web's `auth.ts`.
class CognitoApi implements IdpApi {
  CognitoApi(this._cfg, {Dio? dio}) : _dio = dio ?? appDio();

  final AppConfig _cfg;
  final Dio _dio;

  Session _session(Map<String, dynamic> a, String refresh) => Session(
    access: a['AccessToken'] as String,
    refresh: (a['RefreshToken'] as String?) ?? refresh,
    expiresAt:
        DateTime.now().millisecondsSinceEpoch +
        (a['ExpiresIn'] as num).toInt() * 1000,
  );

  @override
  Future<Session> login(String email, String password) async {
    final r = await call('InitiateAuth', {
      'AuthFlow': 'USER_PASSWORD_AUTH',
      'ClientId': _cfg.clientId,
      'AuthParameters': {'USERNAME': email, 'PASSWORD': password},
    });
    // A challenge (e.g. NEW_PASSWORD_REQUIRED) is not handled here: the admin sets permanent passwords.
    final result = r['AuthenticationResult'] as Map<String, dynamic>?;
    if (result == null) {
      throw AuthError((r['ChallengeName'] as String?) ?? 'Challenge');
    }
    return _session(result, '');
  }

  @override
  Future<Session> renew(String refresh) async {
    final r = await call('InitiateAuth', {
      'AuthFlow': 'REFRESH_TOKEN_AUTH',
      'ClientId': _cfg.clientId,
      'AuthParameters': {'REFRESH_TOKEN': refresh},
    });
    return _session(r['AuthenticationResult'] as Map<String, dynamic>, refresh);
  }

  @override
  Future<void> revoke(String refresh) =>
      call('RevokeToken', {'Token': refresh, 'ClientId': _cfg.clientId});

  /// Everyone here has one: Cognito makes no other kind of login for us.
  @override
  Future<PasswordInfo> passwordInfo(String access) async =>
      const PasswordInfo(has: true);

  /// Cognito leaves the sessions as they are, this one included.
  @override
  Future<Session?> changePassword(
    String access,
    PasswordInfo info,
    String current,
    String next,
  ) async {
    try {
      await call('ChangePassword', {
        'AccessToken': access,
        'PreviousPassword': current,
        'ProposedPassword': next,
      });
    } on NetworkError {
      throw const AuthError('password-unsure');
    } on AuthError catch (e) {
      throw AuthError(switch (e.code) {
        'NotAuthorizedException' => 'current-password',
        // Its pattern for a password (no spaces) is checked before its rules.
        'InvalidParameterException' => 'InvalidPasswordException',
        _ => e.code,
      });
    }
    return null;
  }

  Future<Map<String, dynamic>> call(
    String action,
    Map<String, dynamic> body,
  ) async {
    final Response<dynamic> res;
    try {
      res = await _dio.post<dynamic>(
        'https://${_cfg.cognitoHost}/',
        // Cognito's own content type is not JSON to dio, which would form-encode a Map: send JSON text.
        data: jsonEncode(body),
        options: Options(
          headers: {
            'Content-Type': 'application/x-amz-json-1.1',
            'X-Amz-Target': 'AWSCognitoIdentityProviderService.$action',
          },
          // Same in reverse: dio leaves the `application/x-amz-json-1.1` answer as a string; decoded below.
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
    } on DioException {
      throw const NetworkError();
    }
    Object? decoded;
    try {
      decoded = jsonDecode(res.data as String? ?? '');
    } on FormatException {
      decoded = null; // not JSON (e.g. a proxy's error page): reported by status below
    }
    final data = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    final status = res.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      final code = ((data['__type'] as String?) ?? 'HTTP $status')
          .split('#')
          .last;
      // "PreSignUp failed with error Mã mời không đúng." -> "Mã mời không đúng."
      final detail = code == 'UserLambdaValidationException'
          ? ((data['message'] as String?) ?? '').replaceFirst(
              RegExp('^.*? failed with error '),
              '',
            )
          : '';
      throw AuthError(code, detail);
    }
    return data;
  }
}
