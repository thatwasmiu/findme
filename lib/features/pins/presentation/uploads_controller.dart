import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart' show CancelToken;
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/data/upload_channel.dart';
import 'package:findme/features/pins/data/upload_store.dart';
import 'package:findme/features/pins/domain/pending_photo.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sends your pin photos one after the other, whatever is on screen. They wait on the phone ([UploadStore]) until Look
/// Back has them: a lost connection, a closed app or a restart only delays them, and each goes on from where it
/// stopped. A photo Look Back refuses stays, with the reason, until the person tries again or throws it away.
///
/// Only the signed-in account's photos are seen and sent. Signing out leaves them on the phone for that account.
class UploadsController extends Notifier<Uploads> {
  UploadsController({this.headless = false});

  /// Run by Android's worker, without a screen: it already waits for us, so it is not asked for again.
  final bool headless;

  int _seq = 0; // work from before a sign-out must not go on after it

  /// Everything runs in here, one after the other: never two senders for one photo.
  Future<void> _work = Future.value();

  CancelToken? _stop; // the photo on its way
  Timer? _again;
  int _misses = 0;
  Future<void> _counting = Future.value(); // the last check-in on its way
  bool _due = false; // a round is queued and has not started

  /// Taken at the sign-in: an answer that comes after a sign-out can still be written down.
  late Future<UploadStore> _store;

  UploadChannel get _channel => ref.read(uploadChannelProvider);

  @override
  Uploads build() {
    final signedIn = ref.watch(signedInProvider);
    final mine = ++_seq;
    ref.onDispose(() {
      _seq++;
      _stop?.cancel();
      _again?.cancel();
    });
    _misses = 0;
    _channel.onGo(send);
    _store = ref.read(uploadStoreProvider.future);
    if (signedIn) {
      _queue(() => _open(mine));
    } else if (ref.read(authControllerProvider) != AuthPhase.loading) {
      // Signed out. (Still finding out: a worker Android has planned must stay planned.)
      unawaited(Future.microtask(() => _channel.settled(left: false)));
    }
    return const Uploads();
  }

  void _queue(Future<void> Function() job) => _work = _work.then((_) async {
    try {
      await job();
    } on Object catch (e, st) {
      reportQuiet('uploads: stopped', e, st);
    }
  });

  bool _gone(int mine) => mine != _seq || !ref.mounted;

  /// What was left from before.
  Future<void> _open(int mine) async {
    if (_gone(mine)) return;
    final store = await _store;
    final who = await ref.read(authRepositoryProvider).account();
    if (who == null || _gone(mine)) return;
    final kept = await store.read(who);
    if (_gone(mine)) return;
    final now = {for (final p in state.photos) p.id};
    state = state.copyWith(
      photos: [
        for (final p in kept)
          if (!now.contains(p.id)) p,
        ...state.photos,
      ],
    );
    if (!headless && _next() != null) unawaited(_channel.wanted());
    send();
  }

  /// A photo just taken: for a new pin at [at], or for [pin]. Done when the phone keeps it; sending goes on by itself.
  Future<void> add(PinFile file, {PinInput? at, Pin? pin}) async {
    final mine = _seq;
    final who = await ref.read(authRepositoryProvider).account();
    if (who == null) throw const AuthExpired();
    final id = _newId();
    final photo = await (await _store).add(
      file,
      (path) => PendingPhoto(
        id: id,
        who: who,
        path: path,
        name: file.name,
        takenAt: DateTime.now().toUtc().toIso8601String(),
        lat: pin?.lat ?? at!.lat,
        lon: pin?.lon ?? at!.lon,
        placeName: pin == null ? at!.name : pin.name,
        note: at?.note,
        pinId: pin?.id,
        ownPin: pin == null,
      ),
    );
    if (_gone(mine)) return; // signed out meanwhile: it waits for this account
    if (state.photos.every((p) => p.id != id)) {
      state = state.copyWith(photos: [...state.photos, photo]);
    }
    unawaited(_channel.wanted());
    send();
  }

