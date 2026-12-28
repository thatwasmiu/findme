import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/features/nearby/presentation/nearby_watch.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/live_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

/// One connection to the live broker: `MqttLiveLink` on the phone, a fake in tests.
abstract interface class LiveLink {
  /// false: refused or unreachable.
  Future<bool> connect({required String clientId, required String password});

  /// Retained, QoS 0. Throws when not connected.
  void publish(String topic, String payload);

  /// Never followed by [onDrop].
  void disconnect();

  /// The broker or the network closed an open connection.
  abstract void Function()? onDrop;
}

/// A connection that sends one-off messages (replies to share link viewers, travel-heatmap chapter 31): never retained.
abstract interface class ReplyLink {
  Future<bool> connect({required String clientId, required String password});

  /// QoS 0, not retained. Throws when not connected.
  void publishOnce(String topic, String payload);

  void disconnect();

  abstract void Function()? onDrop;
}

/// Friends' live topics read on the same connection (nearby buzz, guide 27): MqttLiveLink, a fake in tests. Each
/// connect starts with no subscriptions (clean session): the sender subscribes again after every connect.
abstract interface class WatchLink {
  /// QoS 0. The broker refuses a friend who does not share live with you: nothing arrives, nothing breaks.
  void subscribe(String topic);
  void unsubscribe(String topic);

  /// Every message on a subscribed topic (retained ones too, right after subscribing). Empty = cleared.
  abstract void Function(String topic, String payload)? onMessage;
}

/// A voice call's connection (guide 29): sends and reads the call's two topics. `MqttLiveLink`, a fake in tests.
abstract interface class CallLink implements ReplyLink {
  void subscribe(String topic);
  abstract void Function(String topic, String payload)? onMessage;
}

/// Whom the live connection also reads and where their positions go (NearbyWatch, guide 27).
abstract interface class FriendWatch {
  /// Account ids to read (only friends who share live with you can be read; the broker drops the rest).
  Set<String> get ids;

  /// Every fix of yours while live runs.
  void ownFix(Fix f);

  /// A friend's message on `live/<id>`: a position, or empty when they turned Live off.
  void friendMessage(String id, String payload);

  /// The sender's hook: [f] is called whenever [ids] changes.
  void listen(void Function()? f);
}

/// MQTT 3.1.1 over WebSockets (travel-heatmap guide chapter 23). Username `findme` (ignored by the broker, but 3.1.1
/// refuses a password without one). No logging: the client would print the token and the topic.
class MqttLiveLink implements LiveLink, WatchLink, CallLink {
  MqttLiveLink(this.url, {this.keepAliveS = 60, this.pongWithinS = 20});

  final String url;

  /// Seconds between pings (nginx keeps an idle socket 300 s).
  final int keepAliveS;

  /// No answer to a ping within this many seconds: the connection is dead (the network went away without closing it),
  /// so it counts as dropped. The client's own default never checks, and positions would go nowhere for minutes.
  final int pongWithinS;
  MqttServerClient? _c;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updates;

  @override
  void Function()? onDrop;

  @override
  void Function(String topic, String payload)? onMessage;

  @override
  Future<bool> connect({
    required String clientId,
    required String password,
  }) async {
    disconnect();
    final c =
        MqttServerClient.withPort(
            url,
            clientId,
            Uri.parse(url).port,
            maxConnectionAttempts: 1,
          )
          ..useWebSocket = true
          ..websocketProtocols = MqttClientConstants.protocolsSingleDefault
          ..keepAlivePeriod = keepAliveS
          ..disconnectOnNoResponsePeriod = pongWithinS
          ..connectTimeoutPeriod = 10000
          ..autoReconnect = false
          ..setProtocolV311()
          ..logging(on: false);
    _c = c;
    var ready = false;
    c.onDisconnected = () {
      if (ready && identical(_c, c)) {
        _c = null;
        onDrop?.call();
      }
    };
    try {
      ready =
          (await c.connect('findme', password))?.state ==
          MqttConnectionState.connected;
    } on Object {
      ready = false;
    }
    if (ready && identical(_c, c)) {
      unawaited(_updates?.cancel());
      _updates = c.updates?.listen((msgs) {
        for (final m in msgs) {
          final p = m.payload;
          if (p is! MqttPublishMessage) continue;
          try {
            onMessage?.call(
              m.topic,
              utf8.decode(p.payload.message, allowMalformed: true),
            );
          } on Object {
            // a listener's trouble never closes the connection
          }
        }
      });
      return true;
    }
    ready = false;
    if (identical(_c, c)) _c = null;
    _quietly(
      c.disconnect,
    ); // refused, failed, or disconnect() came while connecting
    return false;
  }

