import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/plans/data/plan_store.dart';
import 'package:findme/features/plans/data/plans_repository.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Your plans, the one shown on the map ([open]), and what still has to reach the server.
class PlansState {
  const PlansState({
    this.plans = const [],
    this.open,
    this.dirty = const {},
    this.deleted = const {},
    this.maxPlans = defaultMaxPlans,
    this.error,
  });

  final List<Plan> plans;
  final String? open;
  final Set<String> dirty;
  final Set<String> deleted;
  final int maxPlans;

  /// The last thing that could not be done: `limit` (too many plans), `stops` (too many stops), or a server reason.
  final String? error;

  Plan? get openPlan => plans.where((p) => p.id == open).firstOrNull;
  Plan? byId(String id) => plans.where((p) => p.id == id).firstOrNull;

  /// Not on the server yet (made or changed offline).
  bool waiting(String id) => dirty.contains(id);

  PlansState copyWith({
    List<Plan>? plans,
    String? Function()? open,
    Set<String>? dirty,
    Set<String>? deleted,
    int? maxPlans,
    String? Function()? error,
  }) => PlansState(
    plans: plans ?? this.plans,
    open: open == null ? this.open : open(),
    dirty: dirty ?? this.dirty,
    deleted: deleted ?? this.deleted,
    maxPlans: maxPlans ?? this.maxPlans,
    error: error == null ? this.error : error(),
  );
}

/// Plan pins: every change shows at once, is kept on the phone, then goes to the server (again on the next refresh
/// when the phone was offline). The server's list wins for everything not changed here.
class PlansController extends Notifier<PlansState> {
  int _seq = 0; // a read from before a sign-out must not land after it
  String? _who;
  bool _syncing = false;
  bool _again = false;

  @override
  PlansState build() {
    final signedIn = ref.watch(signedInProvider);
    _seq++;
    _who = null;
    if (signedIn) unawaited(Future.microtask(_load));
    return const PlansState();
  }

  PlanStore get _store => ref.read(planStoreProvider);
  PlansRepository get _repo => ref.read(plansRepositoryProvider);

  Future<void> _load() async {
    final mine = _seq;
    final who = subOf(
      await ref.read(authRepositoryProvider).getAccessToken() ?? '',
    );
    if (mine != _seq || !ref.mounted || who == null) return;
    _who = who;
    final kept = await _store.read(who);
    if (mine != _seq || !ref.mounted) return;
    if (kept != null) {
      state = state.copyWith(
        plans: kept.plans,
        open: () => kept.open,
        dirty: kept.dirty,
        deleted: kept.deleted,
      );
    }
    await sync();
  }

  Future<void> _save() async {
    final who = _who;
    if (who == null) return;
    await _store.write(who, (
      plans: state.plans,
      dirty: state.dirty,
      deleted: state.deleted,
      open: state.open,
    ));
  }

  /// Sends what changed here, then reads the server's list. Offline: everything stays waiting for the next try.
  Future<void> sync() async {
    if (_who == null) return;
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    final mine = _seq;
    try {
      do {
        _again = false;
        await _push(mine);
        if (mine != _seq || !ref.mounted) return;
        final got = await _repo.list();
        if (mine != _seq || !ref.mounted) return;
        // The server's plans, except those deleted here; plans changed here keep this phone's version.
        final local = {for (final p in state.plans) p.id: p};
        final merged = [
          for (final p in got.plans)
            if (!state.deleted.contains(p.id))
              if (state.dirty.contains(p.id)) local[p.id]! else p,
          for (final p in state.plans)
            if (state.dirty.contains(p.id) &&
                !got.plans.any((x) => x.id == p.id))
              p,
        ];
        state = state.copyWith(
          plans: merged,
          maxPlans: got.maxPlans,
          open: () => merged.any((p) => p.id == state.open) ? state.open : null,
        );
        await _save();
      } while (_again && mine == _seq && ref.mounted);
    } on AppError {
      // Offline or the server is away: kept on the phone, sent next time.
    } finally {
      _syncing = false;
    }
  }

