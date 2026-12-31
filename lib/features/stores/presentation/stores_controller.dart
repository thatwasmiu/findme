import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/stores/data/stores_cache.dart';
import 'package:findme/features/stores/data/stores_repository.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Back in the app, the list is read again when the last good read is this old.
const storesEvery = Duration(minutes: 10);

/// The stores on the map: the kept list at once, then the server's. Any failure keeps what is shown and says nothing
/// (an older server has no stores at all).
class StoresController extends Notifier<List<MapStore>> {
  int _seq = 0; // a read from before a sign-out must not land after it
  DateTime? _readAt;
  bool _reading = false;

  @override
  List<MapStore> build() {
    final signedIn = ref.watch(signedInProvider);
    _seq++;
    _readAt = null;
    _reading = false;
    if (signedIn) unawaited(Future.microtask(_start));
    return const [];
  }

  bool _gone(int mine) => !ref.mounted || mine != _seq;

  Future<void> _start() async {
    if (!ref.mounted) return;
    final mine = _seq;
    final kept = await ref.read(storesCacheProvider).read();
    if (_gone(mine)) return;
    state = kept;
    await _read();
  }

  Future<void> _read() async {
    if (_reading) return;
    _reading = true;
    final mine = _seq;
    try {
      final stores = await ref.read(storesRepositoryProvider).list();
      if (_gone(mine)) return;
      state = stores;
      _readAt = ref.read(nowProvider)();
      await ref.read(storesCacheProvider).write(stores);
    } on AppError {
      // Offline, or the server is away: the list stays, and the next return tries again.
    } finally {
      if (!_gone(mine)) _reading = false;
    }
  }

  /// Back in the app.
  void resumed() {
    if (!ref.read(signedInProvider)) return;
    final at = _readAt;
    if (at != null && ref.read(nowProvider)().difference(at) < storesEvery) {
      return;
    }
    unawaited(_read());
  }
}

final storesControllerProvider =
    NotifierProvider<StoresController, List<MapStore>>(StoresController.new);
