import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/together/domain/together.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Together moments (travel-heatmap chapter 32): `POST /friends/{id}/together`, `GET /friends/together`.
class TogetherRepository {
  TogetherRepository(this._api);

  final ApiClient _api;

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    try {
      return await _api.send(method, path, body: body);
    } on ApiStatus catch (e) {
      if (e.status == 400 || e.status == 404) {
        throw FriendError(e.reason ?? 'not found');
      }
      throw HttpError(e.status);
    }
  }

  Future<TogetherState> load() async => TogetherState.fromJson(
    await _send('GET', '/friends/together') as Map<String, dynamic>,
  );

  /// Your tap on [id]: keeps the moment if they asked within 30 minutes, else asks them (one nudge per 10 minutes).
  /// [lat]/[lon]: where you are, if the phone knows (the server keeps about 11 m).
  Future<TapResult> tap(String id, {double? lat, double? lon}) async {
    final b = await _send(
      'POST',
      '/friends/${Uri.encodeComponent(id)}/together',
      {
        if (lat != null && lon != null) 'at': {'lat': lat, 'lon': lon},
      },
    ) as Map<String, dynamic>;
    return (
      moment: Moment.fromJson(b['moment']),
      asked: DateTime.tryParse('${b['asked'] ?? ''}'),
    );
  }
}

final togetherRepositoryProvider = Provider<TogetherRepository>(
  (ref) => TogetherRepository(ref.watch(apiClientProvider)),
);
