import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `PUT` / `DELETE /me/push`: which phones get this account's pushes.
class PushRepository {
  PushRepository(this._api);

  final ApiClient _api;

  /// This phone gets the signed-in account's pushes (and no one else's), in the app's language (`lang`). [calls]: it can
  /// ring (guide 29); the server rings no phone that did not say so.
  Future<void> register(
    String token,
    TargetPlatform platform, {
    bool calls = false,
  }) async {
    try {
      await _api.send(
        'PUT',
        '/me/push',
        body: {
          'token': token,
          'platform': platform == TargetPlatform.iOS ? 'ios' : 'android',
          'lang': currentLang.name,
          if (calls) 'calls': true,
        },
      );
    } on ApiStatus catch (e) {
      throw HttpError(e.status);
    }
  }

  /// This phone stops getting the account's pushes (sign-out).
  Future<void> unregister(String token) async {
    try {
      await _api.send('DELETE', '/me/push', body: {'token': token});
    } on ApiStatus catch (e) {
      throw HttpError(e.status);
    }
  }
}

final pushRepositoryProvider = Provider<PushRepository>(
  (ref) => PushRepository(ref.watch(apiClientProvider)),
);
