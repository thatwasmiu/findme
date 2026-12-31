import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The stores on the map (`GET /stores`): the same for everyone signed in.
class StoresRepository {
  StoresRepository(this._api);

  final ApiClient _api;

  Future<List<MapStore>> list() async =>
      parseStores(await _api.send('GET', '/stores'));
}

final storesRepositoryProvider = Provider<StoresRepository>(
  (ref) => StoresRepository(ref.watch(apiClientProvider)),
);