  @override
  void publish(String topic, String payload) {
    final c = _c;
    if (c == null) throw StateError('not connected');
    final b = MqttClientPayloadBuilder()..addUTF8String(payload);
    c.publishMessage(topic, MqttQos.atMostOnce, b.payload!, retain: true);
  }

  @override
  void publishOnce(String topic, String payload) {
    final c = _c;
    if (c == null) throw StateError('not connected');
    final b = MqttClientPayloadBuilder()..addUTF8String(payload);
    c.publishMessage(topic, MqttQos.atMostOnce, b.payload!);
  }

  @override
  void subscribe(String topic) {
    final c = _c;
    if (c == null) throw StateError('not connected');
    c.subscribe(topic, MqttQos.atMostOnce);
  }

  @override
  void unsubscribe(String topic) {
    final c = _c;
    if (c == null) throw StateError('not connected');
    c.unsubscribe(topic);
  }

  @override
  void disconnect() {
    final c = _c;
    _c = null;
    unawaited(_updates?.cancel());
    _updates = null;
    if (c != null) _quietly(c.disconnect);
  }

  static void _quietly(void Function() f) {
    try {
      f();
    } on Object {
      // already closed
    }
  }
}

/// The live broker refuses the connection or does not answer.
class BrokerUnreachable implements Exception {
  const BrokerUnreachable();
}

/// Live positions while the tracker records: each fix that says something new goes to `live/<account id>` at once
/// (at most one a second), the newest again after every reconnect. [stop] clears the retained position. A side
/// channel: nothing here throws into the tracker, and `/ingest` never waits on it.
///
/// The password is the broker's 15-minute pass from `/mqtt-pass` ([_pass], asked with the ingest token), a fresh one
/// on every connect. The broker closes the connection when the pass expires, so a new one is sent on the open
/// connection well before that ([renewAfter]): a reconnect in the background can take Android minutes.
class LiveSender {
  LiveSender(
    this._link,
    this._token,
    this._pass, {
    DateTime Function()? now,
    Random? random,
    this._log,
    this._trouble = reportQuiet,
    FriendWatch? watch,
  }) : _watch = watch,
       _now = now ?? DateTime.now,
       _suffix = List.generate(
         4,
         (_) => (random ?? Random.secure())
             .nextInt(256)
             .toRadixString(16)
             .padLeft(2, '0'),
       ).join() {
    _link.onDrop = _dropped;
    if (_link case final WatchLink link when watch != null) {
      link.onMessage = _message;
      watch.listen(_rewatch);
    }
  }

  /// Friends whose live positions this connection also reads (nearby buzz, guide 27); null = none.
  final FriendWatch? _watch;

  /// The `live/<id>` topics subscribed on the open connection.
  final _subscribed = <String>{};

  final LiveLink _link;
  final Future<IngestToken?> Function() _token;

  /// The server refused this ingest token for a pass: whoever owns the token gets a new one, then [retryNow].
  void Function(String ingestToken)? onTokenRefused;

  /// null: no pass now (offline); try again later. Throws [TokenRefused].
  final Future<String?> Function(String ingestToken) _pass;
  final DateTime Function() _now;

  /// The 🐞 console in dev builds: what happened, never the token, the id, the topic or a position.
  final void Function(String event)? _log;

  /// Where a broker that keeps saying no is reported.
  final void Function(String what, Object error) _trouble;

  /// Connects that failed in a row right after our API gave a pass: the network is fine, so it is the broker.
  int _refusals = 0;
  static const _troubleAfter = 5;
  final String _suffix;

  static const _first = Duration(seconds: 2);
  static const _most = Duration(seconds: 60);
  static const _gap = Duration(seconds: 1);

  /// Standing still sends nothing new, so friends would watch the age grow: every 5 minutes without a publish, the
  /// last position goes again stamped now (the GPS reports any move over 10 m, so it is still where the phone is).
  static const _beatEvery = Duration(minutes: 5);

  /// Longest wait for the token, the pass or the broker. In the background Android may cut the network (Doze, app
  /// standby): a request or socket then never answers, and without a limit the sender would wait forever.
  static const _limit = Duration(seconds: 20);

  /// No pass at renewal time: ask again this much later.
  static const _renewRetry = Duration(seconds: 60);

  /// A drop this soon after a renewal means the broker refused it (an older broker closes on any unknown topic).
  static const _renewRefused = Duration(seconds: 3);

  bool _running = false;
  int _gen = 0;
  bool _up = false;
  DateTime? _upSince;
  Duration _wait = _first;
  Timer? _retry;
  Timer? _soon;
  Timer? _beat;
  Timer? _renew;
  DateTime? _renewedAt;

  /// Set when the broker hung up on a renewal: back to reconnecting at the pass's end, until the next [start].
  bool _renewOff = false;

