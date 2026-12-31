import 'dart:async';
import 'dart:convert';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';

import 'package:findme/features/friends/data/friends_repository.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:findme/features/tracker/data/charging.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/data/point_queue.dart';
import 'package:findme/features/tracker/data/sense_channel.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/data/trip_channel.dart';
import 'package:findme/features/tracker/data/wake_channel.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/tracker/domain/upload_policy.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trips/data/trips_repository.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the status line says is wrong, if anything. The ones that stop GPS ([gps]) win over token problems.
/// needLocation: no location permission at all; needAlways: no "Always" permission, which recording, trips and a start
/// off the screen need; locationOff: the phone's own location switch; gpsFailed: both are fine and
/// GPS stopped all the same.
/// noToken: none yet (signed out, offline…); badToken: even a fresh one was refused; noAccount: the server will not
/// give this login one (403), asked again only by "Gửi ngay" or the switch.
enum TrackerProblem {
  none,
  noToken,
  badToken,
  noAccount,
  needLocation,
  needAlways,
  locationOff,
  gpsFailed;

  /// GPS does not run because of it (or, live running, recording could not be added to it).
  bool get gps =>
      this == needLocation ||
      this == needAlways ||
      this == locationOff ||
      this == gpsFailed;
}

@immutable
class TrackerState {
  const TrackerState({
    this.on = false,
    this.problem = TrackerProblem.none,
    this.queued = 0,
    this.rejected = 0,
    this.lastOk,
    this.lastFix,
    this.sending = false,
    this.indicator = false,
    this.precise = false,
    this.preciseRefused = false,
    this.tripId,
    this.live = false,
    this.record = false,
    this.tripUntil,
    this.picker = 0,
    this.saving = false,
    this.meter,
    this.held,
  });

  /// The GPS is drifting and this is where the phone really is (`DriftGuard`); null = the last fix was believed. The
  /// map's marker, a pin and a check-in ask the phone themselves, so they look here first.
  final Fix? held;

  /// The running trip (`POST /trips`); null = none. `'pending'`: started offline, not on the server yet.
  final String? tripId;

  /// When the running trip stops by itself; null = an open trip, or no trip.
  final DateTime? tripUntil;

  /// The running trip's distance and speeds; null = no trip (or one whose start this phone has not learned yet).
  final TripMeter? meter;

  /// Counts the tile's long-presses while the app runs: each one opens the preset picker.
  final int picker;

  /// "Vị trí trực tiếp": friends you chose see where you are now (MQTT). Independent of [record] and trips.
  final bool live;

  /// "Ghi hành trình": the trail is uploaded and kept for you.
  final bool record;

  /// A trip runs (recording may also be on without one).
  bool get onTrip => tripId != null;

  /// Android's power saving is on (checked when GPS starts and every minute after): positions come out sparse
  /// and off, see `powerSavingProvider`.
  final bool saving;

  /// GPS is running: for [live], [record] or a trip.
  final bool on;
  final TrackerProblem problem;

  /// Fixes waiting for the server, and fixes it refused as malformed.
  final int queued;
  final int rejected;
  final DateTime? lastOk;
  final DateTime? lastFix;
  final bool sending;

  /// iPhone shows its blue location indicator while recording.
  final bool indicator;

  /// "More accurate location": the motion and air pressure sensors help the GPS (Android).
  final bool precise;

  /// Asked for with [precise], the physical activity permission was not given.
  final bool preciseRefused;

  TrackerState copyWith({
    bool? on,
    TrackerProblem? problem,
    int? queued,
    int? rejected,
    DateTime? lastOk,
    DateTime? lastFix,
    bool? sending,
    bool? indicator,
    bool? precise,
    bool? preciseRefused,
    Object? tripId = _keep,
    bool? live,
    bool? record,
    Object? tripUntil = _keep,
    int? picker,
    bool? saving,
    Object? meter = _keep,
    Object? held = _keep,
  }) => TrackerState(
    tripId: identical(tripId, _keep) ? this.tripId : tripId as String?,
    live: live ?? this.live,
    record: record ?? this.record,
    tripUntil: identical(tripUntil, _keep)
        ? this.tripUntil
        : tripUntil as DateTime?,
    picker: picker ?? this.picker,
    saving: saving ?? this.saving,
    meter: identical(meter, _keep) ? this.meter : meter as TripMeter?,
    held: identical(held, _keep) ? this.held : held as Fix?,
    on: on ?? this.on,
    problem: problem ?? this.problem,
    queued: queued ?? this.queued,
    rejected: rejected ?? this.rejected,
    lastOk: lastOk ?? this.lastOk,
    lastFix: lastFix ?? this.lastFix,
    sending: sending ?? this.sending,
    indicator: indicator ?? this.indicator,
    precise: precise ?? this.precise,
    preciseRefused: preciseRefused ?? this.preciseRefused,
  );
}

const _pendingId = 'pending';

/// copyWith's "not given" for a field that can be set to null.
const _keep = Object();

/// The time, replaceable in tests.
final trackerClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Whether the app is on the screen. Only then may GPS start with "While using the app"; once started it goes on with the
/// screen off. Not after a reboot (no screen: null), where Android 14 stops the app for trying.
final onScreenProvider = Provider<bool Function()>(
  (_) =>
      () => switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.resumed || AppLifecycleState.inactive => true,
        _ => false,
      },
);

