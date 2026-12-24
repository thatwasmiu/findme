import 'dart:async';
import 'dart:io';

import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real MQTT client against a tiny broker on this machine (loopback only).
void main() {
  Future<({String url, HttpServer server})> broker({
    required bool answersPings,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final ws = await WebSocketTransformer.upgrade(
        req,
        protocolSelector: (p) => p.first,
      );
      ws.listen((data) {
        final type = (data as List<int>).first >> 4;
        if (type == 1) ws.add([0x20, 0x02, 0x00, 0x00]); // CONNECT -> CONNACK
        if (type == 12 && answersPings) ws.add([0xD0, 0x00]); // PINGRESP
      });
    });
    addTearDown(() => server.close(force: true));
    return (url: 'ws://127.0.0.1:${server.port}', server: server);
  }

  Future<bool> drops({required bool answersPings}) async {
    final b = await broker(answersPings: answersPings);
    final link = MqttLiveLink(b.url, keepAliveS: 1, pongWithinS: 1);
    addTearDown(link.disconnect);
    final dropped = Completer<bool>();
    link.onDrop = () => dropped.complete(true);
    expect(await link.connect(clientId: 'a/phone-1', password: 'p'), isTrue);
    return await dropped.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () => false,
    );
  }

  test(
    'no answer to a ping (dead connection): onDrop, so the sender reconnects',
    () async {
      expect(await drops(answersPings: false), isTrue);
    },
  );

  test('pings answered: the connection stays', () async {
    expect(await drops(answersPings: true), isFalse);
  });
}
