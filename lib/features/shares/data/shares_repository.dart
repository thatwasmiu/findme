import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Share links: create, list, edit, revoke (port of the share functions in the web's `api.ts`).
class SharesRepository {
  SharesRepository(this._api);

  final ApiClient _api;

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    try {
      return await _api.send(method, path, body: body);
    } on ApiStatus catch (e) {
      // 400: a refused field; 409 `limit`: the plan's link limit.
      if (e.status == 400 || e.status == 409) {
        throw ShareInvalid(e.reason ?? 'body');
      }
      throw HttpError(e.status);
    }
  }

  Future<Share> create({
    required String label,
    required String expiresAt,
    List<String> trips = const [],
    bool pins = false,
    bool bag = false,
    bool notes = false,
    bool calls = false,
  }) async => Share.fromJson(
    await _send('POST', '/shares', {
      'label': label,
      'expiresAt': expiresAt,
      if (trips.isNotEmpty) 'trips': trips,
      if (pins) 'pins': true,
      if (bag) 'bag': true,
      if (notes) 'notes': true,
      if (calls) 'calls': true,
    }) as Map<String, dynamic>,
  );

  Future<List<Share>> list() async {
    final b = await _send('GET', '/shares') as Map<String, dynamic>;
    return [
      for (final s in b['shares'] as List<dynamic>)
        Share.fromJson(s as Map<String, dynamic>),
    ];
  }

  /// A live link: a new expiry, its trips, shared photos, the bag, notes and/or calls on/off.
  Future<Share> edit(
    String id, {
    String? expiresAt,
    List<String>? trips,
    bool? pins,
    bool? bag,
    bool? notes,
    bool? calls,
  }) async => Share.fromJson(
    await _send('PATCH', '/shares/${Uri.encodeComponent(id)}', {
      'expiresAt': ?expiresAt,
      'trips': ?trips,
      'pins': ?pins,
      'bag': ?bag,
      'notes': ?notes,
      'calls': ?calls,
    }) as Map<String, dynamic>,
  );

  Future<void> revoke(String id) =>
      _send('DELETE', '/shares/${Uri.encodeComponent(id)}');
}

final sharesRepositoryProvider = Provider<SharesRepository>(
  (ref) => SharesRepository(ref.watch(apiClientProvider)),
);
