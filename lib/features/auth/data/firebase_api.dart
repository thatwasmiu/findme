import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/session_store.dart';

/// Firebase Auth over its public REST API (the web's `authFirebase.ts`), without the SDK: the session stays ours, in
/// [SessionStore], as with Cognito. Refusals get Cognito's names, which the form already has words for.
class FirebaseApi implements IdpApi {
  FirebaseApi(this._cfg, {Dio? dio}) : _dio = dio ?? appDio();

  final AppConfig _cfg;
  final Dio _dio;

  Future<Map<String, dynamic>> _post(
    String url,
    Map<String, dynamic> body, {
    String contentType = Headers.jsonContentType,
    Map<String, dynamic>? headers,
  }) async {
    final Response<dynamic> res;
    try {
      res = await _dio.post<dynamic>(
        url,
        queryParameters: {'key': _cfg.firebaseAuthKey},
        data: body,
        options: Options(
          contentType: contentType,
          headers: headers,
          validateStatus: (_) => true,
        ),
      );
    } on DioException {
      throw const NetworkError();
    }
    final data = res.data;
    final status = res.statusCode ?? 0;
    if (status >= 200 && status < 300 && data is Map<String, dynamic>) {
      return data;
    }
    final error = data is Map ? data['error'] : null;
    final message = error is Map ? error['message'] : null;
    // "TOO_MANY_ATTEMPTS_TRY_LATER : Access to this account…"
    throw AuthError(
      message is String && status < 500
          ? message.split(' ').first
          : 'HTTP $status',
    );
  }

  Future<Map<String, dynamic>> _accounts(
    String action,
    Map<String, dynamic> body, {
    Map<String, dynamic>? headers,
  }) async {
    try {
      return await _post(
        'https://identitytoolkit.googleapis.com/v1/accounts:$action',
        body,
        headers: headers,
      );
    } on AuthError catch (e) {
      throw AuthError(switch (e.code) {
        'INVALID_LOGIN_CREDENTIALS' ||
        'EMAIL_NOT_FOUND' ||
        'INVALID_PASSWORD' => 'NotAuthorizedException',
        'INVALID_EMAIL' || 'MISSING_EMAIL' => 'bad-email',
        'USER_DISABLED' => 'disabled',
        'TOO_MANY_ATTEMPTS_TRY_LATER' ||
        'RESET_PASSWORD_EXCEED_LIMIT' ||
        'QUOTA_EXCEEDED' => 'TooManyRequestsException',
        _ => e.code,
      });
    }
  }

  Session _session(Object? access, Object? refresh, Object? seconds) => Session(
    access: access! as String,
    refresh: refresh! as String,
    expiresAt:
        DateTime.now().millisecondsSinceEpoch + int.parse('$seconds') * 1000,
  );

  @override
  Future<Session> login(String email, String password) async {
    final r = await _accounts('signInWithPassword', {
      'email': email,
      'password': password,
      'returnSecureToken': true,
    });
    return _session(r['idToken'], r['refreshToken'], r['expiresIn']);
  }

  @override
  Future<Session> renew(String refresh) async {
    try {
      final r = await _post('https://securetoken.googleapis.com/v1/token', {
        'grant_type': 'refresh_token',
        'refresh_token': refresh,
      }, contentType: Headers.formUrlEncodedContentType);
      return _session(
        r['id_token'],
        r['refresh_token'] ?? refresh,
        r['expires_in'],
      );
    } on AuthError catch (e) {
      throw AuthError(switch (e.code) {
        'TOKEN_EXPIRED' ||
        'USER_DISABLED' ||
        'USER_NOT_FOUND' ||
        'INVALID_REFRESH_TOKEN' => 'NotAuthorizedException',
        _ => e.code,
      });
    }
  }

  /// Firebase has no "end this session" for clients: forgetting the tokens is the sign-out.
  @override
  Future<void> revoke(String refresh) async {}

  /// Google's ID token for a session. `prove-email`: the address belongs to another login Google does not vouch for.
  Future<Session> google(String idToken) async {
    final r = await _accounts('signInWithIdp', {
      'postBody': Uri(
        queryParameters: {'id_token': idToken, 'providerId': 'google.com'},
      ).query,
      'requestUri': _cfg.web,
      'returnSecureToken': true,
    });
    if (r['idToken'] == null) throw const AuthError('prove-email');
    return _session(r['idToken'], r['refreshToken'], r['expiresIn']);
  }

  /// The server's one-time token (GitHub, Facebook, Discord) for a session.
  Future<Session> custom(String token) async {
    final r = await _accounts('signInWithCustomToken', {
      'token': token,
      'returnSecureToken': true,
    });
    return _session(r['idToken'], r['refreshToken'], r['expiresIn']);
  }

  /// Firebase's own reset email. The same answer whether or not the address has an account.
  Future<void> sendReset(String email) async {
    try {
      await _accounts(
        'sendOobCode',
        {'requestType': 'PASSWORD_RESET', 'email': email},
        headers: {'X-Firebase-Locale': currentLang.name},
      );
    } on AuthError catch (e) {
      if (e.code != 'NotAuthorizedException') rethrow;
    }
  }
}