/// Whether GPS can be started from nothing now. Android lets an app begin a foreground service only while it is on the
/// screen (or just after a reboot, where there is no screen: null); refused, the plugin's stream stays silent.
final gpsMayStartProvider = Provider<bool Function()>(
  (_) =>
      () =>
          defaultTargetPlatform != TargetPlatform.android ||
          switch (WidgetsBinding.instance.lifecycleState) {
            null ||
            AppLifecycleState.resumed ||
            AppLifecycleState.inactive => true,
            _ => false,
          },
);

/// Records fixes into the queue and uploads them to `/ingest`. Deliberately not tied to the sign-in session
/// (`signedInProvider`): a lapsed session must not stop tracking. Only [forget] (a deliberate sign-out, or another
/// account signing in) ends it.
class TrackerController extends Notifier<TrackerState> {
  StreamSubscription<Fix>? _fixes;
  Timer? _tick;
  StreamSubscription<bool>? _power;
  bool _uploading = false;

  /// Last fix, and when one last moved [minMoveM] from the one before: uploads every minute while moving, every 5
  /// while still.
  Fix? _prev;
  DateTime? _lastMove;
  int _failures = 0;
  DateTime? _notBefore;

  LocationSource get _gps => ref.read(locationSourceProvider);
  TrackerStore get _store => ref.read(trackerStoreProvider);
  Future<PointQueue> get _queue => ref.read(pointQueueProvider.future);
  DateTime _now() => ref.read(trackerClockProvider)();

  /// Kept, not read each time: [_stop] also runs from onDispose, where ref can no longer be used.
  late TrailWidget _widget;
  LiveSender? _live;
  bool _liveOn = false; // the live sender is running
  bool _gpsLive = false; // the running GPS stream was started for live (iPhone: no pause when still)

  /// GPS gave an error; [_fixes] may still be there ([_gpsFailed]).
  bool _gpsDown = false;
  bool _hadFix = false; // the running GPS stream gave a fix

  /// GPS came back while the app was off the screen, where nothing says whether it really runs: the next time the app
  /// is on the screen it starts afresh.
  bool _unsure = false;

  @override
  TrackerState build() {
    _widget = ref.read(trailWidgetProvider);
    _live = ref.read(liveSenderProvider)?..onTokenRefused = _passRefused;
    ref
      ..onDispose(_stop)
      ..read(wakeChannelProvider).onWake(() => unawaited(wake()))
      ..read(tripChannelProvider).onCommand((c) => unawaited(_command(c)));
    return const TrackerState();
  }

  TripChannel get _trip => ref.read(tripChannelProvider);
  TripsRepository get _trips => ref.read(tripsRepositoryProvider);

  /// From Android: the tile or widget was tapped, the end-of-trip alarm rang, the tile was long-pressed.
  Future<void> _command(String c) async {
    switch (c) {
      case 'toggle':
        await toggleTrip();
      case 'expire':
        await _expired();
      case 'picker':
        state = state.copyWith(picker: state.picker + 1);
    }
  }

  /// iOS woke the app (significant location change, possibly a background relaunch): start GPS again, since iOS
  /// may have paused it while you stood still.
  Future<void> wake() async {
    if (_fixes == null) return await recover();
    if (await _expired()) return;
    // With "While using" a stream dropped off the screen could not be started again.
    if (await _gps.access() != LocationAccess.always &&
        !ref.read(onScreenProvider)()) {
      return;
    }
    unawaited(_fixes!.cancel());
    _fixes = null;
    await _start();
  }

  /// The "Hiện chỉ báo vị trí" switch: saved; a running GPS stream restarts with it.
  Future<void> setIndicator({required bool on}) async {
    await _store.setIndicator(on: on);
    state = state.copyWith(indicator: on);
    await wake();
  }

  /// "More accurate location": on only with the physical activity permission, asked for here; a running GPS stream
  /// restarts with it.
  Future<void> setPrecise({required bool on}) async {
    if (on && !await ref.read(senseChannelProvider).ask()) {
      state = state.copyWith(preciseRefused: true);
      return;
    }
    await _store.setPrecise(on: on);
    state = state.copyWith(precise: on, preciseRefused: false);
    if (_fixes != null) await wake();
  }

  /// At app start (also a background relaunch): carry on if tracking was left on, unless the trip is over; then
  /// ask the server whether a trip is still on.
  Future<void> resume() async {
    unawaited(_widget.refresh());
    await _refresh();
    final enabled = await _store
        .enabled(); // an app from before the switches: "on" meant both
    final indicator = await _store.indicator();
    final precise = await _store.precise();
    final tripId = await _store.tripId();
    final tripUntil = await _store.tripUntil();
    final meter = TripMeter.decode(await _store.tripMeter());
    final live = await _store.live() ?? enabled;
    final record = await _store.record() ?? enabled;
    state = state.copyWith(
      indicator: indicator,
      precise: precise,
      tripId: tripId,
      tripUntil: tripUntil,
      meter: tripId == null ? null : meter,
      live: live,
      record: record,
    );
    // _apply also re-syncs the trip alarm, which does not survive a reboot.
    if (_wanted && !await _expired()) await _apply();
    await syncTrip();
  }

