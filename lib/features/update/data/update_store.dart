import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The build whose update box was last declined, and when: kept on this phone so "Not now" is not asked again at
/// every start (guide 28).
abstract interface class UpdateStore {
  Future<({int versionCode, DateTime at})?> declined();
  Future<void> saveDeclined(int versionCode, DateTime at);
}

class SharedUpdateStore implements UpdateStore {
  static const _key =
      'findme.updateDeclined'; // "<version code>:<ms since epoch>"

  Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  @override
  Future<({int versionCode, DateTime at})?> declined() async {
    try {
      final parts = ((await _p).getString(_key) ?? '').split(':');
      if (parts.length != 2) return null;
      final code = int.tryParse(parts[0]);
      final ms = int.tryParse(parts[1]);
      if (code == null || ms == null) return null;
      return (versionCode: code, at: DateTime.fromMillisecondsSinceEpoch(ms));
    } on Object {
      return null; // a bad value: ask again
    }
  }

  @override
  Future<void> saveDeclined(int versionCode, DateTime at) async {
    try {
      await (await _p).setString(
        _key,
        '$versionCode:${at.millisecondsSinceEpoch}',
      );
    } on Object {
      // storage trouble: the box may come back at the next start
    }
  }
}

final updateStoreProvider = Provider<UpdateStore>((_) => SharedUpdateStore());
