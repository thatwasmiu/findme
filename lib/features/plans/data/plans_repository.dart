import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A free account's cap, until the server says otherwise.
const defaultMaxPlans = 5;

/// Your plans on the server (`GET /itineraries`, `PUT` and `DELETE /itineraries/{id}`). 400 / 409 → [PlanError]
/// with the server's reason (`limit`, `name`, `stops`, `id`).
class PlansRepository {
  PlansRepository(this._api);

  final ApiClient _api;

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    try {
      return await _api.send(method, path, body: body);
    } on ApiStatus catch (e) {
      if (e.status == 400 || e.status == 409) {
        throw PlanError(e.reason ?? 'body');
      }
      throw HttpError(e.status);
    }
  }

  String _path(String id) => '/itineraries/${Uri.encodeComponent(id)}';

  /// Your plans, newest edit first, and how many your account may keep.
  Future<({List<Plan> plans, int maxPlans})> list() async {
    final b = await _send('GET', '/itineraries') as Map<String, dynamic>;
    final limits = b['limits'] as Map<String, dynamic>?;
    return (
      plans: [
        for (final p in b['itineraries'] as List<dynamic>)
          Plan.fromJson(p as Map<String, dynamic>),
      ],
      maxPlans: (limits?['plans'] as num?)?.toInt() ?? defaultMaxPlans,
    );
  }

  /// Creates the plan or replaces it (same id).
  Future<void> put(Plan p) => _send('PUT', _path(p.id), {
    'name': p.name,
    'stops': [for (final s in p.stops) s.toJson()],
  });

  Future<void> delete(String id) => _send('DELETE', _path(id));
}

final plansRepositoryProvider = Provider<PlansRepository>(
  (ref) => PlansRepository(ref.watch(apiClientProvider)),
);