  // ---- Trips (travel-heatmap trips-and-sharing step 2). Only the phone starts a trip; it may end here, on the web
  // or on its own timer. While it runs its fixes are uploaded; at its end GPS goes on only for live or record.

  /// Asks the server for the running trip (app open, back to the app): one ended elsewhere ends here too. Offline
  /// or signed out: keeps what it has.
  Future<void> syncTrip() async {
    if (!await _flushPending()) return;
    final id = state.tripId;
    if (id == null || id == _pendingId) return;
    final List<TripView> all;
    try {
      all = await _trips.list();
    } on Object {
      return;
    }
    if (state.tripId != id) return; // the list is from before this trip
    final t = all.where((x) => x.running && x.id == id).firstOrNull;
    if (t == null) return await _tripEnded();
    state = state.copyWith(
      tripUntil: t.until,
      // A trip from before the app counted (an update mid-trip): its numbers start here, its clock where it began.
      meter: state.meter ?? TripMeter(startedAt: t.from),
    );
    await _saveTrip();
  }

  /// Saves the trip as the state has it at each step: it may end, or reach the server, during an await.
  Future<void> _saveTrip() async {
    await _store.setTripId(state.tripId);
    await _store.setTripMeter(state.meter?.encode());
    await _store.setTripUntil(state.tripUntil);
    await _trip.sync(state.tripUntil); // the tile, the widget, the end alarm
  }

  /// A fix of the running trip, into its numbers. Saved only when it moved the trip on.
  void _measure(Fix f) {
    final before = state.meter;
    if (before == null) return;
    final m = before.add(f, _now());
    if (identical(m, before)) return;
    state = state.copyWith(meter: m);
    if (!identical(m.at, before.at)) {
      unawaited(_store.setTripMeter(m.encode()));
    }
  }

  /// The trip is over (its end passed, or the server says so): GPS and uploads go on only for live or record.
  Future<void> _tripEnded() async {
    await _clearTrip();
    await _apply();
  }

  Future<void> _clearTrip() async {
    state = state.copyWith(tripId: null, tripUntil: null, meter: null);
    await _saveTrip();
    // A start not sent yet goes with it.
    await _savePending([
      for (final op in await _pending())
        if (op['end'] is String) op,
    ]);
  }

  /// Past the trip's own end: the trip is over. True when it ended (or was already over).
  Future<bool> _expired() async {
    if (!tripOver(state.tripUntil, _now())) return false;
    await _tripEnded();
    return true;
  }

  Future<void> _onTick() async {
    await _checkSaving();
    if (await _expired()) return;
    await recover();
    await _upload();
  }

  /// GPS is wanted but died (location was switched off) or could not start: starts it, and live, again once the
  /// phone's location is on; until then the status says what is missing now. Asked every minute, on an iOS wake and
  /// when the app is opened.
  // ponytail: polled; listen to Geolocator.getServiceStatusStream if a minute's wait matters.
  Future<void> recover() async {
    if (!_needsGps) {
      // Live runs, and recording was refused a while ago: said long enough.
      if (_now().difference(_refusedAt) >= const Duration(minutes: 1)) {
        _clearRefusal();
      }
      return;
    }
    try {
      final why = await _whyNoGps();
      if (!_needsGps) return; // changed meanwhile
      if (why != TrackerProblem.gpsFailed) {
        // The permission or the switch is off: no use trying.
        state = state.copyWith(on: false, problem: why);
        return;
      }
      final mayStart = ref.read(gpsMayStartProvider)();
      _unsure = !mayStart;
      if (_fixes != null && !mayStart) {
        // Location is back on, and the stream kept for this goes on by itself.
        _gpsDown = false;
        state = state.copyWith(on: true, problem: TrackerProblem.none);
      } else {
        unawaited(_fixes?.cancel());
        _fixes = null;
      }
      await _apply();
    } on Object catch (e, st) {
      reportQuiet(
        'tracker: GPS did not start again',
        e,
        st,
      ); // next time; the tick's upload still runs
    }
  }

  /// GPS should run and does not, or nobody knows and now it can be started for sure.
  bool get _needsGps =>
      _wanted &&
      (_fixes == null ||
          _gpsDown ||
          (_unsure && ref.read(gpsMayStartProvider)()));

  /// What keeps GPS from running, as the phone says now. gpsFailed: nothing it knows of.
  Future<TrackerProblem> _whyNoGps() async {
    if (_missing(await _gps.access(), always: _needsAlways)
        case final missing?) {
      return missing;
    }
    return await _gps.enabled()
        ? TrackerProblem.gpsFailed
        : TrackerProblem.locationOff;
  }

  /// Recording and trips must come back by themselves after a restart, or the trail has a hole. Live alone need not.
  bool get _needsAlways => state.record || state.onTrip;

  /// What [access] lacks for GPS to run, or null. "While using" will do for live, if GPS runs already or starts with the
  /// app on the screen.
  TrackerProblem? _missing(LocationAccess access, {required bool always}) =>
      switch (access) {
        LocationAccess.always => null,
        _ when always => TrackerProblem.needAlways,
        LocationAccess.denied => TrackerProblem.needLocation,
        LocationAccess.whileInUse =>
          _fixes != null || ref.read(onScreenProvider)()
              ? null
              : TrackerProblem.needAlways,
      };