  /// Waiting to go (connecting, or inside the one-second gap); the newest wins.
  Fix? _pending;
  Fix? _published;
  DateTime? _sentAt;

  /// From the last good connect, for the clear in [stop] (the store may be wiped by then).
  ({String clientId, String token, String id})? _who;

  /// A [stop] still clearing: [start] waits for it, else its disconnect would close the new run's connection.
  Future<void>? _stopping;

  void start() {
    if (_running) return;
    _running = true;
    final gen = ++_gen;
    _wait = _first;
    _renewOff = false;
    final stopping = _stopping;
    if (stopping == null) {
      unawaited(_connect(gen));
    } else {
      unawaited(stopping.then((_) => gen == _gen ? _connect(gen) : null));
    }
  }

  /// The ingest token just arrived: connect now instead of waiting out the
  /// retry gap. Nothing while connected or already connecting.
  void retryNow() {
    final retry = _retry;
    if (!_running || _up || retry == null) return;
    retry.cancel();
    _wait = _first;
    unawaited(_connect(_gen));
  }

  void onFix(Fix f) {
    if (!_running) return;
    _watch?.ownFix(f);
    if (!worthPublishing(f, _published)) return;
    _pending = f;
    _send();
  }

  void _send() {
    final f = _pending;
    final who = _who;
    if (!_up || f == null || who == null || _soon != null) return;
    final sent = _sentAt;
    if (sent != null) {
      final left = _gap - _now().difference(sent);
      if (left > Duration.zero) {
        _soon = Timer(left, () {
          _soon = null;
          _send();
        });
        return;
      }
    }
    try {
      _link.publish(liveTopic(who.id), livePayload(f));
    } on Object {
      _log?.call('publish failed');
      return; // dropped: onDrop reconnects and sends it then
    }
    _log?.call('published (acc ${f.acc.round()} m)');
    _published = f;
    _pending = null;
    _sentAt = _now();
    _beat?.cancel();
    _beat = Timer(_beatEvery, _heartbeat);
  }

  void _heartbeat() {
    _beat = null;
    final p = _published;
    if (!_running || p == null || _pending != null) return;
    _pending = Fix(at: _now().toUtc(), lat: p.lat, lon: p.lon, acc: p.acc);
    _send(); // down: goes on the reconnect
  }

  Future<void> _connect(int gen) async {
    _retry = null;
    IngestToken? t;
    try {
      t = await _token().timeout(_limit);
    } on Object {
      t = null; // Keychain locked: later
    }
    if (gen != _gen) return;
    if (t == null) {
      _log?.call('no ingest token yet');
      return _later();
    }
    final who = (
      clientId: '${t.sub}/phone-$_suffix',
      token: t.token,
      id: t.sub,
    );
    final pass = await _passOrNull(t.token);
    if (gen != _gen) return;
    if (pass == null) {
      _log?.call('no pass');
      return _later();
    }
    _log?.call('connecting');
    final ok = await _link
        .connect(clientId: who.clientId, password: pass)
        .timeout(
          _limit,
          onTimeout: () {
            _link.disconnect(); // a late answer must not leave a second connection behind
            return false;
          },
        );
    if (gen != _gen) {
      if (ok) _link.disconnect(); // stopped meanwhile
      return;
    }
    if (!ok) {
      _log?.call('refused or unreachable');
      if (++_refusals == _troubleAfter) {
        _trouble(
          'live: the broker did not take $_troubleAfter connects in a row',
          const BrokerUnreachable(),
        );
      }
      return _later();
    }
    _log?.call('connected');
    _refusals = 0;
    _who = who;
    _up = true;
    _upSince = _now();
    _renewIn(renewAfter(pass, _now()));
    _pending ??=
        _published; // the newest fix again: friends who missed it get it now
    _send();
    _subscribed.clear(); // a new connection has none
    _rewatch();
  }

  /// Subscribes to the watched friends not yet read on this connection, and drops the ones no longer watched.
  void _rewatch() {
    final watch = _watch;
    final me = _who?.id;
    if (!_up || watch == null) return;
    if (_link case final WatchLink link) {
      _subscribe(link, watch, me);
    }
  }

  void _subscribe(WatchLink link, FriendWatch watch, String? me) {
    final want = {
      for (final id in watch.ids)
        if (id != me) liveTopic(id),
    };
    try {
      for (final t in want.difference(_subscribed)) {
        link.subscribe(t);
        _subscribed.add(t);
      }
      for (final t in _subscribed.difference(want).toList()) {
        link.unsubscribe(t);
        _subscribed.remove(t);
      }
    } on Object {
      return; // dropped meanwhile: the reconnect subscribes again
    }
    if (want.isNotEmpty) _log?.call('watching ${want.length}');
  }

