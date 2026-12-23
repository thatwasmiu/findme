import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The friends you asked to be told about when they come near (guide 27), with their names for the notification:
/// kept on this phone only. The tracker runs without a session, so the names cannot be fetched when one is needed.
abstract interface class NearbyStore {
  Future<Map<String, String>> read();
  Future<void> write(Map<String, String> friends);

  /// Forget it (another account may sign in next).
  Future<void> clear();
}

class SharedNearbyStore implements NearbyStore {
  static const _key = 'findme.nearby';

  Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  @override
  Future<Map<String, String>> read() async {
    try {
      final j = jsonDecode((await _p).getString(_key) ?? '{}');
      if (j is! Map) return {};
      return {
        for (final e in j.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      };
    } on Object {
      return {}; // a bad value reads as nobody
    }
  }

  @override
  Future<void> write(Map<String, String> friends) async {
    try {
      await (await _p).setString(_key, jsonEncode(friends));
    } on Object {
      // storage trouble: the list holds until the app restarts
    }
  }

  @override
  Future<void> clear() async {
    try {
      await (await _p).remove(_key);
    } on Object {
      // storage trouble: nothing to forget, or nothing we can do
    }
  }
}

final nearbyStoreProvider = Provider<NearbyStore>((_) => SharedNearbyStore());