  /// When the user last refused what a switch needs.
  DateTime _refusedAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Asks for what a switch needs. False: refused, and the status says so; a live that runs already goes on.
  Future<bool> _allowed({required bool always}) async {
    final missing = _missing(
      await _gps.request(always: always),
      always: always,
    );
    if (missing == null) {
      _clearRefusal();
      return true;
    }
    _refusedAt = _now();
    state = state.copyWith(problem: missing);
    return false;
  }

  /// GPS runs: nothing it needs is missing any more.
  void _clearRefusal() {
    if (_fixes != null && !_gpsDown && state.problem.gps) {
      state = state.copyWith(problem: TrackerProblem.none);
    }
  }

  /// The GPS stream gave an error: live stops, and the status says why.
  Future<void> _gpsFailed(Object e, StackTrace st) async {
    _gpsDown = true;
    // Live goes too (clears the position): its heartbeat would keep sending the old spot as if it were now.
    if (_liveOn) {
      _liveOn = false;
      unawaited(_live?.stop());
    }
    state = state.copyWith(on: false);
    final failed = _fixes;
    var why = TrackerProblem.gpsFailed;
    try {
      why = await _whyNoGps();
    } on Object catch (e, st) {
      reportQuiet('tracker: why GPS stopped is unknown', e, st);
    }
    if (debugConsoleEnabled) {
      DebugLog.instance.gps(
        'stopped: ${describe(e)}, ${why.name}',
        failed: true,
      );
    }
    reportQuiet(
      'tracker: GPS stopped',
      // "Location is off" is an everyday thing only when it is true.
      why == TrackerProblem.gpsFailed ? QuietFailure('GPS', describe(e)) : e,
      st,
    );
    // Stopped, or started again, meanwhile.
    if (!_gpsDown || !identical(_fixes, failed)) return;
    // Android, location switched off while GPS ran: the stream is kept, and with it the foreground service, which
    // Android would not let the app start again from the background. Google's service goes on by itself once location is
    // back. Anything else: dropped, so [recover] or the next switch-on starts a new one.
    final keep =
        why == TrackerProblem.locationOff &&
        _hadFix &&
        defaultTargetPlatform == TargetPlatform.android;
    if (!keep) {
      unawaited(_fixes?.cancel());
      _fixes = null;
    }
    state = state.copyWith(problem: why);
  }

  Future<void> _checkSaving() async {
    var saving = false;
    try {
      saving = await ref.read(powerSavingProvider)();
    } on Object catch (e, st) {
      reportQuiet(
        'tracker: power saving unknown',
        e,
        st,
      ); // no battery info: no warning
    }
    if (saving != state.saving) state = state.copyWith(saving: saving);
  }

  /// Starts and ends that could not reach the server, in order. A value the old app saved (plain text, not a
  /// JSON list) is dropped.
  Future<List<Map<String, dynamic>>> _pending() async {
    final raw = await _store.tripPending();
    if (raw == null) return [];
    try {
      final v = jsonDecode(raw);
      final list = v is List ? v : [v];
      return [for (final x in list) Map<String, dynamic>.from(x as Map)];
    } on Object {
      await _store.setTripPending(null);
      return [];
    }
  }

  Future<void> _savePending(List<Map<String, dynamic>> ops) =>
      _store.setTripPending(ops.isEmpty ? null : jsonEncode(ops));

  Future<bool>? _flushing;

  /// The queued starts and ends, sent now in order; one run at a time, else a start goes twice. False: still offline,
  /// or this account is not signed in.
  Future<bool> _flushPending() =>
      _flushing ??= _flushRun().whenComplete(() => _flushing = null);

  Future<bool> _flushRun() async {
    await _expired(); // a start whose own end has passed is dropped, never made late
    while (true) {
      final op = (await _pending()).firstOrNull;
      if (op == null) return true;
      // A start is dropped when its trip ends here, also while it is on its way.
      Future<bool> queued() async =>
          jsonEncode((await _pending()).firstOrNull) == jsonEncode(op);
      try {
        if (!await _mine()) return false;
        if (op['end'] == null) {
          final t = await _startOnServer(op);
          if (await queued() && state.tripId == _pendingId) {
            state = state.copyWith(tripId: t.id, tripUntil: t.until);
            await _saveTrip();
          }
        } else if (op['end'] == _pendingId) {
          final t = await _onServer();
          if (t != null && t.name == op['name']) await _trips.end(t.id);
        } else {
          await _trips.end(op['end'] as String);
        }
      } on TripError {
        // Refused, nothing to retry. An end: already over. A start: the trip ends here too.
        if (op['end'] == null && await queued()) await _tripEnded();
      } on Object {
        return false;
      }
      if (await queued()) await _savePending((await _pending()).sublist(1));
    }
  }

  /// The trip the server runs, if any.
  Future<TripView?> _onServer() async =>
      (await _trips.list()).where((t) => t.running).firstOrNull;

  /// [ids] without the ones that are gone; none when all are there, since the server refuses one of them all the same.
  static List<String> _left(List<String> ids, Set<String> there) {
    final left = ids.where(there.contains).toList();
    return left.length < ids.length ? left : const [];
  }