  /// Send what waits, now.
  void send() {
    _misses = 0;
    if (_due) return; // the round that is about to start takes everything
    _due = true;
    final mine = _seq;
    _queue(() => _drain(mine));
  }

  /// Back in the app.
  void resumed() {
    if (_next() != null) send();
  }

  /// A refused photo, once more.
  Future<void> retry(String id) async {
    final p = _find(id);
    if (p == null) return;
    await _save(p.copyWith(problem: () => null));
    unawaited(_channel.wanted());
    send();
  }

  /// Throws a photo away, and the pin made for it.
  Future<void> discard(String id) async {
    final p = _find(id);
    if (p == null) return;
    await _drop(p);
    final pin = p.pinId;
    if (!p.ownPin || pin == null) return;
    try {
      await ref.read(pinsRepositoryProvider).deletePin(pin);
    } on Object {
      // Look Back hides pins without pictures anyway.
    }
  }

  /// Deletes a pin on Look Back, and then the photos still on their way to it. Throws, with nothing lost, when Look
  /// Back could not.
  Future<void> deletePin(String pinId) async {
    final going = [
      for (final p in state.photos)
        if (p.pinId == pinId) p.id,
    ];
    await ref.read(pinsRepositoryProvider).deletePin(pinId);
    for (final id in going) {
      if (_find(id) case final p?) await _drop(p);
    }
  }

  /// The account is being deleted.
  Future<void> forget() async {
    final who = await ref.read(authRepositoryProvider).account();
    if (ref.mounted) state = const Uploads();
    _stop?.cancel();
    if (who != null) await (await _store).forget(who);
  }

  PendingPhoto? _find(String id) =>
      state.photos.where((p) => p.id == id).firstOrNull;

  /// Oldest first; one that arrived only waits for the pins list, so it goes last.
  PendingPhoto? _next() {
    final open = state.photos.where((p) => p.problem == null);
    return open.where((p) => p.mediaId == null).firstOrNull ?? open.firstOrNull;
  }

  // ponytail: strictly in order, so a photo the server keeps answering 5xx for holds up the ones behind it.
  Future<void> _drain(int mine) async {
    _due = false;
    if (_gone(mine)) return;
    _again?.cancel();
    for (var photo = _next(); photo != null; photo = _next()) {
      final sent = await _one(photo, mine);
      if (_gone(mine)) return;
      if (state.sending != null) state = state.copyWith(sending: () => null);
      if (sent || _find(photo.id) == null) continue;
      final wait = Duration(seconds: min(15 << min(_misses, 5), 300));
      _misses++;
      _again = Timer(wait, () => _queue(() => _drain(mine)));
      await _channel.settled(left: true);
      return;
    }
    _misses = 0;
    // Without a screen, Android ends this engine at once: the check-in goes first.
    await _counting.timeout(const Duration(seconds: 20), onTimeout: () {});
    if (_gone(mine)) return;
    await _channel.settled(left: false);
  }

