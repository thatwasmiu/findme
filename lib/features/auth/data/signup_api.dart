import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';

/// The API's own sign-up routes, `POST /signup` and `POST /signup/verify` (the web's `signupCall` in `auth.ts`), not
/// Cognito's SignUp: Cognito's sender allows only ~50 emails a day for everyone. No token: the person has no account
/// yet. The server answers `{error}` with a short name, which becomes the [AuthError]'s code; `password` becomes
/// Cognito's `InvalidPasswordException`, so the form says what it always said.
class SignupApi {
  SignupApi(this._cfg, {Dio? dio}) : _dio = dio ?? appDio();

  final AppConfig _cfg;
  final Dio _dio;

  /// [token] only for `POST /me`, after a Google sign-in.
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    final Response<dynamic> res;
    try {
      res = await _dio.post<dynamic>(
        '${_cfg.api}$path',
        data: body,
        options: Options(
          contentType: Headers.jsonContentType,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
          validateStatus: (_) => true, // statuses are mapped below
        ),
      );
    } on DioException {
      throw const NetworkError(); // the form says it could not connect
    }
    final status = res.statusCode ?? 0;
    final data = res.data;
    if (status >= 200 && status < 300) {
      return data is Map<String, dynamic> ? data : const {};
    }
    final error = data is Map && data['error'] is String
        ? data['error'] as String
        : '';
    if (error == 'password') throw const AuthError('InvalidPasswordException');
    if (status == 429 && error.isEmpty) {
      throw const AuthError('TooManyRequestsException'); // the route's throttle
    }
    throw AuthError(error.isEmpty ? 'HTTP $status' : error);
  }
}