  /// POST /trips for a queued start. What the server refuses about it is put right and tried again, rather than no
  /// trip at all.
  Future<TripView> _startOnServer(Map<String, dynamic> op) async {
    final name = op['name'] as String;
    var links = [...op['links'] as List<dynamic>].cast<String>();
    var friends = [...?op['friends'] as List<dynamic>?].cast<String>();
    DateTime? at = DateTime.fromMillisecondsSinceEpoch(
      op['at'] as int,
      isUtc: true,
    );
    // Just started: the server's own clock. This phone's may run ahead, and a start in the future is refused.
    if (_now().difference(at) < const Duration(seconds: 15)) at = null;
    for (var attempt = 0; ; attempt++) {
      try {
        return await _trips.start(
          presetOf(op['start'] as String?) ?? TripPreset.h1,
          name: name,
          links: links,
          friends: friends,
          at: at,
        );
      } on TripError catch (e) {
        if (attempt == 4) rethrow;
        switch (e.code) {
          // A remembered link that expired, a friend who is no longer one: forgotten.
          case 'links' when links.isNotEmpty:
            final open = {
              for (final l in await ref.read(sharesRepositoryProvider).list())
                if (!l.expiredAt(_now())) l.id,
            };
            final sent = links;
            links = _left(sent, open);
            await _store.setLastLinks([
              for (final id in await _store.lastLinks())
                if (!sent.contains(id) || links.contains(id)) id,
            ]);
          case 'friends' when friends.isNotEmpty:
            final rel = await ref.read(friendsRepositoryProvider).relations();
            final now = {for (final f in rel.friends) f.id};
            final sent = friends;
            friends = _left(sent, now);
            await _store.setLastFriends([
              for (final id in await _store.lastFriends())
                if (!sent.contains(id) || friends.contains(id)) id,
            ]);
          // This phone's clock runs ahead, or it was offline for over a day: the trip starts there now.
          case 'window' when at != null:
            at = null;
          // Only this phone starts trips. This very one, its answer lost: taken. One from before (signed out,
          // reinstalled): it ends.
          case 'running':
            final t = await _onServer();
            if (t?.name == name) return t!;
            if (t != null) await _trips.end(t.id);
          default:
            rethrow;
        }
      }
    }
  }

  /// "Bắt đầu chuyến đi": GPS runs at once, with the end worked out here. The server makes the trip (auto name, the
  /// last links) now, or before a later upload when it cannot be reached; its own end then counts.
  Future<void> startTrip(TripPreset p) async {
    await _store.setLastPreset(p);
    if (!await _allowed(always: true)) return;
    final links = await _store.lastLinks();
    final friends = await _store.lastFriends();
    if (state.onTrip) return; // one at a time; a running trip's end cannot move
    final at = _now();
    state = state.copyWith(
      tripId: _pendingId,
      tripUntil: localEnd(p, at),
      meter: TripMeter(startedAt: at),
    );
    await _savePending([
      ...await _pending(), // an earlier offline end goes first
      {
        'start': p.key,
        'at': at.millisecondsSinceEpoch,
        'name': autoName(at),
        'links': links,
        'friends': friends,
      },
    ]);
    await _saveTrip();
    await _own();
    await _apply();
    await _tell(); // also fetches the ingest token now, not at the first fix
  }

  /// "Kết thúc": the trip ends now (GPS too, unless live or record is on), then on the server (retried before the next
  /// upload when offline).
  Future<void> endTrip() async {
    if (!state.onTrip) return;
    await _queueEnd();
    await _tripEnded();
    await _tell();
  }

  /// The running trip's end, for the server. One that never had an answer may run there all the same, so it is looked
  /// for by its name.
  Future<void> _queueEnd() async {
    final ops = await _pending();
    final start = ops.where((op) => op['end'] == null).firstOrNull;
    await _savePending([
      ...ops,
      {'end': state.tripId, 'name': ?start?['name']},
    ]);
  }

  /// [sendNow], for at most 10 s: what is left goes with a later upload.
  Future<void> _tell() async {
    try {
      await sendNow().timeout(const Duration(seconds: 10));
    } on Object {
      // best effort
    }
  }

  /// The tile or the widget button: ends a running trip, else starts one with the last preset.
  Future<void> toggleTrip() async {
    state.onTrip ? await endTrip() : await startTrip(await _store.lastPreset());
  }

  /// GPS is wanted: for live, record or a running trip.
  bool get _wanted => state.live || state.record || state.onTrip;

  /// The session is the account's this phone records for: not signed out, nor someone else who just signed in.
  Future<bool> _mine() async {
    final sub = await ref.read(authRepositoryProvider).account();
    return sub != null && (await _store.owner() ?? sub) == sub;
  }

  /// Whose points these are, even before a token is pasted: another account signing in ends them (AuthController).
  Future<void> _own() async {
    final sub = await ref.read(authRepositoryProvider).account();
    if (sub != null) await _store.setOwner(sub);
    if (state.problem == TrackerProblem.noAccount) {
      state = state.copyWith(problem: TrackerProblem.none);
    }
  }

