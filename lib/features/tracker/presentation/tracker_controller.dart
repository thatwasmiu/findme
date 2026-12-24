import 'dart:async';
import 'dart:convert';

import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';

import 'package:findme/features/tracker/data/charging.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/data/point_queue.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the status line says is wrong, if anything. needAlways wins over token problems.
/// noToken: none yet (signed out, offline…); badToken: even a fresh one was refused; noAccount: the server will not
/// give this login one (403), asked again only by "Gửi ngay" or the switch.
enum TrackerProblem { none, noToken, badToken, noAccount, needAlways }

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
    this.tripId,
    this.live = false,
    this.record = false,
    this.tripUntil,
    this.picker = 0,
    this.saving = false,
    this.meter,
  });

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

  TrackerState copyWith({
    bool? on,
    TrackerProblem? problem,
    int? queued,
    int? rejected,
    DateTime? lastOk,
    DateTime? lastFix,
    bool? sending,
    bool? indicator,
    Object? tripId = _keep,
    bool? live,
    bool? record,
    Object? tripUntil = _keep,
    int? picker,
    bool? saving,
    Object? meter = _keep,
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
    on: on ?? this.on,
    problem: problem ?? this.problem,
    queued: queued ?? this.queued,
    rejected: rejected ?? this.rejected,
    lastOk: lastOk ?? this.lastOk,
    lastFix: lastFix ?? this.lastFix,
    sending: sending ?? this.sending,
    indicator: indicator ?? this.indicator,
  );
}

const _pendingId = 'pending';

/// copyWith's "not given" for a field that can be set to null.
const _keep = Object();

