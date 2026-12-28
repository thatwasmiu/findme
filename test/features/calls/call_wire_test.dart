import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:findme/features/calls/data/call_wire.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCallLink implements CallLink {
  bool accept = true;
  Completer<bool>? slow;
  final connects = <({String clientId, String password})>[];
  final subs = <String>[];
  final sent = <({String topic, String payload})>[];
  int disconnects = 0;

  @override
  void Function()? onDrop;
  @override
  void Function(String topic, String payload)? onMessage;

  @override
  Future<bool> connect({
    required String clientId,
    required String password,
  }) async {
    connects.add((clientId: clientId, password: password));
    return await (slow?.future ?? Future.value(accept));
  }

  @override
  void subscribe(String topic) => subs.add(topic);
  @override
  void publishOnce(String topic, String payload) =>
      sent.add((topic: topic, payload: payload));
  @override
  void disconnect() => disconnects++;
}

void main() {
  late FakeCallLink link;
  late BrokerWire wire;
  late List<CallMsg> heard;
  late int opens;

  void open(FakeAsync a, {String side = 'a'}) {
    link = FakeCallLink();
    wire = BrokerWire(link);
    heard = [];
    opens = 0;
    wire.open(
      id: 'c1',
      side: side,
      pass: 'short',
      onOpen: () {
        opens++;
        wire.send(const CallHi());
      },
      onMessage: heard.add,
    );
    a.flushMicrotasks();
  }

  test("only this call's two topics, and only the other side's words", () {
    fakeAsync((a) {
      open(a);
      expect(link.connects.single, (clientId: 'call/c1/a', password: 'short'));
      expect(link.subs, ['call/c1/b']);
      expect(link.sent.single, (topic: 'call/c1/a', payload: '{"k":"hi"}'));
      link.onMessage!('call/c1/b', '{"k":"ring"}');
      link.onMessage!('call/c1/a', '{"k":"bye"}');
      link.onMessage!('call/c1/b', 'junk');
      expect(heard.single, isA<CallRings>());
      wire.close();
      a.elapse(const Duration(seconds: 1));
      expect(link.disconnects, 1);
      expect(a.pendingTimers, isEmpty);
    });
  });

  test('dropped: comes back with the longer pass, and says what waited', () {
    fakeAsync((a) {
      open(a);
      wire.renew('long');
      expect(link.sent.last, (topic: 'pass', payload: 'long'));
      link.onDrop!();
      wire
        ..send(const CallAgain())
        ..send(const CallHi()); // said anyway on every connect
      a.elapse(const Duration(seconds: 1));
      expect(link.connects.last.password, 'long');
      expect(opens, 2);
      expect(
        [for (final m in link.sent.skip(2)) m.payload],
        ['{"k":"hi"}', '{"k":"again"}'],
      );
      wire.close();
    });
  });

  test('refused: tries again after 1, 2, 4, 8, 8 seconds', () {
    fakeAsync((a) {
      open(a);
      link
        ..accept = false
        ..onDrop!();
      a.elapse(const Duration(seconds: 23));
      expect(link.connects, hasLength(6));
      wire.close();
      a.elapse(const Duration(minutes: 1));
      expect(link.connects, hasLength(6));
    });
  });

  test('the rung phone does not fight for its place until it picks up', () {
    fakeAsync((a) {
      open(a, side: 'b');
      expect(link.subs, ['call/c1/a']);
      link.onDrop!();
      a.elapse(const Duration(seconds: 2));
      expect(link.connects, hasLength(1));
      wire.hurry();
      a.flushMicrotasks();
      expect(link.connects, hasLength(2));
      wire.close();
      a.elapse(const Duration(seconds: 1));
    });
  });

  test(
    'closed while it still connects: the last word goes, then it leaves',
    () {
      fakeAsync((a) {
        link = FakeCallLink()..slow = Completer();
        wire = BrokerWire(link)
          ..open(
            id: 'c1',
            side: 'a',
            pass: 'p',
            onOpen: () => fail('closed'),
            onMessage: (_) {},
          )
          ..send(const CallBye())
          ..close();
        link.slow!.complete(true);
        a.elapse(const Duration(seconds: 1));
        expect(link.sent.single.payload, '{"k":"bye"}');
        expect(link.disconnects, 1);
      });
    },
  );
}