  /// What runs follows what is on: GPS for live, record or a trip; the live sender only for live. (Fixes go to the
  /// /ingest queue only for record or a trip: see [_onFix].)
  Future<void> _apply() async {
    if (state.live && !_liveOn) {
      _liveOn = true;
      _live?.start();
    } else if (!state.live && _liveOn) {
      _liveOn = false;
      unawaited(_live?.stop()); // clears the live position
    }
    // Saved with every change: `enabled` with no switches saved means a phone from before them (resume).
    await _store.setLive(on: state.live);
    await _store.setRecord(on: state.record);
    if (_wanted) {
      await _store.setEnabled(
        on: true,
      ); // the tile and the widget read it as "GPS running"
      if (_fixes != null && (_gpsDown || _gpsLive != state.live)) {
        // Live switched while GPS runs: restart it with the matching pause setting (iPhone). Or GPS is down, and a
        // switch was just used: try now.
        unawaited(_fixes!.cancel());
        _fixes = null;
        await _start();
      }
      if (_fixes == null) {
        if (_missing(await _gps.access(), always: _needsAlways)
            case final missing?) {
          state = state.copyWith(on: false, problem: missing);
          return;
        }
        await _start();
      }
      await _trip.sync(state.tripUntil); // redraws the tile and the widget
      return;
    }
    // Nothing wanted: also when GPS never started (no "Always"), so the red chip and the tile's ⏹ go too.
    final running = _fixes != null || _tick != null || state.on;
    if (running) {
      _stop();
      await ref.read(wakeChannelProvider).stop();
    }
    await _store.setEnabled(on: false);
    await _store.setTripUntil(null);
    state = state.copyWith(
      on: false,
      problem: state.problem.gps ? TrackerProblem.none : null,
      tripUntil: null,
    );
    await _trip.sync(null);
    if (running) {
      unawaited(flush()); // nothing records any more: the rest goes now
    }
  }

  /// "Vị trí trực tiếp" (after the disclosure screen when turned on).
  Future<void> setLive({required bool on}) => _set(live: on);

  /// "Ghi hành trình" (after the disclosure screen when turned on).
  Future<void> setRecord({required bool on}) => _set(record: on);

  Future<void> _set({bool? live, bool? record}) async {
    if ((live ?? false) || (record ?? false)) {
      if (!await _allowed(always: (record ?? false) || _needsAlways)) return;
      await _own();
    }
    state = state.copyWith(live: live, record: record);
    await _apply();
    if ((live ?? false) || (record ?? false)) {
      // Fetches the ingest token now, not at the first fix: live needs it too,
      // for the broker's pass (/mqtt-pass).
      await _upload();
    }
  }

  /// Both switches on (the old single switch, kept for its callers).
  Future<void> turnOn() => _set(live: true, record: true);

  /// Everything off: a running trip ends first, then live and record.
  Future<void> turnOff() async {
    if (state.onTrip) await endTrip();
    await _set(live: false, record: false);
  }

  /// "Gửi ngay": trip starts and ends that wait, then every point.
  Future<void> sendNow() async {
    _notBefore = null;
    await _flushPending();
    await _upload(force: true);
  }

  /// Everything queued goes now, unless a failure's backoff is still running: the app went to the background, a
  /// trip ended, the phone was plugged in.
  Future<void> flush() async {
    if (await _canFlush()) await _upload(force: true);
  }

  /// Whether [flush] would send now: an account, no backoff running, something waiting.
  Future<bool> _canFlush() async {
    if (state.problem == TrackerProblem.noAccount) return false;
    if (_notBefore != null && _now().isBefore(_notBefore!)) return false;
    return await (await _queue).count() > 0;
  }

  /// This account's tracking ends on this phone, a running trip on the server too: one last upload (best effort), then
  /// queue and token are gone. [upload] false: the account records from another phone, the server would refuse it.
  Future<void> forget({bool upload = true}) async {
    _stop();
    // All off first, on the phone too: the upload below can take 10 s, and neither coming back to the app nor its next
    // start may record again meanwhile.
    state = state.copyWith(on: false, live: false, record: false);
    if (upload && state.onTrip) await _queueEnd();
    await _tripEnded();
    // The location must leave the home screen now too.
    try {
      await _widget.clear();
    } on Object catch (e, st) {
      reportQuiet('widget: clear failed', e, st);
    }
    await ref.read(wakeChannelProvider).stop();
    try {
      await () async {
        await _work; // fixes already received are written first
        await _running; // an upload in flight is not forced: wait for it…
        if (upload) await sendNow(); // …then send whatever is left
      }().timeout(const Duration(seconds: 10));
    } on Object {
      // offline or slow: those fixes are lost with the account's queue, by design
    }
    await _work; // nothing lands in the queue after it is cleared
    await (await _queue).clear();
    await _store.forget();
    _refused = _issued = null;
    _failures = 0;
    _notBefore = null;
    state = TrackerState(indicator: state.indicator, precise: state.precise);
    await _trip.sync(null);
  }

