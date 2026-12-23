import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The longest reply, like a viewer's note (travel-heatmap lambdas/src/notes.ts, broker/src/payload.ts).
const maxReply = 300;

/// Characters the way the server counts them (an emoji is one).
int replyLength(String s) => s.trim().runes.length;

/// `chat/<account id>/<room>`: the broker forwards it to that one viewer page, if it is open, and keeps nothing.
String chatTopic(String sub, String room) => 'chat/$sub/$room';

/// `{"t": text, "at": epoch ms}`, what the link page reads (web/src/notes.ts parseReply).
String replyPayload(String text, DateTime at) =>
    jsonEncode({'t': text, 'at': at.millisecondsSinceEpoch});

/// Replies to share link viewers (travel-heatmap chapter 31) over the live broker, with the same pass as live
/// positions (`/mqtt-pass` with the ingest token; it carries `chat`). Its own connection (`<sub>/reply-<random>`), so
/// it never touches the tracker's; opened for a reply and closed after a quiet minute. Never logs the text, the room
/// or the pass.
class ReplySender {
  ReplySender(
    this._link,
    this._token,
    this._pass, {
    DateTime Function()? now,
    Random? random,
  }) : _now = now ?? DateTime.now,
       _suffix = List.generate(
         4,
         (_) => (random ?? Random.secure())
             .nextInt(256)
             .toRadixString(16)
             .padLeft(2, '0'),
       ).join() {
    _link.onDrop = () => _up = null;
  }

  final ReplyLink _link;
  final Future<IngestToken?> Function() _token;
  final Future<String?> Function(String ingestToken) _pass;
  final DateTime Function() _now;
  final String _suffix;

  static const _limit = Duration(seconds: 20);
  static const idle = Duration(minutes: 1);

  /// The account id while connected.
  String? _up;
  Timer? _close;
  Future<String?>? _connecting;

  /// True once the broker took it (not that the page got it: a closed page gets nothing).
  Future<bool> send(String room, String text) async {
    final t = text.trim();
    if (t.isEmpty || replyLength(t) > maxReply) return false;
    final sub = _up ?? await (_connecting ??= _connect());
    if (sub == null) return false;
    try {
      _link.publishOnce(chatTopic(sub, room), replyPayload(t, _now()));
    } on Object {
      _up = null;
      return false;
    }
    _close?.cancel();
    _close = Timer(idle, close);
    return true;
  }

  Future<String?> _connect() async {
    try {
      final t = await _token().timeout(_limit);
      if (t == null) return null;
      final pass = await _pass(t.token).timeout(_limit);
      if (pass == null) return null;
      final ok = await _link
          .connect(clientId: '${t.sub}/reply-$_suffix', password: pass)
          .timeout(
            _limit,
            onTimeout: () {
              _link.disconnect();
              return false;
            },
          );
      return _up = ok ? t.sub : null;
    } on Object {
      return null;
    } finally {
      _connecting = null;
    }
  }

  void close() {
    _close?.cancel();
    _close = null;
    _up = null;
    _link.disconnect();
  }
}

/// null when no broker is configured (`MQTT_URL`): notes still arrive, there is no live reply.
final replySenderProvider = Provider<ReplySender?>((ref) {
  final url = ref.watch(appConfigProvider).mqttUrl;
  if (url == null) return null;
  final sender = ReplySender(
    MqttLiveLink(url),
    ref.watch(trackerStoreProvider).token,
    ref.watch(ingestClientProvider).mqttPass,
  );
  ref.onDispose(sender.close);
  return sender;
});
