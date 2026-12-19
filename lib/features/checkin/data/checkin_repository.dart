import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/checkin/domain/streak.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How a check-in was made: the Check in button (a point in your trail) or a picture added to a pin.
enum CheckinSource { here, pin }

/// The check-in service on Google Cloud (travel-heatmap `checkin/`), called with the same Cognito access token as
/// the AWS API. Every call says the phone's zone ([zoneOf]) and the app's language.
class CheckinRepository {
  CheckinRepository(this._api, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final ApiClient _api;
  final DateTime Function() _now;

  String get _tz => zoneOf(_now());

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on ApiStatus catch (e) {
      throw HttpError(e.status);
    }
  }

  /// A check-in now; `counted` is false when today had one already.
  Future<({Streak streak, bool counted})> checkIn(CheckinSource source) =>
      _call(() async {
        final j =
            await _api.send(
                  'POST',
                  '/checkins',
                  body: {
                    'source': source.name,
                    'tz': _tz,
                    'lang': currentLang.name,
                  },
                )
                as Map<String, dynamic>;
        return (streak: Streak.fromJson(j), counted: j['counted'] == true);
      });

  Future<Streak> me() => _call(
    () async => Streak.fromJson(
      await _api.send('GET', '/me', query: {'tz': _tz}) as Map<String, dynamic>,
    ),
  );

  /// Zone and language, and when given this phone's push token (reminders go to it) or the reminder hour
  /// ([remind] = true with [hour] null turns it off).
  Future<Streak> settings({
    String? token,
    TargetPlatform? platform,
    bool remind = false,
    int? hour,
  }) => _call(
    () async => Streak.fromJson(
      await _api.send(
            'PUT',
            '/me',
            body: {
              'tz': _tz,
              'lang': currentLang.name,
              if (remind) 'remindHour': hour,
              if (token != null)
                'device': {
                  'token': token,
                  'platform': platform == TargetPlatform.iOS
                      ? 'ios'
                      : 'android',
                },
            },
          )
          as Map<String, dynamic>,
    ),
  );

  /// Sign-out: this phone gets no more reminders.
  Future<void> dropDevice(String token) =>
      _call(() => _api.send('DELETE', '/me/devices', body: {'token': token}));

  /// Deleting the account: the service forgets every day and the streak.
  Future<void> forget() => _call(() => _api.send('DELETE', '/me'));
}

/// Null when the build has no `CHECKIN_URL`: no check-ins at all.
final checkinRepositoryProvider = Provider<CheckinRepository?>((ref) {
  final cfg = ref.watch(appConfigProvider);
  final base = cfg.checkin;
  if (base == null) return null;
  final service = AppConfig(
    apiUrl: '$base/v1',
    authority: cfg.authority,
    clientId: cfg.clientId,
    webOrigin: cfg.webOrigin,
  );
  return CheckinRepository(
    ApiClient(service, ref.watch(authRepositoryProvider).getAccessToken),
  );
});
