import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/calls/domain/call_session.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/domain/live_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `call/<id>/<side>`: each side writes its own and reads the other's; the broker lets a call's pass do nothing else.
String callTopic(String id, String side) => 'call/$id/$side';

/// A call's own connection to the live broker, apart from the tracker's. Never logs a message, the pass or the call.
class BrokerWire implements CallWire {
  BrokerWire(this._link) {
    _link.onDrop = () {
      _up = false;
      _later();
    };
  }

  final CallLink _link;

  static const _limit = Duration(seconds: 12);
  static const _most = Duration(seconds: 8);

  /// The last word before leaving gets this long.
  static const _flush = Duration(milliseconds: 500);

  String? _id;
  late String _side;
  late String _pass;
  late void Function() _onOpen;
  bool _up = false;
  bool _closed = false;
  bool _connecting = false;
  bool _hurry = false;
  Duration _wait = const Duration(seconds: 1);
  Timer? _retry;
  final _waiting = <CallMsg>[];

  @override
  void open({
    required String id,
    required String side,
    required String pass,
    required void Function() onOpen,
    required void Function(CallMsg m) onMessage,
  }) {
    _id = id;
    _side = side;
    _pass = pass;
    _onOpen = onOpen;
    // While it only rings, another phone of yours may take the same place at the broker: no fight over it.
    if (side == 'b') _wait = const Duration(seconds: 3);
    final theirs = callTopic(id, side == 'a' ? 'b' : 'a');
    _link.onMessage = (topic, payload) {
      if (_closed || topic != theirs) return;
      final m = CallMsg.parse(payload);
      if (m != null) onMessage(m);
    };
    unawaited(_connect());
  }

  Future<void> _connect() async {
    if (_closed || _up || _connecting) return;
    _connecting = true;
    _retry?.cancel();
    final id = _id!;
    var ok = false;
    try {
      ok = await _link
          .connect(clientId: callTopic(id, _side), password: _pass)
          .timeout(
            _limit,
            onTimeout: () {
              _link.disconnect();
              return false;
            },
          );
    } on Object {
      ok = false;
    }
    _connecting = false;
    if (_closed) {
      if (ok) _leave();
      return;
    }
    if (!ok) return _later();
    try {
      _link.subscribe(callTopic(id, _side == 'a' ? 'b' : 'a'));
    } on Object {
      return _later();
    }
    _up = true;
    _onOpen();
    _drain();
  }

  void _drain() {
    final all = [..._waiting];
    _waiting.clear();
    all.forEach(_put);
  }

  void _later() {
    if (_closed) return;
    _retry?.cancel();
    _retry = Timer(_wait, () => unawaited(_connect()));
    final next = _wait * 2;
    _wait = next > _most ? _most : next;
  }

  void _put(CallMsg m) {
    try {
      _link.publishOnce(callTopic(_id!, _side), m.encode());
    } on Object {
      // dropped meanwhile: the reconnect says the latest again
    }
  }

  @override
  void send(CallMsg m) {
    if (_closed) return;
    if (_up) {
      _put(m);
    } else if (m is! CallHi && _waiting.length < 50) {
      _waiting.add(m);
    }
  }

  @override
  void renew(String pass) {
    _pass = pass;
    if (!_up || _closed) return;
    try {
      _link.publishOnce(passTopic, pass);
    } on Object {
      // dropped meanwhile: the reconnect uses it
    }
  }

  @override
  void hurry() {
    if (!_hurry) _wait = const Duration(seconds: 1);
    _hurry = true;
    if (_id != null && !_up) unawaited(_connect());
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _retry?.cancel();
    if (_up) _leave();
  }

  void _leave() {
    if (_connecting) return;
    _drain();
    Timer(_flush, _link.disconnect);
  }
}

/// A new connection for one call; null when no broker is configured (`MQTT_URL`).
final callWireProvider = Provider<CallWire Function()?>((ref) {
  final url = ref.watch(appConfigProvider).mqttUrl;
  return url == null
      ? null
      : () => BrokerWire(MqttLiveLink(url, keepAliveS: 20, pongWithinS: 8));
});