  Future<void> _start() async {
    final indicator = await _store.indicator();
    final precise = await _store.precise();
    if (!_wanted) return; // switched off meanwhile
    // Checked again after the await, so two starts at once never subscribe twice.
    if (_fixes == null) {
      _gpsLive = state.live;
      _gpsDown = _hadFix = false;
      state = state.copyWith(held: null); // a new stream judges afresh
    }
    _fixes ??= _gps
        .fixes(
          indicator: indicator,
          keepWhenStill: state.live,
          precise: precise,
        )
        .listen(
          _onFix,
          onError: (Object e, StackTrace st) => unawaited(_gpsFailed(e, st)),
        );
    // Standing still sends no fixes; this still uploads what waits once its time is up.
    _tick ??= Timer.periodic(movingEvery, (_) => unawaited(_onTick()));
    _power ??= ref.read(chargingProvider).listen(
      (on) {
        // In line with the fixes being written (so `idle()` sees it), but the upload itself runs on its own: a
        // slow upload must not hold back the next fix.
        if (!on) return;
        _work = _work.then((_) async {
          try {
            if (await _canFlush()) unawaited(_upload(force: true));
          } on Object catch (e, st) {
            reportQuiet('tracker: upload on charge failed', e, st);
          }
        });
      },
      onError: (Object _) {}, // no battery info: no flush on charge
    );
    _widget.start();
    await ref.read(wakeChannelProvider).start();
    final token = await _readToken();
    // GPS refused while this waited: [_gpsFailed] has said so.
    if (_fixes == null || _gpsDown) return;
    state = state.copyWith(
      on: true,
      // Live only: its token is fetched by the first upload run, so no
      // "Chưa có token" before that.
      problem: token != null || _locked || (!state.record && !state.onTrip)
          ? TrackerProblem.none
          : state.problem == TrackerProblem.noAccount
          ? null
          : TrackerProblem.noToken,
    );
    await _checkSaving();
  }

  void _stop() {
    unawaited(_fixes?.cancel());
    _fixes = null;
    _gpsDown = _unsure = false;
    _tick?.cancel();
    _tick = null;
    unawaited(_power?.cancel());
    _power = null;
    if (_liveOn) {
      _liveOn = false;
      unawaited(_live?.stop()); // clears the live position first
    }
    _widget.stop();
  }

  /// Fixes are written one after another, in order; the upload they may start runs beside them, so fixes keep
  /// landing in the queue while a slow upload is in flight.
  void _onFix(Fix f) {
    _hadFix = true;
    if (_gpsDown) unawaited(recover()); // location is back
    if (debugConsoleEnabled) {
      final b = _prev;
      DebugLog.instance.fix(
        f.at,
        f.acc,
        movedM: b == null
            ? null
            : distanceM((lat: b.lat, lon: b.lon), (lat: f.lat, lon: f.lon)),
        speed: f.speed,
        heldOffM: f.offM,
        sense: f.sense,
        rough: f.acc > maxAccuracyM,
      );
    }
    if (tripOver(state.tripUntil, _now())) {
      unawaited(_expired()); // after the trip's end: dropped, GPS off
      return;
    }
    if (state.held != null || f.held) {
      state = state.copyWith(held: f.held ? f : null);
    }
    if (state.onTrip) _measure(f);
    final p = _prev;
    _prev = f;
    if (p != null &&
        f.acc <= maxAccuracyM &&
        distanceM((lat: p.lat, lon: p.lon), (lat: f.lat, lon: f.lon)) >=
            minMoveM) {
      _lastMove = _now();
    }
    if (state.live) {
      try {
        _live?.onFix(
          f,
        ); // at once, beside the queue: MQTT never holds up /ingest
      } on Object catch (e, st) {
        reportQuiet('live: a position was not taken', e, st);
      }
    }
    if (!state.record && !state.onTrip) {
      state = state.copyWith(
        lastFix: f.at,
      ); // live only: nothing is kept or uploaded
      return;
    }
    _work = _work.then((_) async {
      await (await _queue).append(f);
      try {
        _widget.onFix(
          f,
        ); // safely in the queue first: the widget can never cost a fix
      } on Object catch (e, st) {
        reportQuiet('widget: a position was not taken', e, st);
      }
      state = state.copyWith(lastFix: f.at);
      await _refresh();
      unawaited(_upload());
    });
  }

  Future<void> _work = Future.value();
  Future<void> _running = Future.value();

  /// Resolves once every fix received so far is written and (with [uploads]) no upload is running.
  @visibleForTesting
  Future<void> idle({bool uploads = true}) async {
    while (true) {
      final w = _work;
      final u = _running;
      await w;
      if (uploads) await u;
      if (identical(w, _work) && identical(u, _running)) return;
    }
  }

  Future<void> _refresh() async {
    final q = await _queue;
    // Awaited first: `state.copyWith(x: await …)` reads `state` before the await and would write back a stale one.
    final queued = await q.count();
    final rejected = await q.rejectedCount();
    state = state.copyWith(queued: queued, rejected: rejected);
  }

  void _failed() {
    _failures++;
    _notBefore = _now().add(backoff(_failures));
  }

  /// True after the last token read failed (locked iPhone): that is not "no token".
  bool _locked = false;

  Future<IngestToken?> _readToken() async {
    try {
      final t = await _store.token();
      _locked = false;
      return t;
    } on StorageUnreadable {
      _locked = true;
      return null;
    }
  }

  /// The last token the server refused for a live pass, and the last one it gave us.
  String? _refused;
  String? _issued;