  /// One photo, as far as it gets. False: it cannot go now, try later.
  Future<bool> _one(PendingPhoto photo, int mine) async {
    final repo = ref.read(pinsRepositoryProvider);
    final stop = _stop = CancelToken();
    var p = photo;
    Future<void> save(PendingPhoto next) => _save(p = next);
    try {
      if (p.mediaId == null) {
        state = state.copyWith(sending: () => p.id);
        ref.read(uploadProgressProvider.notifier).at(0);
        if (p.pinId == null) {
          final pin = await repo.createPin((
            lat: p.lat,
            lon: p.lon,
            name: p.placeName,
            note: p.note,
          ));
          if (_gone(mine)) return false;
          await save(p.copyWith(pinId: () => pin.id));
        }
        final media = await repo.uploadFile(
          p.pinId!,
          PinFile(p.path, p.name),
          (f) {
            if (!_gone(mine)) ref.read(uploadProgressProvider.notifier).at(f);
          },
          from: p.address,
          onAddress: (a) => save(p.copyWith(address: () => a)),
          stop: stop,
        );
        await save(p.copyWith(mediaId: media));
        if (_gone(mine)) return false;
        // A picture that made it counts as today's check-in (travel-heatmap chapter 30).
        _counting = ref.read(checkinControllerProvider.notifier).pinPicture();
      }
      return await _land(p, mine);
    } on UploadGone {
      if (_gone(mine)) return false;
      // Finished, with the answer lost? Then the pins list has it. Else it starts over.
      final id = p.address!.split('/').last;
      final pins = await repo.openPins();
      if (pins == null) return false;
      final there = pins.any((pin) => pin.media.any((m) => m.id == id));
      await save(
        there ? p.copyWith(mediaId: id) : p.copyWith(address: () => null),
      );
      return true;
    } on PinUploadFailed catch (e) {
      if (e.later) return false;
      await _refuse(p, e.word);
      return true;
    } on HttpError catch (e) {
      if (canWait(e.status)) return false;
      await _refuse(p, null);
      return true;
    } on NetworkError {
      return false;
    } on FileSystemException catch (e, st) {
      if (File(p.path).existsSync()) return false;
      reportQuiet('uploads: the photo was not on the phone', e, st);
      await _drop(p);
      return true;
    } on Object catch (e, st) {
      reportQuiet('uploads: an unknown answer', e, st);
      return false;
    } finally {
      if (_stop == stop) _stop = null;
    }
  }

  Future<void> _refuse(PendingPhoto p, String? word) => _save(
    word == 'pin'
        // The pin was deleted (on the web, say). Tried again, the photo gets a new one in the same place.
        ? p.copyWith(
            problem: () => word,
            pinId: () => null,
            ownPin: true,
            address: () => null,
          )
        : p.copyWith(problem: () => word ?? 'refused', address: () => null),
  );

  /// It is on Look Back: once the pins list shows it, this phone's copy goes.
  Future<bool> _land(PendingPhoto p, int mine) async {
    final read = await ref.read(pinsControllerProvider.notifier).refresh();
    if (!read || _gone(mine)) return false;
    state = state.copyWith(
      photos: _without(p.id),
      landed: {...state.landed, p.localPinId: p.pinId!},
    );
    await (await _store).remove(p);
    return true;
  }

  List<PendingPhoto> _without(String id) => [
    for (final p in state.photos)
      if (p.id != id) p,
  ];

  /// On disk, and on screen unless it was thrown away or someone else signed in.
  Future<void> _save(PendingPhoto photo) async {
    final store = await _store;
    if (ref.mounted && _find(photo.id) != null) {
      state = state.copyWith(
        photos: [
          for (final p in state.photos)
            if (p.id == photo.id) photo else p,
        ],
      );
    }
    await store.update(photo);
  }

  Future<void> _drop(PendingPhoto p) async {
    final store = await _store;
    if (ref.mounted) {
      if (state.sending == p.id) _stop?.cancel();
      state = state.copyWith(photos: _without(p.id));
    }
    await store.remove(p);
  }

  static String _newId() {
    final r = Random.secure();
    return [
      for (var i = 0; i < 8; i++)
        r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }
}

final uploadsControllerProvider = NotifierProvider<UploadsController, Uploads>(
  UploadsController.new,
);

/// How far the photo on its way is (0 to 1), apart from [Uploads] so the map is not rebuilt for it.
class UploadProgress extends Notifier<double> {
  @override
  double build() => 0;

  void at(double fraction) {
    // A step is worth a frame; every kilobyte is not.
    if (fraction == 0 || fraction == 1 || (fraction - state).abs() >= 0.02) {
      state = fraction;
    }
  }
}

final uploadProgressProvider = NotifierProvider<UploadProgress, double>(
  UploadProgress.new,
);