  void _message(String topic, String payload) {
    final watch = _watch;
    if (watch == null || !topic.startsWith('live/')) return;
    final id = topic.substring(5);
    if (id == _who?.id || !_subscribed.contains(topic)) return;
    watch.friendMessage(id, payload);
  }

  void _renewIn(Duration d) {
    _renew?.cancel();
    _renew = null;
    if (_renewOff) return;
    final gen = _gen;
    _renew = Timer(d, () => unawaited(_renewNow(gen)));
  }

  Future<void> _renewNow(int gen) async {
    _renew = null;
    final who = _who;
    if (gen != _gen || !_up || who == null) return;
    final pass = await _passOrNull(who.token);
    // Stopped or dropped meanwhile: the reconnect has its own pass.
    if (gen != _gen || !_up) return;
    if (pass == null) {
      _log?.call('renew: no pass');
      return _renewIn(_renewRetry);
    }
    try {
      _link.publish(passTopic, pass);
    } on Object {
      return; // dropped: onDrop reconnects
    }
    _log?.call('pass renewed');
    _renewedAt = _now();
    _renewIn(renewAfter(pass, _now()));
  }

  Future<String?> _passOrNull(String token) async {
    try {
      return await _pass(token).timeout(_limit);
    } on TokenRefused {
      _log?.call('no pass: ingest token refused');
      if (_running) onTokenRefused?.call(token);
      return null;
    } on Object {
      return null;
    }
  }

  void _later() {
    _retry?.cancel();
    final gen = _gen;
    _retry = Timer(_wait, () => unawaited(_connect(gen)));
    _log?.call('retry in ${_wait.inSeconds} s');
    final next = _wait * 2;
    _wait = next > _most ? _most : next;
  }

  void _dropped() {
    if (!_running || !_up) return;
    _up = false;
    _subscribed.clear();
    _soon?.cancel();
    _soon = null;
    _renew?.cancel();
    _renew = null;
    final renewed = _renewedAt;
    _renewedAt = null;
    if (renewed != null && _now().difference(renewed) < _renewRefused) {
      _renewOff = true;
      _log?.call('renewal refused: reconnecting at each pass end');
    }
    final since = _upSince;
    if (since != null) {
      _log?.call('dropped after ${_now().difference(since).inSeconds} s');
    }
    // A connection that lasted resets the wait; one kicked at once (trip not open on the server yet) does not.
    if (since != null && _now().difference(since) >= _most) _wait = _first;
    _later();
  }

  /// Clears `live/<id>` (always allowed by the broker, even after the trip ended), then disconnects. Not connected:
  /// one connect just for that, best effort.
  Future<void> stop() {
    if (!_running) return Future.value();
    late final Future<void> done;
    done = _stop().whenComplete(() {
      if (identical(_stopping, done)) _stopping = null;
    });
    return _stopping = done;
  }

  Future<void> _stop() async {
    _running = false;
    _gen++;
    _retry?.cancel();
    _soon?.cancel();
    _beat?.cancel();
    _renew?.cancel();
    _retry = _soon = _beat = _renew = null;
    _renewedAt = null;
    _pending = _published = _sentAt = null;
    final who = _who;
    final wasUp = _up;
    _up = false;
    _subscribed.clear();
    if (who == null) return; // never connected: nothing of ours is retained
    try {
      final pass = wasUp ? null : await _passOrNull(who.token);
      if (!wasUp &&
          (pass == null ||
              !await _link
                  .connect(clientId: who.clientId, password: pass)
                  .timeout(
                    const Duration(seconds: 10),
                    onTimeout: () => false,
                  ))) {
        _log?.call('clear: refused or unreachable');
        return;
      }
      _link.publish(liveTopic(who.id), '');
      await Future<void>.delayed(
        _gap,
      ); // let the clear leave before the socket closes
      _log?.call('cleared, disconnected');
    } on Object catch (e, st) {
      reportQuiet('live: clear failed', e, st);
      _log?.call('clear failed: ${e.runtimeType}');
    } finally {
      _link.disconnect();
    }
  }
}

/// null when no broker is configured (`MQTT_URL`): the tracker works as before.
final liveSenderProvider = Provider<LiveSender?>((ref) {
  final url = ref.watch(appConfigProvider).mqttUrl;
  if (url == null) return null;
  final store = ref.watch(trackerStoreProvider);
  return LiveSender(
    MqttLiveLink(url),
    store.token,
    ref.watch(ingestClientProvider).mqttPass,
    watch: ref.watch(nearbyWatchProvider),
    log: debugConsoleEnabled
        ? (e) => DebugLog.instance.mqtt(
            e,
            failed: const [
              'refused',
              'no pass',
              'dropped',
              'publish failed',
              'clear',
            ].any((w) => e.startsWith(w) && e != 'cleared, disconnected'),
          )
        : null,
  );
});
