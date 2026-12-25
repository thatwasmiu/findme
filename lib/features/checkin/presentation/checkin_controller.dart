import 'dart:async';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/checkin/data/checkin_point.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/domain/streak.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the map's Check in button shows.
@immutable
class CheckinState {
  const CheckinState({
    this.streak,
    this.busy = false,
    this.problem,
    this.justCounted = false,
  });

  /// Null until the service has answered once (offline, or no check-ins in this build).
  final Streak? streak;

  /// A check-in is on its way.
  final bool busy;

  /// The last check-in failed: why (shown once under the button).
  final Object? problem;

  /// The last check-in was today's first (the button celebrates).
  final bool justCounted;

  CheckinState copyWith({
    Streak? streak,
    bool? busy,
    Object? problem,
    bool clearProblem = false,
    bool? justCounted,
  }) => CheckinState(
    streak: streak ?? this.streak,
    busy: busy ?? this.busy,
    problem: clearProblem ? null : (problem ?? this.problem),
    justCounted: justCounted ?? this.justCounted,
  );
}

/// While signed in: reads the streak, makes check-ins (the button: a point in your trail first, then the count), and
/// counts a picture added to a pin. Nothing at all when the build has no check-in service.
class CheckinController extends Notifier<CheckinState> {
  int _seq = 0; // an answer from before a sign-out must not land after it

  CheckinRepository? get _repo => ref.read(checkinRepositoryProvider);

  @override
  CheckinState build() {
    final signedIn = ref.watch(signedInProvider);
    ref.watch(checkinRepositoryProvider);
    _seq++;
    if (signedIn && _repo != null) unawaited(Future.microtask(refresh));
    return const CheckinState();
  }

  /// The streak again (app opened, back from the background). Quiet on failure.
  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    final mine = _seq;
    try {
      final st = await repo.me();
      if (mine == _seq && ref.mounted) state = state.copyWith(streak: st);
    } on Object catch (e, st) {
      reportQuiet('checkin: refresh failed', e, st);
    }
  }

  /// The Check in button: your position goes to your trail, then today's check-in is counted.
  Future<void> checkIn() async {
    final repo = _repo;
    if (repo == null || state.busy) return;
    final mine = _seq;
    state = state.copyWith(busy: true, clearProblem: true, justCounted: false);
    try {
      await ref.read(checkinPointProvider).send();
      final r = await repo.checkIn(CheckinSource.here);
      if (mine != _seq || !ref.mounted) return;
      state = CheckinState(streak: r.streak, justCounted: r.counted);
    } on AuthExpired {
      if (mine != _seq || !ref.mounted) return;
      state = state.copyWith(busy: false);
      ref.read(authControllerProvider.notifier).expired();
    } on Object catch (e) {
      if (mine != _seq || !ref.mounted) return;
      state = state.copyWith(busy: false, problem: e);
    }
  }

  /// A picture was added to a pin: that counts too. Never throws; a failure only leaves the streak as it was.
  Future<void> pinPicture() async {
    final repo = _repo;
    if (repo == null) return;
    final mine = _seq;
    try {
      final r = await repo.checkIn(CheckinSource.pin);
      if (mine == _seq && ref.mounted) {
        state = state.copyWith(streak: r.streak, justCounted: r.counted);
      }
    } on Object catch (e, st) {
      reportQuiet('checkin: pin check-in failed', e, st);
    }
  }

  /// The reminder hour (null = off). Rethrows so the setting can say it did not save.
  Future<void> setReminder(int? hour) async {
    final repo = _repo;
    if (repo == null) return;
    final st = await repo.settings(remind: true, hour: hour);
    if (ref.mounted) state = state.copyWith(streak: st);
  }

  /// The celebration was shown.
  void seen() {
    if (state.justCounted) state = state.copyWith(justCounted: false);
  }
}

final checkinControllerProvider =
    NotifierProvider<CheckinController, CheckinState>(CheckinController.new);
