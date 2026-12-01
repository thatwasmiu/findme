import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Your named trips (port of the web's trips calls in `api.ts`). 400 / 404 / 409 → [TripError] with the server's
/// reason (`running`, `name`, `window`, `links`, `end`, `not found`).
class TripsRepository {
  TripsRepository(this._api);

  final ApiClient _api;

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    try {
      return await _api.send(method, path, body: body);
    } on ApiStatus catch (e) {
      if (e.status == 400 || e.status == 404 || e.status == 409) {
        throw TripError(e.reason ?? 'body');
      }
      throw HttpError(e.status);
    }
  }

  TripView _trip(Object? j) => TripView.fromJson(j! as Map<String, dynamic>);

  Future<List<TripView>> list() async {
    final b = await _send('GET', '/trips') as Map<String, dynamic>;
    return [for (final t in b['trips'] as List<dynamic>) _trip(t)];
  }

  /// Start now (only the phone records): [p]'s end, the trip goes onto [links]. [at]: when it was started, for a
  /// start made offline and sent later (the window starts then).
  Future<TripView> start(
    TripPreset p, {
    required String name,
    List<String> links = const [],
    DateTime? at,
    List<String> friends = const [],
  }) async => _trip(
    await _send('POST', '/trips', {
      'name': name,
      'start': p.key,
      if (links.isNotEmpty) 'links': links,
      if (friends.isNotEmpty) 'friends': friends,
      if (at != null) 'at': isoMs(at),
    }),
  );

  /// A finished stretch of points you already recorded.
  Future<TripView> fromHistory(
    String name,
    DateTime from,
    DateTime until, {
    List<String> links = const [],
    List<String> friends = const [],
  }) async => _trip(
    await _send('POST', '/trips', {
      'name': name,
      'from': isoMs(from),
      'until': isoMs(until),
      if (links.isNotEmpty) 'links': links,
      if (friends.isNotEmpty) 'friends': friends,
    }),
  );

  Future<TripView> rename(String id, String name) async => _trip(
    await _send('PATCH', '/trips/${Uri.encodeComponent(id)}', {'name': name}),
  );

  Future<TripView> end(String id) async => _trip(
    await _send('PATCH', '/trips/${Uri.encodeComponent(id)}', {'end': true}),
  );

  Future<void> delete(String id) =>
      _send('DELETE', '/trips/${Uri.encodeComponent(id)}');
}

final tripsRepositoryProvider = Provider<TripsRepository>(
  (ref) => TripsRepository(ref.watch(apiClientProvider)),
);
