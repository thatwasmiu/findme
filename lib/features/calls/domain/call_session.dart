import 'dart:async';

import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';

/// The broker connection of one call: reconnects by itself, only this call's two topics.
abstract interface class CallWire {
  /// Connects as side [side] (`a` rang, `b` was rung). [onOpen] runs after each connect.
  void open({
    required String id,
    required String side,
    required String pass,
    required void Function() onOpen,
    required void Function(CallMsg m) onMessage,
  });
  void send(CallMsg m);

  /// A longer pass for this call.
  void renew(String pass);

  /// The call is on: reconnect fast from now on, and at once if the connection is down.
  void hurry();

  /// Sends what is left, then disconnects.
  void close();
}

enum CallSound { up, shaky, down }

/// The microphone and the sound.
abstract interface class CallMedia {
  void listen({
    required void Function(CallSound s) onSound,
    required void Function(CallCandidate c) onCandidate,
  });

  /// Asks for the microphone; throws a [CallProblem].
  Future<void> mic();

  /// An offer for the other side; the first one opens the connection. Later ones look for a new way ([CallOffer]).
  Future<String> offer(List<CallRelay> ice, {required bool relayOnly});

  /// The answer to their offer; the first one opens the connection.
  Future<String> answer(
    String offer,
    List<CallRelay> ice, {
    required bool relayOnly,
  });

  /// Their answer to our offer.
  Future<void> answered(String sdp);
  Future<void> candidate(CallCandidate c);
  Future<void> mute({required bool on});
  Future<void> speaker({required bool on});
  Future<void> close();
}

/// One voice call from this phone's side, from the ring to the end. It knows no Flutter, no broker and no WebRTC (those
/// are [CallWire] and [CallMedia]), so the whole call is tested without a phone.
///
/// The one who is rung makes the offers; the caller answers them and asks for a new one when its sound stops. Each side
/// says its latest words again when the other reconnects ([CallHi]), so nothing is lost with a dropped connection.
class CallSession {
  CallSession.out({
    required this.person,
    required Future<CallRing> Function() this._ring,
    required this._wire,
    required this._media,
    required this._changed,
    this._now = DateTime.now,
  }) : incoming = false,
       _join = null,
       _until = null,
       step = CallStep.asking {
    _listen();
  }

  CallSession.into({
    required IncomingRing ring,
    required Future<CallJoin> Function(String ticket) join,
    required this._wire,
    required this._media,
    required this._changed,
    this._now = DateTime.now,
  }) : incoming = true,
       person = ring.person,
       _ring = null,
       _join = (() => join(ring.ticket)),
       _until = ring.until,
       step = CallStep.incoming {
    _listen();
  }

  /// Rung, not calling.
  final bool incoming;
  CallPerson person;
  CallStep step;
  CallEnd? end;

  /// When the sound began.
  DateTime? since;
  bool muted = false;
  bool speaker = false;

  final Future<CallRing> Function()? _ring;
  final Future<CallJoin> Function()? _join;
  final DateTime? _until;
  final CallWire _wire;
  final CallMedia _media;
  final void Function() _changed;
  final DateTime Function() _now;

  static const connectWithin = Duration(seconds: 20);
  static const lostAfter = Duration(seconds: 25);
  static const longest = Duration(hours: 2);

  /// A short gap mends itself.
  static const _shaky = Duration(milliseconds: 2500);
  static const _askAgain = Duration(seconds: 5);

  /// How long a "no" stays there for a caller who connects a moment later.
  static const _linger = Duration(milliseconds: 1500);

  /// Refused before the server let this phone in: how long to go on trying to say so.
  static const _lingerMost = Duration(seconds: 8);

  final _timers = <String, Timer>{};
  CallJoin? _in;
  bool _open = false;
  bool _wantAnswer = false;
  Completer<void>? _refused;
  String? _no;

  // The offers: this side made them (rung) or answers them (caller).
  String? _offer;
  int _n = 0;
  DateTime? _offeredAt;
  bool _settled = false; // the newest offer has its answer in place
  CallAccept? _accept;
  String? _reply;
  List<CallRelay> _ice = const [];
  bool _relayOnly = false;
  final _early = <CallCandidate>[];
  Future<void> _work = Future.value();

  bool get over => step == CallStep.ended;

  void _listen() => _media.listen(
    onSound: _sound,
    onCandidate: (c) {
      if (!over) _wire.send(CallIce(c));
    },
  );

  /// Calling: the microphone first, so nobody's phone rings for a call that can't be had. Rung: join, and tell the caller
  /// that this phone rings.
  Future<void> start() => incoming ? _startIn() : _startOut();

  Future<void> _startOut() async {
    try {
      await _openMic();
      if (over) return;
      final r = await _ring!();
      if (over) return;
      _wire.open(
        id: r.id,
        side: 'a',
        pass: r.pass,
        onOpen: () => _wire.send(const CallHi()),
        onMessage: _callerHears,
      );
      _open = true;
      _go(CallStep.calling);
      _after('ring', r.ring, () => _finish(CallEnd.noAnswer, tell: true));
    } on CallProblem catch (e) {
      _finish(e.why);
    } on Object {
      _finish(CallEnd.failed);
    }
  }

