import 'dart:async';
import 'dart:convert';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/nearby/data/nearby_notifier.dart';
import 'package:findme/features/nearby/data/nearby_store.dart';
import 'package:findme/features/nearby/domain/nearby.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Nearby buzz (guide 27): the friends you switched on in 👥 are read on the live connection while your own Live is
/// on; when one comes within 500 m, one notification ("Minh is nearby, about 300 m away"). Everything happens on
/// this phone: the broker already lets you read friends who share live with you, and no server learns anything new.
/// No Live on your side, or none on theirs: no buzz.
class NearbyWatch implements FriendWatch {
  NearbyWatch(
    this._store,
    this._notifier, {
    NearbyRule? rule,
    DateTime Function()? now,
  }) : _rule = rule ?? NearbyRule(),
       _now = now ?? DateTime.now {
    unawaited(_load());
  }

  final NearbyStore _store;
  final NearbyNotifier _notifier;
  final NearbyRule _rule;
  final DateTime Function() _now;

  /// id → name, as switched on in 👥.
  Map<String, String> _friends = {};
  void Function()? _changed;

  /// Resolves once the switched-on friends are read from the phone.
  late final Future<void> ready = _loaded.future;
  final _loaded = Completer<void>();

  Future<void> _load() async {
    final saved = await _store.read();
    // A switch flipped before the read finished wins over what was saved.
    if (!_loaded.isCompleted) {
      _friends = {...saved, ..._friends};
      _loaded.complete();
      _changed?.call();
    }
  }

  @override
  Set<String> get ids => _friends.keys.toSet();

  @override
  void listen(void Function()? f) => _changed = f;

  bool watching(String id) => _friends.containsKey(id);

  /// The 👥 switch. Names are refreshed here too (a friend may rename themselves).
  Future<void> set(String id, String name, {required bool on}) async {
    await ready;
    final next = {..._friends};
    if (on) {
      next[id] = name;
    } else {
      next.remove(id);
      _rule.forget(id);
    }
    _friends = next;
    _changed?.call();
    await _store.write(next);
  }

  /// Friends who are gone (removed, or no longer sharing live) drop out; others get their current name.
  Future<void> sync(Map<String, String> current) async {
    await ready;
    final next = {
      for (final id in _friends.keys)
        if (current.containsKey(id)) id: current[id]!,
    };
    if (mapEquals(next, _friends)) return;
    for (final id in _friends.keys) {
      if (!next.containsKey(id)) _rule.forget(id);
    }
    _friends = next;
    _changed?.call();
    await _store.write(next);
  }

  /// Sign-out: nobody is watched, and the phone forgets the list.
  Future<void> clear() async {
    _friends.keys.forEach(_rule.forget);
    _friends = {};
    _changed?.call();
    await _store.clear();
  }

  @override
  void ownFix(Fix f) => _tell(
    _rule.me(f.lat, f.lon, f.at.toUtc(), acc: f.acc, now: _now().toUtc()),
  );

  @override
  void friendMessage(String id, String payload) {
    if (!_friends.containsKey(id)) return;
    if (payload.isEmpty) return _rule.forget(id); // they turned Live off
    Map<String, dynamic>? j;
    try {
      final v = jsonDecode(payload);
      j = v is Map<String, dynamic> ? v : null;
    } on Object {
      j = null;
    }
    final p = readLive(j);
    if (p == null) return;
    _tell(
      _rule.friend(id, p.lat, p.lon, p.at, acc: p.acc, now: _now().toUtc()),
    );
  }

  void _tell(List<String> ids) {
    for (final id in ids) {
      final name = _friends[id];
      final d = _rule.distanceTo(id);
      if (name == null || d == null) continue;
      unawaited(
        _notifier.show(
          id: id,
          title: s.nearbyTitle(name),
          body: s.nearbyBody(name, roundedM(d)),
        ),
      );
    }
  }
}

final nearbyWatchProvider = Provider<NearbyWatch>(
  (ref) => NearbyWatch(
    ref.watch(nearbyStoreProvider),
    ref.watch(nearbyNotifierProvider),
  ),
);
