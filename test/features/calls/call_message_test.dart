import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every message comes back as it was sent', () {
    const all = <CallMsg>[
      CallHi(),
      CallRings(),
      CallAgain(),
      CallBye(),
      CallNo('busy'),
      CallOffer('v=0', 2),
      CallAnswer('v=0', 1),
      CallIce(CallCandidate('candidate:1', mid: '0', line: 0)),
      CallAccept(
        sdp: 'v=0',
        ice: [
          CallRelay(urls: ['turn:t:3478'], username: 'u', credential: 'c'),
          CallRelay(urls: ['stun:t:3478']),
        ],
        pass: 'p',
        exp: 5,
      ),
    ];
    for (final m in all) {
      final back = CallMsg.parse(m.encode());
      expect(back.runtimeType, m.runtimeType);
      expect(back!.toJson(), m.toJson());
    }
  });

  test('anything else is nothing', () {
    for (final p in [
      '',
      'x',
      '[]',
      '{"k":"what"}',
      '{"k":"offer"}',
      '{"k":"offer","sdp":"${'x' * 9000}"}',
      '{"k":"accept","sdp":"v","ice":[{"urls":["http://x"]}],"pass":"p","exp":1}',
      '{"k":"accept","sdp":"v","ice":[],"pass":"p"}',
      '{"k":"ice","c":{"candidate":1}}',
      '{"k":"ice","c":{"candidate":"a","sdpMLineIndex":"0"}}',
    ]) {
      expect(CallMsg.parse(p), isNull, reason: p.length > 80 ? 'long' : p);
    }
  });

  test('voiceSdp: a small quiet voice, and no address in raddr', () {
    final out = voiceSdp(
      [
        'v=0',
        'm=audio 9 UDP/TLS/RTP/SAVPF 111 0',
        'a=rtpmap:111 opus/48000/2',
        'a=fmtp:111 minptime=10;useinbandfec=1',
        'a=ptime:20',
        'a=candidate:1 1 udp 1 9.9.9.9 5000 typ relay raddr 192.168.1.5 rport 40000',
        '',
      ].join('\r\n'),
    );
    expect(out, contains('a=rtpmap:111 opus/48000/2\r\na=ptime:40\r\n'));
    expect(out, contains('maxaveragebitrate=24000'));
    expect(out, contains('usedtx=1'));
    expect('ptime:'.allMatches(out), hasLength(1));
    expect(out, isNot(contains('192.168.1.5')));
    expect(out, contains('typ relay raddr 0.0.0.0 rport 0'));
    expect(out, endsWith('\r\n'));
  });

  test('talkedFor', () {
    expect(talkedFor(const Duration(seconds: 7)), '0:07');
    expect(talkedFor(const Duration(minutes: 12, seconds: 30)), '12:30');
    expect(
      talkedFor(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
    expect(talkedFor(const Duration(seconds: -4)), '0:00');
  });

  test("a push's ring needs its ticket and its end", () {
    final r = IncomingRing.fromData({
      'kind': 'call',
      'ticket': 'a' * 50,
      'until': '1800000000',
      'name': ' ',
      'label': 'Bà ngoại',
    })!;
    expect(r.name, isNull);
    expect(r.label, 'Bà ngoại');
    expect(r.person.byLink, isTrue);
    expect(r.until.toUtc(), DateTime.utc(2027, 1, 15, 8));
    expect(IncomingRing.fromData({'ticket': 'a' * 50}), isNull);
    expect(IncomingRing.fromData({'ticket': 'a b', 'until': '1'}), isNull);
  });
}