  Future<void> _startIn() async {
    final left = _until!.difference(_now());
    if (left <= Duration.zero) return _finish(CallEnd.missed);
    _after('ring', left, () => _finish(CallEnd.missed));
    var wait = const Duration(seconds: 1);
    while (true) {
      try {
        final j = await _join!();
        if (over && _no == null) return;
        _in = j;
        person = j.from;
        _relayOnly = j.relayOnly || j.from.byLink;
        _ice = j.ice;
        _wire.open(
          id: j.id,
          side: 'b',
          pass: j.pass,
          onOpen: () {
            _wire.send(const CallHi());
            _sayAgain();
          },
          onMessage: _rungHears,
        );
        _open = true;
        if (over) {
          return _closeIn(_linger); // refused before the server answered
        }
        _changed();
        if (_wantAnswer) await _pickUp();
        return;
      } on CallProblem catch (e) {
        // A phone that just woke up may have no connection for a moment.
        if (e.why == CallEnd.offline &&
            (!over || _no != null) &&
            _now().isBefore(_until)) {
          await Future<void>.delayed(wait);
          wait *= 2;
          if (!over || _no != null) continue;
          return;
        }
        return _finish(_wantAnswer ? e.why : CallEnd.missed);
      } on Object {
        return _finish(_wantAnswer ? CallEnd.failed : CallEnd.missed);
      }
    }
  }

  /// Pick up. Before the server has let this phone in, it waits for that.
  Future<void> answer() async {
    if (!incoming || over || _wantAnswer) return;
    _wantAnswer = true;
    _stop('ring');
    _after('connect', connectWithin, () => _finish(CallEnd.failed, tell: true));
    _go(CallStep.connecting);
    if (_in != null) await _pickUp();
  }

  Future<void> _pickUp() async {
    final j = _in!;
    _wire.hurry();
    try {
      await _openMic();
      if (over) return;
      final sdp = await _media.offer(j.ice, relayOnly: _relayOnly);
      if (over) return;
      _offer = sdp;
      _offeredAt = _now();
      _wire.send(
        _accept = CallAccept(
          sdp: sdp,
          ice: j.peerIce,
          pass: j.peerPass,
          exp: j.peerExp,
        ),
      );
      _after(
        'connect',
        connectWithin,
        () => _finish(CallEnd.failed, tell: true),
      );
    } on CallProblem catch (e) {
      _wire.send(const CallNo('declined'));
      _finish(e.why);
    } on Object {
      _finish(CallEnd.failed, tell: true);
    }
  }

  /// The microphone, and the sound where the speaker button says it is: at first the earpiece, or a headset. Left alone,
  /// Android's side starts every call on the loudspeaker, and the other one hears an echo.
  Future<void> _openMic() async {
    await _media.mic();
    if (over) return;
    try {
      await _media.speaker(on: speaker);
    } on Object {
      // No reason to lose the call: the button still works.
    }
  }

  /// Not now: the caller hears `declined`, or `busy`. Done once it had time to reach them.
  Future<void> refuse([String why = 'declined']) {
    if (over || _wantAnswer) return Future.value();
    final done = _refused = Completer<void>();
    _no = why;
    if (_open) _wire.send(CallNo(why));
    _finish(CallEnd.declined, linger: true);
    return done.future;
  }

  void hangUp() => _finish(CallEnd.hungUp, tell: true);

  Future<void> mute({required bool on}) async {
    if (over) return;
    muted = on;
    _changed();
    await _media.mute(on: on);
  }

  Future<void> loud({required bool on}) async {
    if (over) return;
    speaker = on;
    _changed();
    await _media.speaker(on: on);
  }

  // ---- what they say ----

  void _callerHears(CallMsg m) {
    if (over) return;
    switch (m) {
      case CallHi(): // they reconnected
        final reply = _reply;
        if (reply != null) _wire.send(CallAnswer(reply, _n));
      case CallRings():
        if (step == CallStep.calling) _go(CallStep.ringing);
      case CallNo(:final reason):
        if (_offer == null) {
          _finish(reason == 'busy' ? CallEnd.busy : CallEnd.declined);
        }
      case CallBye():
        _finish(_offer == null ? CallEnd.declined : CallEnd.hungUp);
      case CallAccept():
        if (_offer == null) {
          _stop('ring');
          _ice = m.ice;
          _relayOnly = person.byLink;
          _wire
            ..renew(m.pass)
            ..hurry();
          _go(CallStep.connecting);
          _after(
            'connect',
            connectWithin,
            () => _finish(CallEnd.failed, tell: true),
          );
          _take(m.sdp, 0);
        } else if (_n == 0) {
          _take(m.sdp, 0);
        }
      case CallOffer(:final sdp, :final n):
        if (_offer != null) _take(sdp, n);
      case CallIce(:final c):
        _hint(c);
      case CallAnswer() || CallAgain():
        break; // the other side's part
    }
  }

