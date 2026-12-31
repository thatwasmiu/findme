import 'dart:convert';

import 'package:findme/features/stores/domain/map_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The last list of stores, kept on the phone: on the map at once, and without signal.
abstract interface class StoresCache {
  Future<List<MapStore>> read();
  Future<void> write(List<MapStore> stores);
  Future<void> clear();
}

class SharedStoresCache implements StoresCache {
  static const _key = 'findme.stores';

  Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  @override
  Future<List<MapStore>> read() async {
    try {
      return parseStores(jsonDecode((await _p).getString(_key) ?? 'null'));
    } on Object {
      return []; // a bad value reads as nothing kept
    }
  }

  @override
  Future<void> write(List<MapStore> stores) async {
    await (await _p).setString(
      _key,
      jsonEncode({
        'stores': [for (final s in stores) s.toJson()],
      }),
    );
  }

  @override
  Future<void> clear() async {
    await (await _p).remove(_key);
  }
}

final storesCacheProvider = Provider<StoresCache>((_) => SharedStoresCache());