  Future<void> _push(int mine) async {
    for (final id in [...state.deleted]) {
      await _repo.delete(
        id,
      ); // a network error stops here and keeps the rest waiting
      if (mine != _seq || !ref.mounted) return;
      state = state.copyWith(deleted: {...state.deleted}..remove(id));
    }
    for (final id in [...state.dirty]) {
      final p = state.byId(id);
      if (p != null) {
        try {
          await _repo.put(p);
        } on PlanError catch (e) {
          // Refused for good (over the limit, a bad field): not sent again. The next read drops it if the server
          // never had it.
          state = state.copyWith(error: () => e.code);
        }
      }
      if (mine != _seq || !ref.mounted) return;
      // Changed again while it was being sent: it stays waiting, and the next round sends the newer one.
      if (identical(state.byId(id), p)) {
        state = state.copyWith(dirty: {...state.dirty}..remove(id));
      } else {
        _again = true;
      }
    }
    await _save();
  }

  void _commit(Plan p, {bool open = false}) {
    final has = state.plans.any((x) => x.id == p.id);
    state = state.copyWith(
      plans: has
          ? [
              for (final x in state.plans)
                if (x.id == p.id) p else x,
            ]
          : [p, ...state.plans],
      dirty: {...state.dirty, p.id},
      open: open ? () => p.id : null,
      error: () => null,
    );
    unawaited(_save().then((_) => sync()));
  }

  /// A new plan, shown on the map. null when your account already keeps as many as it may (`error` = `limit`).
  Plan? create(String name) {
    if (state.plans.length >= state.maxPlans) {
      state = state.copyWith(error: () => 'limit');
      return null;
    }
    final p = Plan(id: newPlanId(), name: name);
    _commit(p, open: true);
    return p;
  }

  void rename(String id, String name) {
    final p = state.byId(id);
    if (p != null && name.isNotEmpty) _commit(p.copyWith(name: name));
  }

  void delete(String id) {
    state = state.copyWith(
      plans: [
        for (final p in state.plans)
          if (p.id != id) p,
      ],
      dirty: {...state.dirty}..remove(id),
      deleted: {...state.deleted, id},
      open: state.open == id ? () => null : null,
    );
    unawaited(_save().then((_) => sync()));
  }

  /// Shows the plan on the map (null: none).
  void show(String? id) {
    state = state.copyWith(open: () => id);
    unawaited(_save());
  }

  /// Adds a stop at the end of its day's stops; false when the plan is full (`error` = `stops`).
  bool addStop(String planId, PlanStop stop) {
    final p = state.byId(planId);
    if (p == null) return false;
    if (p.stops.length >= maxPlanStops) {
      state = state.copyWith(error: () => 'stops');
      return false;
    }
    // After the last stop of the same day or an earlier one, so the day's line ends at the new stop.
    final at = p.stops.lastIndexWhere((s) => s.day <= stop.day) + 1;
    _commit(p.copyWith(stops: [...p.stops]..insert(at, stop)), open: true);
    return true;
  }

  void updateStop(String planId, PlanStop stop) {
    final p = state.byId(planId);
    if (p == null) return;
    final old = p.stops.where((s) => s.id == stop.id).firstOrNull;
    if (old == null) return;
    if (old.day == stop.day) return _commit(p.replaceStop(stop));
    // Moved to another day: it goes last on that day.
    final rest = p.removeStop(stop.id).stops;
    final at = rest.lastIndexWhere((s) => s.day <= stop.day) + 1;
    _commit(p.copyWith(stops: [...rest]..insert(at, stop)));
  }

  void removeStop(String planId, String stopId) {
    final p = state.byId(planId);
    if (p != null) _commit(p.removeStop(stopId));
  }

  void moveStop(String planId, String stopId, int by) {
    final p = state.byId(planId);
    if (p == null) return;
    final next = p.moveStop(stopId, by);
    if (!identical(next, p)) _commit(next);
  }

  void clearError() => state = state.copyWith(error: () => null);

  /// Back in the app: send what waits and read the server's list.
  void resumed() => unawaited(sync());
}

final plansControllerProvider = NotifierProvider<PlansController, PlansState>(
  PlansController.new,
);
