import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ok: stored, drop the batch. unauthorized: the ingest token is wrong, rotated, or the account is off.
/// rejected: the server says the batch is malformed (our bug). retry: anything else, try again later.
/// tripOver: stored like ok, but the server has no running trip (ended on the web, or on its timer).
enum IngestResult { ok, tripOver, unauthorized, rejected, retry }

/// `/mqtt-pass` answered 401: the ingest token was replaced or cleared, or the account is off. Asking again with the
/// same token never helps.
class TokenRefused implements Exception {
  const TokenRefused();
}

/// Uploads a batch to `/ingest` like Overland does. Not `ApiClient`: that one sends the sign-in token and treats a
/// 401 as "signed out", while a bad ingest token must only stop uploads.
class IngestClient {
  IngestClient(this._cfg, this._api, {Dio? dio}) : _dio = dio ?? appDio();

  final AppConfig _cfg;
  final ApiClient _api;
  final Dio _dio;

  /// `POST /me/ingest-token` with the sign-in token: a new ingest token for this account; its old one stops at once.
  /// Throws like [ApiClient.send]: AuthExpired (401), AccountMissing (403), ApiStatus (429…), NetworkError.
  // ponytail: the answer's `url` is ignored, uploads go to `<API_URL>/ingest` (the same place); store it if they differ.
  Future<String> newToken() async =>
      (await _api.send('POST', '/me/ingest-token')
              as Map<String, dynamic>)['token']
          as String;

  /// `POST /mqtt-pass` with the ingest token: the live broker's 15-minute pass (travel-heatmap chapter 23), or null
  /// (offline, server error: try later). Throws [TokenRefused] on 401. Never logged.
  Future<String?> mqttPass(String token) async {
    try {
      final res = await _dio.post<dynamic>(
        '${_cfg.api}/mqtt-pass',
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          validateStatus: (_) => true,
        ),
      );
      if (res.statusCode == 401) throw const TokenRefused();
      final data = res.data;
      return res.statusCode == 200 && data is Map && data['pass'] is String
          ? data['pass'] as String
          : null;
    } on DioException {
      return null;
    }
  }

  Future<IngestResult> send(
    String token,
    List<Fix> fixes,
    String deviceId,
  ) async {
    try {
      final res = await _dio.post<dynamic>(
        '${_cfg.api}/ingest',
        data: overlandBatch(fixes, deviceId),
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          contentType: Headers.jsonContentType,
          sendTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
          validateStatus: (_) => true,
        ),
      );
      final data = res.data;
      return switch (res.statusCode) {
        200 when data is Map && data['result'] == 'ok' =>
          data.containsKey('runningTrip') && data['runningTrip'] == null
              ? IngestResult.tripOver
              : IngestResult.ok,
        401 => IngestResult.unauthorized,
        400 => IngestResult.rejected,
        _ => IngestResult.retry,
      };
    } on DioException {
      return IngestResult.retry;
    }
  }
}

final ingestClientProvider = Provider<IngestClient>(
  (ref) =>
      IngestClient(ref.watch(appConfigProvider), ref.watch(apiClientProvider)),
);
