import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Like `backgroundSafeStorage`, but never part of a backup: an id restored onto a second iPhone would make the two
/// look like one phone.
const thisPhoneStorage = FlutterSecureStorage(
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);

/// This phone's id for the server (one phone per account, travel-heatmap chapter 17 §15): random, made at the first
/// start, no part of it says anything about the phone. Never logged.
class PhoneId {
  PhoneId([this._store = thisPhoneStorage]);

  static const _key = 'findme.phone';
  final FlutterSecureStorage _store;
  Future<String?>? _id;

  /// Null: not readable now (an iPhone not unlocked since it started, storage trouble). Asked again next time.
  Future<String?> get() async {
    final id = await (_id ??= _load());
    if (id == null) _id = null;
    return id;
  }

  Future<String?> _load() async {
    try {
      final saved = await _store.read(key: _key);
      if (saved != null) return saved;
    } on PlatformException {
      // iPhone: locked, the id is still there. Android: a backup restored without its key, so this is a new phone.
      if (defaultTargetPlatform == TargetPlatform.iOS) return null;
    }
    final r = Random.secure();
    final id = [
      for (var i = 0; i < 16; i++)
        r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    try {
      await _store.write(key: _key, value: id);
      return id;
    } on PlatformException {
      return null; // an id that is not kept would be another phone at the next start
    }
  }
}

final phoneIdProvider = Provider<PhoneId>((_) => PhoneId());