  void _rungHears(CallMsg m) {
    if (over) {
      // A caller who connects just now hears the "no" again.
      if (_no != null && m is CallHi) _wire.send(CallNo(_no));
      return;
    }
    switch (m) {
      case CallHi():
        _sayAgain();
      case CallBye():
        _finish(_wantAnswer ? CallEnd.hungUp : CallEnd.missed);
      case CallAnswer(:final sdp, :final n):
        if (!_wantAnswer) return _finish(CallEnd.elsewhere);
        if (_offer == null || _settled || n != _n) return;
        _settled = true;
        _then(() async {
          await _media.answered(sdp);
          await _hints();
        });
      case CallIce(:final c):
        if (!_wantAnswer) return _finish(CallEnd.elsewhere);
        _hint(c);
      case CallAgain():
        if (_accept != null) unawaited(_reoffer());
      case CallRings() || CallAccept() || CallNo() || CallOffer():
        break; // the other side's part
    }
  }

  /// This side's latest words, for a caller who may have missed them.
  void _sayAgain() {
    final offer = _offer;
    if (_no != null) {
      _wire.send(CallNo(_no));
    } else if (_accept == null) {
      _wire.send(const CallRings());
    } else if (!_settled && offer != null) {
      _wire.send(_n == 0 ? _accept! : CallOffer(offer, _n));
    }
  }

  // ---- the way the sound takes ----

  /// Answers their offer; the same one again (they missed the answer) gets the same answer.
  void _take(String sdp, int n) {
    if (_offer != null && n == _n) {
      final reply = _reply;
      if (reply != null) _wire.send(CallAnswer(reply, n));
      return;
    }
    if (_offer != null && n < _n) return;
    _offer = sdp;
    _n = n;
    _reply = null;
    _settled = false;
    _then(() async {
      if (n != _n) return;
      final reply = await _media.answer(sdp, _ice, relayOnly: _relayOnly);
      if (over || n != _n) return;
      _settled = true;
      _reply = reply;
      _wire.send(CallAnswer(reply, n));
      await _hints();
    });
  }

  /// A new offer, or the last one again if it was only just made.
  Future<void> _reoffer() async {
    final at = _offeredAt;
    final last = _offer;
    if (at == null || last == null || over) return;
    if (!_settled && _now().difference(at) < const Duration(seconds: 4)) {
      _sayAgain();
      return;
    }
    _offeredAt = _now();
    _settled = false;
    final n = ++_n;
    _then(() async {
      final sdp = await _media.offer(_ice, relayOnly: _relayOnly);
      if (over || n != _n) return;
      _offer = sdp;
      _wire.send(CallOffer(sdp, n));
    });
  }

  void _hint(CallCandidate c) {
    if (_settled) {
      _then(() => _media.candidate(c), quiet: true);
    } else {
      _early.add(c);
    }
  }

  Future<void> _hints() async {
    final all = [..._early];
    _early.clear();
    for (final c in all) {
      try {
        await _media.candidate(c);
      } on Object {
        // one from before the last change: no use any more
      }
    }
  }

  /// One step after the other: WebRTC takes no new description while it works on one.
  void _then(Future<void> Function() f, {bool quiet = false}) {
    _work = _work.then((_) async {
      if (over) return;
      try {
        await f();
      } on Object {
        // Before the first sound there is nothing to fall back on; later the next try mends it.
        if (!quiet && since == null) _finish(CallEnd.failed, tell: true);
      }
    });
  }

  void _sound(CallSound s) {
    if (over) return;
    if (s == CallSound.up) {
      ['connect', 'shaky', 'lost', 'again'].forEach(_stop);
      if (since == null) {
        since = _now();
        _after('longest', longest, () => _finish(CallEnd.limit, tell: true));
      }
      _go(CallStep.talking);
    } else if (since != null && !_timers.containsKey('lost')) {
      // Before the first sound, `connect` decides.
      _after('lost', lostAfter, () => _finish(CallEnd.lost, tell: true));
      _after('shaky', s == CallSound.down ? Duration.zero : _shaky, _mend);
    }
  }

  void _mend() {
    _go(CallStep.mending);
    if (incoming) {
      unawaited(_reoffer());
    } else {
      _wire.send(const CallAgain());
    }
    _after('again', _askAgain, _mend);
  }

  // ---- steps ----

  void _go(CallStep s) {
    if (over || step == s) return;
    step = s;
    _changed();
  }

  void _after(String name, Duration d, void Function() f) {
    _stop(name);
    _timers[name] = Timer(d, () {
      _timers.remove(name);
      f();
    });
  }

  void _stop(String name) => _timers.remove(name)?.cancel();

  Timer? _closing;
  void _closeIn(Duration d) {
    _closing?.cancel();
    _closing = Timer(d, () {
      _wire.close();
      if (_refused case final done? when !done.isCompleted) done.complete();
    });
  }

  void _finish(CallEnd why, {bool tell = false, bool linger = false}) {
    if (over) return;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    if (tell && _open) _wire.send(const CallBye());
    if (linger) {
      _closeIn(_open ? _linger : _lingerMost);
    } else {
      _wire.close();
    }
    unawaited(_media.close());
    end = why;
    step = CallStep.ended;
    _changed();
  }
}