/// The time, replaceable in tests.
final trackerClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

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

  /// At app start (also a background relaunch): carry on if tracking was left on, unless the trip is over; then
  /// ask the server whether a trip is still on.
  Future<void> resume() async {
    unawaited(_widget.refresh());
    await _refresh();
    final enabled = await _store
        .enabled(); // an app from before the switches: "on" meant both
    final indicator = await _store.indicator();
    final tripId = await _store.tripId();
    final tripUntil = await _store.tripUntil();
    final meter = TripMeter.decode(await _store.tripMeter());
    final live = await _store.live() ?? enabled;
    final record = await _store.record() ?? enabled;
    state = state.copyWith(
      indicator: indicator,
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
    if (state.tripId == null || state.tripId == _pendingId) return;
    final List<TripView> all;
    try {
      all = await _trips.list();
    } on Object {
      return;
    }
    final t = all.where((x) => x.running && x.id == state.tripId).firstOrNull;
    if (t == null) return await _tripEnded();
    // A trip from before the app counted (an update mid-trip): its numbers start here, its clock where it began.
    if (state.meter == null) await _setMeter(TripMeter(startedAt: t.from));
    await _setUntil(t.until);
  }

  Future<void> _setMeter(TripMeter? m) async {
    state = state.copyWith(meter: m);
    await _store.setTripMeter(m?.encode());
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

  Future<void> _setUntil(DateTime? at) async {
    await _store.setTripUntil(at);
    state = state.copyWith(tripUntil: at);
    await _trip.sync(at);
  }

  /// The trip is over (its end passed, or the server says so): GPS and uploads go on only for live or record.
  Future<void> _tripEnded() async {
    await _clearTrip();
    await _apply();
  }

  Future<void> _clearTrip() async {
    await _store.setTripId(null);
    state = state.copyWith(tripId: null);
    await _setMeter(null);
    await _setUntil(null);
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
  /// phone's location is on. Asked every minute, on an iOS wake and when the app is opened.
  // ponytail: polled; listen to Geolocator.getServiceStatusStream if a minute's wait matters.
  Future<void> recover() async {
    if (_fixes != null || !_wanted) return;
    try {
      if (!await _gps.enabled()) return;
      if (_fixes != null || !_wanted) return; // changed meanwhile
      await _apply();
    } on Object catch (e) {
      debugPrint(
        'gps recover failed: ${e.runtimeType}',
      ); // next time; the tick's upload still runs
    }
  }

  Future<void> _checkSaving() async {
    var saving = false;
    try {
      saving = await ref.read(powerSavingProvider)();
    } on Object catch (e) {
      debugPrint(
        'power saving unknown: ${e.runtimeType}',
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

  /// The queued starts and ends, sent now in order. False: still offline (nothing else should go). A start whose
  /// own end has passed meanwhile is dropped, never made late; a start dropped or refused ends the local trip.
  Future<bool> _flushPending() async {
    final ops = await _pending();
    while (ops.isNotEmpty) {
      final op = ops.first;
      try {
        if (op['end'] is String) {
          await _trips.end(op['end'] as String);
        } else {
          final preset = presetOf(op['start'] as String?) ?? TripPreset.h1;
          final at = DateTime.fromMillisecondsSinceEpoch(
            op['at'] as int,
            isUtc: true,
          );
          if (tripOver(localEnd(preset, at), _now())) {
            await _pendingStartFailed();
          } else {
            final t = await _startOnServer(
              preset,
              name: op['name'] as String,
              links: [
                for (final l in op['links'] as List<dynamic>) l as String,
              ],
              at: at,
              friends: [
                for (final f in (op['friends'] as List<dynamic>?) ?? const [])
                  f as String,
              ],
            );
            if (state.tripId == _pendingId) {
              await _store.setTripId(t.id);
              state = state.copyWith(tripId: t.id);
              await _setUntil(t.until);
            }
          }
        }
      } on TripError {
        // refused (another trip runs, already ended): nothing to retry; a refused start ends the local trip
        if (op['end'] is! String) await _pendingStartFailed();
      } on Object {
        await _savePending(ops);
        return false;
      }
      ops.removeAt(0);
      await _savePending(ops);
    }
    return true;
  }

  /// POST /trips; a remembered link that expired or a friend who is no longer one (400 `links` / `friends`) is
  /// dropped from what the phone remembers and the trip starts without them, rather than not at all.
  Future<TripView> _startOnServer(
    TripPreset p, {
    required String name,
    required List<String> links,
    required List<String> friends,
    DateTime? at,
  }) async {
    var ls = links;
    var fs = friends;
    for (var attempt = 0; ; attempt++) {
      try {
        return await _trips.start(
          p,
          name: name,
          links: ls,
          friends: fs,
          at: at,
        );
      } on TripError catch (e) {
        if (attempt < 2 && e.code == 'links' && ls.isNotEmpty) {
          ls = const [];
          await _store.setLastLinks(const []);
        } else if (attempt < 2 && e.code == 'friends' && fs.isNotEmpty) {
          fs = const [];
          await _store.setLastFriends(const []);
        } else {
          rethrow;
        }
      }
    }
  }

  Future<void> _pendingStartFailed() async {
    if (state.tripId == _pendingId) await _tripEnded();
  }

  /// "Bắt đầu chuyến đi": what is queued goes first, then the server makes the trip (auto name, the last links),
  /// then GPS. Offline: GPS starts with the end worked out here and the start is sent before the next upload.
  Future<void> startTrip(TripPreset p) async {
    await _store.setLastPreset(p);
    if (await _gps.request() != LocationAccess.always) {
      state = state.copyWith(on: false, problem: TrackerProblem.needAlways);
      return;
    }
    try {
      await sendNow().timeout(const Duration(seconds: 10));
    } on Object {
      // best effort
    }
    final at = _now();
    final name = autoName(at);
    final links = await _store.lastLinks();
    final friends = await _store.lastFriends();
    String id;
    DateTime? until;
    try {
      final t = await _startOnServer(
        p,
        name: name,
        links: links,
        friends: friends,
      );
      id = t.id;
      until = t.until;
    } on TripError {
      return; // another trip runs (from another phone), or a link went away: nothing started
    } on Object {
      id = _pendingId;
      until = localEnd(p, at);
      await _savePending([
        ...await _pending(), // an earlier offline end goes first
        {
          'start': p.key,
          'at': at.millisecondsSinceEpoch,
          'name': name,
          'links': links,
          'friends': friends,
        },
      ]);
    }
    await _store.setTripId(id);
    state = state.copyWith(tripId: id);
    await _setMeter(TripMeter(startedAt: at));
    await _store.setTripUntil(until);
    state = state.copyWith(tripUntil: until);
    await _own();
    await _apply();
    await _upload(); // fetches the ingest token now, not at the first fix
    await _trip.sync(
      state.tripUntil,
    ); // the tile and the widget read the trip from the prefs
  }

  /// "Kết thúc": the trip ends now (GPS too, unless live or record is on), what is queued goes, then the server
  /// closes it (retried before the next upload when offline).
  Future<void> endTrip() async {
    final id = state.tripId;
    if (id == null) return;
    await _tripEnded();
    try {
      await sendNow().timeout(const Duration(seconds: 10));
    } on Object {
      // best effort
    }
    if (id == _pendingId) {
      // never reached the server: its queued start goes, nothing to end there (an earlier queued end stays)
      await _savePending([
        for (final op in await _pending())
          if (op['end'] is String) op,
      ]);
      return;
    }
    try {
      await _trips.end(id);
    } on TripError {
      // already over there
    } on Object {
      await _savePending([
        ...await _pending(),
        {'end': id},
      ]);
    }
  }

  /// The tile or the widget button: ends a running trip, else starts one with the last preset.
  Future<void> toggleTrip() async {
    state.onTrip ? await endTrip() : await startTrip(await _store.lastPreset());
  }

  /// GPS is wanted: for live, record or a running trip.
  bool get _wanted => state.live || state.record || state.onTrip;

  /// Whose points these are, even before a token is pasted: another account signing in ends them (AuthController).
  Future<void> _own() async {
    final access = await ref.read(authRepositoryProvider).getAccessToken();
    final sub = subOf(access ?? '');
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
      if (_fixes != null && _gpsLive != state.live) {
        // Live switched while GPS runs: restart it with the matching pause setting (iPhone).
        unawaited(_fixes!.cancel());
        _fixes = null;
        await _start();
      }
      if (_fixes == null) {
        if (await _gps.access() != LocationAccess.always) {
          state = state.copyWith(on: false, problem: TrackerProblem.needAlways);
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
      problem: state.problem == TrackerProblem.needAlways
          ? TrackerProblem.none
          : null,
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
      if (await _gps.request() != LocationAccess.always) {
        state = state.copyWith(problem: TrackerProblem.needAlways);
        return;
      }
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

  Future<void> sendNow() {
    _notBefore = null;
    return _upload(force: true);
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

  /// This account's tracking ends on this phone: one last upload (best effort), then queue and token are gone.
  /// [upload] false: the account records from another phone, the server would refuse it.
  Future<void> forget({bool upload = true}) async {
    _stop();
    // First: the upload below can take 10 s, and the location must leave the home screen now.
    try {
      await _widget.clear();
    } on Object catch (e) {
      debugPrint('widget clear failed: ${e.runtimeType}');
    }
    await ref.read(wakeChannelProvider).stop();
    try {
      await () async {
        await _work; // fixes already received are written first
        await _running; // an upload in flight is not forced: wait for it…
        if (upload) await _upload(force: true); // …then send whatever is left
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
    state = const TrackerState();
    await _trip.sync(null);
  }

  Future<void> _start() async {
    final indicator = await _store.indicator();
    // Checked again after the await, so two starts at once never subscribe twice.
    if (_fixes == null) _gpsLive = state.live;
    _fixes ??= _gps
        .fixes(indicator: indicator, keepWhenStill: state.live)
        .listen(
          _onFix,
          onError: (Object _) {
            // The stream is dead (location off, permission taken): drop it, so [recover] or the next switch-on starts
            // a new one.
            unawaited(_fixes?.cancel());
            _fixes = null;
            // Live goes too (clears the position): its heartbeat would keep sending the old spot as if it were now.
            if (_liveOn) {
              _liveOn = false;
              unawaited(_live?.stop());
            }
            state = state.copyWith(
              on: false,
              problem: TrackerProblem.needAlways,
            );
          },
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
          } on Object catch (e) {
            debugPrint('flush on charge failed: ${e.runtimeType}');
          }
        });
      },
      onError: (Object _) {}, // no battery info: no flush on charge
    );
    _widget.start();
    await ref.read(wakeChannelProvider).start();
    final token = await _readToken();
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
    if (debugConsoleEnabled) {
      final b = _prev;
      DebugLog.instance.fix(
        f.at,
        f.acc,
        movedM: b == null
            ? null
            : distanceM((lat: b.lat, lon: b.lon), (lat: f.lat, lon: f.lon)),
        rough: f.acc > maxAccuracyM,
      );
    }
    if (tripOver(state.tripUntil, _now())) {
      unawaited(_expired()); // after the trip's end: dropped, GPS off
      return;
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
      } on Object catch (e) {
        debugPrint('live fix failed: ${e.runtimeType}');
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
      } on Object catch (e) {
        debugPrint('widget fix failed: ${e.runtimeType}');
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
        if (state.problem != TrackerProblem.needAlways) {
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
    final keep = state.problem == TrackerProblem.needAlways;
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
    } on AppError {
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
        if (!state.record && !state.onTrip && !state.live) {
          return; // nothing on needs a token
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
        // A trip start still unknown to the server first: until it lands, every point would be dropped.
        if (!flushed) {
          if (!await _flushPending()) {
            _failed();
            break;
          }
          flushed = true;
        }
        final r = await ref
            .read(ingestClientProvider)
            .send(token!, batch, deviceIdForPlatform);
        if (r == IngestResult.ok || r == IngestResult.tripOver) {
          await q.commit(batch.length);
          _failures = 0;
          _notBefore = null;
          state = state.copyWith(lastOk: _now());
          if (r == IngestResult.tripOver &&
              state.tripId != null &&
              state.tripId != _pendingId) {
            // The server has no running trip (ended on the web, or by its timer): it ends here too.
            await _tripEnded(); // the rest of the queue still goes: it may be from inside the trip
          }
        } else if (r == IngestResult.rejected) {
          await q.reject(batch.length);
        } else if (r == IngestResult.unauthorized) {
          // Rotated elsewhere (another phone asked for one): ask once more; a fresh token refused is a real problem.
          if (fresh) {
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
