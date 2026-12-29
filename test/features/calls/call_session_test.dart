import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/calls/domain/call_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'call_fakes.dart';

const binh = CallPerson.friend('binh', 'Bình');
const viewer = CallPerson.link('L', 'Bà ngoại', name: 'Lan');
const accept = CallAccept(
  sdp: 'their offer',
  ice: [relay],
  pass: 'long pass',
  exp: 9,
);

void main() {
  late FakeWire wire;
  late FakeMedia media;
  late CallSession call;
  late int changes;

  setUp(() {
    wire = FakeWire();
    media = FakeMedia();
    changes = 0;
  });

  void run(void Function(FakeAsync a) f) =>
      fakeAsync(f, initialTime: DateTime.utc(2026, 12, 28));

  CallSession out(FakeAsync a, {Future<CallRing> Function()? ring}) =>
      call = CallSession.out(
        person: binh,
        ring:
            ring ??
            () async =>
                (id: 'c1', pass: 'short', ring: const Duration(seconds: 45)),
        wire: wire,
        media: media,
        changed: () => changes++,
        now: a.getClock(DateTime.utc(2026, 12, 28)).now,
      );

  CallSession into(
    FakeAsync a, {
    CallPerson from = binh,
    bool relayOnly = false,
    Future<CallJoin> Function(String t)? join,
  }) => call = CallSession.into(
    ring: aRing(until: DateTime.utc(2026, 12, 28, 0, 0, 45)),
    join: join ?? (_) async => joinOf(from, relayOnly: relayOnly),
    wire: wire,
    media: media,
    changed: () => changes++,
    now: a.getClock(DateTime.utc(2026, 12, 28)).now,
  );

  void go(FakeAsync a) {
    unawaited(call.start());
    a.flushMicrotasks();
  }

  void pick(FakeAsync a) {
    unawaited(call.answer());
    a.flushMicrotasks();
  }

  group('calling a friend', () {
    test('rings, is picked up, talks, hangs up', () {
      run((a) {
        out(a);
        go(a);
        expect(call.step, CallStep.calling);
        expect((wire.id, wire.side, wire.pass), ('c1', 'a', 'short'));
        expect(wire.kinds, ['hi']);
        wire.say(const CallRings());
        expect(call.step, CallStep.ringing);
        wire.say(accept);
        a.flushMicrotasks();
        expect(call.step, CallStep.connecting);
        expect(wire.renewed, ['long pass']);
        expect(wire.hurried, isTrue);
        expect(media.relayOnly, isFalse); // a friend: direct first
        expect(media.log, ['mic', 'speaker false', 'take their offer']);
        expect(wire.sent.last.toJson(), {
          'k': 'answer',
          'sdp': 'answer to their offer',
          'n': 0,
        });
        media.sound(CallSound.up);
        expect(call.step, CallStep.talking);
        a.elapse(const Duration(minutes: 3));
        expect(call.step, CallStep.talking);
        call.hangUp();
        expect(wire.kinds.last, 'bye');
        expect((wire.closed, media.closed), (true, true));
        expect(call.end, CallEnd.hungUp);
        expect(a.pendingTimers, isEmpty);
      });
    });

    test('no microphone: nobody rings', () {
      run((a) {
        media.allowed = false;
        var rang = false;
        out(
          a,
          ring: () async {
            rang = true;
            throw StateError('no');
          },
        );
        go(a);
        expect((call.end, rang), (CallEnd.noMic, false));
      });
    });

    test("the server's no", () {
      run((a) {
        out(a, ring: () => throw const CallProblem(CallEnd.noPhone));
        go(a);
        expect(call.end, CallEnd.noPhone);
      });
    });

    test('nobody picks up', () {
      run((a) {
        out(a);
        go(a);
        a.elapse(const Duration(seconds: 45));
        expect(call.end, CallEnd.noAnswer);
        expect(wire.kinds.last, 'bye');
      });
    });

    test('declined, busy', () {
      for (final (why, end) in [
        ('declined', CallEnd.declined),
        ('busy', CallEnd.busy),
      ]) {
        run((a) {
          wire = FakeWire();
          out(a);
          go(a);
          wire.say(CallNo(why));
          expect(call.end, end);
        });
      }
    });

    test(
      'they missed the answer: it goes again; an old "no" changes nothing',
      () {
        run((a) {
          out(a);
          go(a);
          wire.say(accept);
          a.flushMicrotasks();
          wire.sent.clear();
          wire
            ..say(const CallHi())
            ..say(accept)
            ..say(const CallNo('declined'));
          a.flushMicrotasks();
          expect(wire.kinds, ['answer', 'answer']);
          expect(media.log.where((l) => l.startsWith('take')), hasLength(1));
          expect(call.over, isFalse);
        });
      },
    );

    test('their ways that come before the offer wait for it', () {
      run((a) {
        out(a);
        go(a);
        wire
          ..say(const CallIce(CallCandidate('early')))
          ..say(accept);
        a.flushMicrotasks();
        wire.say(const CallIce(CallCandidate('late')));
        a.flushMicrotasks();
        expect(media.log, [
          'mic',
          'speaker false',
          'take their offer',
          'add early',
          'add late',
        ]);
        media.found(const CallCandidate('mine', mid: '0', line: 0));
        expect(wire.kinds.last, 'ice');
      });
    });

    test(
      'the sound stops: asks for a new way until it is back, or gives up',
      () {
        run((a) {
          out(a);
          go(a);
          wire.say(accept);
          a.flushMicrotasks();
          media.sound(CallSound.up);
          wire.sent.clear();
          media.sound(CallSound.shaky);
          a.elapse(const Duration(seconds: 2));
          expect(wire.sent, isEmpty); // a short gap mends itself
          a.elapse(const Duration(seconds: 1));
          expect(call.step, CallStep.mending);
          expect(wire.kinds, ['again']);
          wire.say(const CallOffer('second offer', 1));
          a.flushMicrotasks();
          expect(wire.sent.last.toJson()['n'], 1);
          media.sound(CallSound.up);
          expect(call.step, CallStep.talking);
          wire.say(const CallOffer('stale', 0));
          a.flushMicrotasks();
          expect(media.log, isNot(contains('take stale')));

          media.sound(CallSound.down);
          a.elapse(CallSession.lostAfter);
          expect(call.end, CallEnd.lost);
          expect(a.pendingTimers, isEmpty);
        });
      },
    );

    test(
      'no sound at all: over after 20 seconds; the longest call is 2 hours',
      () {
        run((a) {
          out(a);
          go(a);
          wire.say(accept);
          a.elapse(CallSession.connectWithin);
          expect(call.end, CallEnd.failed);
        });
        run((a) {
          wire = FakeWire();
          out(a);
          go(a);
          wire.say(accept);
          a.flushMicrotasks();
          media.sound(CallSound.up);
          a.elapse(CallSession.longest);
          expect(call.end, CallEnd.limit);
        });
      },
    );
  });

  group('being rung', () {
    test('rings, picks up, talks', () {
      run((a) {
        into(a);
        go(a);
        expect((wire.side, wire.pass), ('b', 'pass-b'));
        expect(wire.kinds, ['hi', 'ring']);
        expect(media.log, isEmpty); // no microphone while it only rings
        pick(a);
        expect(call.step, CallStep.connecting);
        expect(media.log, ['mic', 'speaker false']);
        expect(wire.sent.last.toJson(), {
          'k': 'accept',
          'sdp': 'offer 0',
          'ice': [relay.toJson()],
          'pass': 'pass-a',
          'exp': 99,
        });
        wire
          ..say(const CallIce(CallCandidate('theirs')))
          ..say(const CallAnswer('their answer', 0));
        a.flushMicrotasks();
        expect(media.log, [
          'mic',
          'speaker false',
          'set their answer',
          'add theirs',
        ]);
        media.sound(CallSound.up);
        wire.say(const CallBye());
        expect(call.end, CallEnd.hungUp);
        expect(a.pendingTimers, isEmpty);
      });
    });

    test(
      'a link call always goes through the relay, whatever the server says',
      () {
        run((a) {
          into(a, from: viewer);
          go(a);
          expect(call.person.link, 'L');
          pick(a);
          expect(media.relayOnly, isTrue);
        });
      },
    );

    test('a caller who comes late, or back, hears where it stands', () {
      run((a) {
        into(a);
        go(a);
        wire.sent.clear();
        wire.say(const CallHi());
        expect(wire.kinds, ['ring']);
        pick(a);
        wire.sent.clear();
        wire.say(const CallHi());
        expect(wire.kinds, ['accept']);
        wire.say(const CallAnswer('their answer', 0));
        a.flushMicrotasks();
        wire.sent.clear();
        wire.say(const CallHi());
        expect(wire.sent, isEmpty);
      });
    });

    test('they give up, or nobody picks up: missed', () {
      run((a) {
        into(a);
        go(a);
        wire.say(const CallBye());
        expect(call.end, CallEnd.missed);
      });
      run((a) {
        wire = FakeWire();
        into(a);
        go(a);
        a.elapse(const Duration(seconds: 45));
        expect(call.end, CallEnd.missed);
      });
    });

    test('declined: a caller who connects a moment later still hears it', () {
      run((a) {
        into(a);
        go(a);
        var done = false;
        unawaited(call.refuse().then((_) => done = true));
        expect(call.end, CallEnd.declined);
        expect(wire.sent.last.toJson(), {'k': 'no', 'r': 'declined'});
        wire.say(const CallHi());
        expect(wire.kinds.where((k) => k == 'no'), hasLength(2));
        a.flushMicrotasks();
        expect((done, wire.closed), (false, false));
        a.elapse(const Duration(milliseconds: 1500));
        expect((done, wire.closed), (true, true));
      });
    });

    test(
      'declined before the server let this phone in: said as soon as it can',
      () {
        run((a) {
          final j = Completer<CallJoin>();
          into(a, join: (_) => j.future);
          go(a);
          var done = false;
          unawaited(call.refuse('busy').then((_) => done = true));
          j.complete(joinOf(binh));
          a.flushMicrotasks();
          expect(wire.kinds, ['hi', 'no']);
          a.elapse(const Duration(seconds: 2));
          expect(done, isTrue);
        });
      },
    );

    test('picked up on another phone of yours: this one stops', () {
      run((a) {
        into(a);
        go(a);
        wire.say(const CallAnswer('to the other one', 0));
        expect(call.end, CallEnd.elsewhere);
      });
    });

    test('picked up before the server answered; offline for a moment', () {
      run((a) {
        var tries = 0;
        into(
          a,
          join: (_) async => ++tries < 3
              ? throw const CallProblem(CallEnd.offline)
              : joinOf(binh),
        );
        go(a);
        pick(a);
        expect(call.step, CallStep.connecting);
        a.elapse(const Duration(seconds: 3));
        expect(wire.kinds, ['hi', 'ring', 'accept']);
      });
    });

    test('the call was over already', () {
      run((a) {
        into(a, join: (_) => throw const CallProblem(CallEnd.gone));
        pick(a);
        go(a);
        expect(call.end, CallEnd.gone);
      });
    });

    test('microphone refused on picking up: the caller hears no', () {
      run((a) {
        media.allowed = false;
        into(a);
        go(a);
        pick(a);
        expect(call.end, CallEnd.noMic);
        expect(wire.kinds.last, 'no');
      });
    });

    test(
      'the network changes: makes a new offer, and takes only its answer',
      () {
        run((a) {
          into(a);
          go(a);
          pick(a);
          wire.say(const CallAnswer('a0', 0));
          a.flushMicrotasks();
          media.sound(CallSound.up);
          a.elapse(const Duration(minutes: 1));
          wire.sent.clear();
          wire
            ..say(const CallAgain())
            ..say(const CallAgain()); // asked twice: the same offer again
          a.flushMicrotasks();
          expect(media.offers, 2);
          expect(wire.sent.map((m) => m.toJson()['n']).toSet(), {1});
          wire.say(const CallAnswer('a0 once more', 0));
          a.flushMicrotasks();
          expect(media.log, isNot(contains('set a0 once more')));
          wire.say(const CallAnswer('a1', 1));
          a.flushMicrotasks();
          expect(media.log.last, 'set a1');

          media.sound(CallSound.down);
          a.elapse(const Duration(milliseconds: 100));
          expect(call.step, CallStep.mending);
          expect(wire.kinds.last, 'offer');
        });
      },
    );
  });

  group('the sound starts where the button says', () {
    test('at the ear, calling and called', () {
      run((a) {
        out(a);
        go(a);
        expect(call.speaker, isFalse);
        expect(media.log, ['mic', 'speaker false']);
      });
      media = FakeMedia();
      wire = FakeWire();
      run((a) {
        into(a);
        go(a);
        pick(a);
        expect(call.speaker, isFalse);
        expect(media.log.take(2), ['mic', 'speaker false']);
      });
    });

    test('on the loudspeaker when it was pressed before picking up', () {
      run((a) {
        into(a);
        go(a);
        unawaited(call.loud(on: true));
        pick(a);
        expect(media.log.last, 'speaker true');
        expect(media.log, isNot(contains('speaker false')));
      });
    });

    test('a phone that refuses still has its call', () {
      run((a) {
        media.speakerFails = true;
        into(a);
        go(a);
        pick(a);
        expect(call.over, isFalse);
        expect(wire.kinds.last, 'accept');
      });
    });
  });

  test('mute and speaker', () {
    run((a) {
      out(a);
      go(a);
      unawaited(call.mute(on: true));
      unawaited(call.loud(on: true));
      expect((call.muted, call.speaker), (true, true));
      expect(media.log, containsAll(['mute true', 'speaker true']));
    });
  });
}
