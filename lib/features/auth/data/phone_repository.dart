import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One phone per account (`POST /me/phone`, travel-heatmap chapter 17 §15). The API client sends this phone's id.
class PhoneRepository {
  PhoneRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>?> _post(Map<String, Object> body) async {
    try {
      return await _api.send('POST', '/me/phone', body: body)
          as Map<String, dynamic>?;
    } on ApiStatus catch (e) {
      throw AuthError(
        e.reason ??
            (e.status == 429
                ? 'TooManyRequestsException' // the gateway's own limit
                : 'HTTP ${e.status}'),
      );
    }
  }

  /// Makes this the account's phone. Null: done. Else another phone is, and this is the (masked) address a code
  /// would go to; nothing has been sent yet.
  Future<String?> claim() async => (await _post(const {}))?['to'] as String?;

  /// Emails a 6-digit code (15 minutes; 4 emails a day per address, sign-up's included).
  Future<void> sendCode() => _post({'send': true, 'lang': currentLang.name});

  /// Moves the account to this phone. The other one stops recording at once.
  Future<void> confirm(String code) => _post({'code': code.trim()});
}

final phoneRepositoryProvider = Provider<PhoneRepository>(
  (ref) => PhoneRepository(ref.watch(apiClientProvider)),
);