  /// `/mqtt-pass` refused [token]. Live alone never uploads, so no 401 from `/ingest` would replace it: the next
  /// upload run does. One we were just given refused as well: that waits for the backoff, never a loop.
  void _passRefused(String token) {
    if (token != _refused) {
      _refused = token;
      if (token == _issued) {
        if (!state.problem.gps) {
          state = state.copyWith(problem: TrackerProblem.badToken);
        }
        _failed();
      }
    }
    unawaited(_upload());
  }

  /// Asks the server for this account's ingest token and keeps it (the old one stops working). null: none now,
  /// [TrackerState.problem] says why.
  Future<String?> _issue() async {
    final keep = state.problem.gps;
    try {
      final sub = subOf(
        await ref.read(authRepositoryProvider).getAccessToken() ?? '',
      );
      final owner = await _store.owner();
      // Signed out, or someone else signed in (their points must never go out under this account's token, nor
      // these under theirs): wait for this account's sign-in.
      if (sub == null || (owner != null && owner != sub)) {
        if (!keep) state = state.copyWith(problem: TrackerProblem.noToken);
        return null;
      }
      final t = await ref.read(ingestClientProvider).newToken();
      await _store.saveToken(t, sub);
      _issued = t;
      // Live was waiting for it: connect now, not at its next retry.
      if (_liveOn) _live?.retryNow();
      if (!keep) state = state.copyWith(problem: TrackerProblem.none);
      return t;
    } on AccountMissing {
      if (!keep) state = state.copyWith(problem: TrackerProblem.noAccount);
    } on AuthExpired {
      if (!keep) state = state.copyWith(problem: TrackerProblem.noToken);
      if (ref.read(signedInProvider)) {
        ref.read(authControllerProvider.notifier).expired();
      }
    } on AppError catch (e, st) {
      reportQuiet('tracker: no token from the server', e, st);
      // offline, 429 (too many new tokens), 5xx: try again after the backoff
      if (!keep && state.problem != TrackerProblem.badToken) {
        state = state.copyWith(problem: TrackerProblem.noToken);
      }
      _failed();
    }
    return null;
  }

  /// One upload run at a time; [force] = "Gửi ngay": ignore the thresholds and the backoff, send everything.
  Future<void> _upload({bool force = false}) {
    if (_uploading) return _running;
    _uploading = true;
    return _running = _uploadRun(force: force);
  }

  Future<void> _uploadRun({required bool force}) async {
    try {
      if (state.problem == TrackerProblem.noAccount && !force) return;
      var token = (await _readToken())?.token;
      if (_locked) return; // Keychain locked: the token is there, just not readable yet; next tick tries again
      var fresh = false;
      if (token == null ||
          token == _refused ||
          state.problem == TrackerProblem.badToken) {
        if (!_wanted && await (await _queue).count() == 0) {
          return; // nothing on, nothing waiting: no token needed
        }
        if (!force && _notBefore != null && _now().isBefore(_notBefore!)) {
          return;
        }
        token = await _issue();
        if (token == null) return;
        fresh = true;
      }
      final q = await _queue;
      var flushed = false;
      state = state.copyWith(sending: true);
      while (force ||
          shouldUpload(
            queued: await q.count(),
            lastOk: state.lastOk,
            now: _now(),
            notBefore: _notBefore,
            every: uploadWait(lastMove: _lastMove, now: _now()),
          )) {
        final batch = await q.peek(maxBatch);
        if (batch.isEmpty) break;
        // Trip starts and ends that wait go first. The points do not wait for them: the server keeps them, trip or not.
        if (!flushed) {
          flushed = true;
          await _flushPending();
        }
        final trip = state.tripId;
        final r = await ref
            .read(ingestClientProvider)
            .send(token!, batch, deviceIdForPlatform);
        if (r == IngestResult.ok || r == IngestResult.tripOver) {
          await q.commit(batch.length);
          _failures = 0;
          _notBefore = null;
          state = state.copyWith(lastOk: _now());
          if (r == IngestResult.tripOver &&
              trip != null &&
              trip != _pendingId &&
              trip == state.tripId) {
            // The server has no running trip (ended on the web, or by its timer): it ends here too. Not one started
            // while the batch was on its way.
            await _tripEnded(); // the rest of the queue still goes: it may be from inside the trip
          }
        } else if (r == IngestResult.rejected) {
          reportQuiet(
            'tracker: the server refused points',
            const HttpError(400),
          );
          await q.reject(batch.length);
        } else if (r == IngestResult.unauthorized) {
          // Rotated elsewhere (another phone asked for one): ask once more; a fresh token refused is a real problem.
          if (fresh) {
            reportQuiet(
              'tracker: a new token was refused',
              const HttpError(401),
            );
            state = state.copyWith(problem: TrackerProblem.badToken);
            _failed();
            break;
          }
          token = await _issue();
          if (token == null) break;
          fresh = true;
        } else {
          _failed();
          break;
        }
      }
    } finally {
      _uploading = false;
      state = state.copyWith(sending: false);
      await _refresh();
    }
  }
}

final trackerControllerProvider =
    NotifierProvider<TrackerController, TrackerState>(TrackerController.new);

/// While the GPS drifts and the tracker runs: where the phone really is ([TrackerState.held]). null: ask the phone.
final heldSpotProvider = Provider<Fix?>(
  (ref) =>
      ref.watch(trackerControllerProvider.select((s) => s.on ? s.held : null)),
);
