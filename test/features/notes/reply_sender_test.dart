import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:findme/features/notes/data/reply_sender.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeReplyLink implements ReplyLink {
  bool accept = true;
  bool throwOnSend = false;
  final connects = <({String clientId, String password})>[];
  final sent = <({String topic, String payload})>[];
  int disconnects = 0;

  @override
  void Function()? onDrop;

  @override
  Future<bool> connect({
    required String clientId,
    required String password,
  }) async {
    connects.add((clientId: clientId, password: password));
    return accept;
  }

  @override
  void publishOnce(String topic, String payload) {
    if (throwOnSend) throw StateError('not connected');
    sent.add((topic: topic, payload: payload));
  }

  @override
  void disconnect() => disconnects++;
}

void main() {
  final room = 'r' * 22;
  final at = DateTime.utc(2026, 12, 23, 1);
  late FakeReplyLink link;
  IngestToken? token;
  String? pass;
  var passAsks = 0;

  ReplySender sender() => ReplySender(
    link,
    () async => token,
    (t) async {
      passAsks++;
      return pass;
    },
    now: () => at,
    random: Random(1),
  );

  setUp(() {
    link = FakeReplyLink();
    token = (token: 'ingest', sub: 'me');
    pass = 'PASS';
    passAsks = 0;
  });

  test(
    'a reply goes to chat/<me>/<room>, not retained, with the time',
    () async {
      final s = sender();
      expect(await s.send(room, '  Sắp tới rồi  '), isTrue);
      expect(link.connects.single.clientId, startsWith('me/reply-'));
      expect(link.connects.single.password, 'PASS');
      expect(link.sent.single.topic, 'chat/me/$room');
      expect(jsonDecode(link.sent.single.payload), {
        't': 'Sắp tới rồi',
        'at': at.millisecondsSinceEpoch,
      });
      s.close();
    },
  );

  test('a second reply reuses the connection; a quiet minute closes it', () {
    fakeAsync((async) {
      final s = sender();
      unawaited(s.send(room, 'one'));
      async.flushMicrotasks();
      unawaited(s.send(room, 'two'));
      async.flushMicrotasks();
      expect(link.connects, hasLength(1));
      expect(link.sent, hasLength(2));
      async.elapse(ReplySender.idle);
      expect(link.disconnects, 1);
      unawaited(s.send(room, 'three'));
      async.flushMicrotasks();
      expect(link.connects, hasLength(2));
    });
  });

  test('no token, no pass, refused or a broken send: false', () async {
    token = null;
    expect(await sender().send(room, 'hi'), isFalse);
    token = (token: 'ingest', sub: 'me');
    pass = null;
    expect(await sender().send(room, 'hi'), isFalse);
    pass = 'PASS';
    link.accept = false;
    expect(await sender().send(room, 'hi'), isFalse);
    link
      ..accept = true
      ..throwOnSend = true;
    final s = sender();
    expect(await s.send(room, 'hi'), isFalse);
    link.throwOnSend = false;
    expect(await s.send(room, 'hi'), isTrue); // reconnects
    expect(link.connects, hasLength(3));
  });

  test('empty or over 300 characters never goes out', () async {
    final s = sender();
    expect(await s.send(room, '   '), isFalse);
    expect(await s.send(room, 'x' * 301), isFalse);
    expect(await s.send(room, '😀' * 300), isTrue); // characters, not bytes
    expect(passAsks, 1);
  });
}
