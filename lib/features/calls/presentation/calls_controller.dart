import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/calls/data/call_channel.dart';
import 'package:findme/features/calls/data/call_media.dart';
import 'package:findme/features/calls/data/call_wire.dart';
import 'package:findme/features/calls/data/calls_repository.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_session.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The name a call shows: the friend's, or who holds which link.
String callName(CallPerson p) => p.byLink
    ? (p.name == null ? s.callAnyone(p.label!) : s.noteFrom(p.name, p.label!))
    : (p.name ?? s.callSomeone);

/// The call on the screen. Null: none.
@immutable
class CallView {
  const CallView({
    required this.person,
    required this.incoming,
    required this.step,
    required this.muted,
    required this.speaker,
    this.end,
    this.since,
    this.linkOff = false,
  });

  final CallPerson person;
  final bool incoming;
  final CallStep step;
  final CallEnd? end;
  final DateTime? since;
  final bool muted;
  final bool speaker;

  /// Calls from this link were just switched off here.
  final bool linkOff;

  bool get ended => step == CallStep.ended;
}

/// The one call of this phone, while signed in: calls a friend, takes the rings Android hands over (or a tapped push on an
/// iPhone), and tells Android what to show meanwhile. A second ring during a call hears "busy".
class CallsController extends Notifier<CallView?> {
  CallSession? _now;
  IncomingRing? _ring;
  bool _linkOff = false;
  Timer? _clear;
  CallStep? _told;
  final _seen = <String>{};

  /// How long the end stays on the screen.
  static const endShown = Duration(seconds: 4);

  /// With something to do about it (the microphone).
  static const problemShown = Duration(seconds: 15);

  @override
  CallView? build() {
    if (!ref.watch(signedInProvider)) return null; // signing out ends the call
    final channel = ref.watch(callChannelProvider);
    if (ref.watch(callWireProvider) == null) return null;
    channel.listen(_heard);
    ref.onDispose(() {
      channel.listen(null);
      _clear?.cancel();
      final call = _now;
      final ring = _ring;
      _now = null;
      if (call == null || call.over) return;
      if (ring != null) unawaited(channel.over(ring, missed: false));
      call.hangUp();
      unawaited(channel.ended());
    });
    unawaited(
      channel.take().then((w) {
        if (w != null && ref.mounted) _heard(w);
      }),
    );
    return null;
  }

  bool get _busy => _now != null && !_now!.over;

  void _heard(CallWord w) {
    final ring = w.ring;
    switch (w.act) {
      case CallAct.ring:
        if (ring != null) incoming(ring);
      case CallAct.answer:
        if (ring != null && ring.ticket != _ring?.ticket) incoming(ring);
        answer();
      case CallAct.decline:
        decline();
      case CallAct.hangUp:
        hangUp();
    }
  }

  /// Someone rings. The same ring twice (Android's and the push's) is one.
  void incoming(IncomingRing ring) {
    if (!_seen.add(ring.ticket)) return;
    final wire = ref.read(callWireProvider);
    if (wire == null) return;
    CallSession make(void Function() changed) => CallSession.into(
      ring: ring,
      join: (t) => _signedIn(() => ref.read(callsRepositoryProvider).join(t)),
      wire: wire(),
      media: ref.read(callMediaProvider)(),
      changed: changed,
    );
    if (_busy) {
      // One call at a time: the caller hears "busy", this phone goes on talking.
      final other = make(() {});
      unawaited(other.start());
      unawaited(other.refuse('busy'));
      unawaited(ref.read(callChannelProvider).over(ring, missed: true));
      return;
    }
    late final CallSession call;
    call = make(() => _changed(call));
    _ring = ring;
    _take(call);
  }

  /// Rings a friend.
  void call(Friend f) {
    final wire = ref.read(callWireProvider);
    if (wire == null || _busy) return;
    _ring = null;
    late final CallSession call;
    call = CallSession.out(
      person: CallPerson.friend(f.id, f.name, avatar: f.avatar),
      ring: () =>
          _signedIn(() => ref.read(callsRepositoryProvider).ringFriend(f.id)),
      wire: wire(),
      media: ref.read(callMediaProvider)(),
      changed: () => _changed(call),
    );
    _take(call);
  }

  void _take(CallSession call) {
    _clear?.cancel();
    _linkOff = false;
    _told = null;
    _now = call;
    _changed(call);
    unawaited(call.start());
  }

  /// The API with the session's own errors: signed out elsewhere ends the call and says so.
  Future<T> _signedIn<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on AuthExpired {
      if (ref.mounted) ref.read(authControllerProvider.notifier).expired();
      throw const CallProblem(CallEnd.off);
    } on AccountMissing {
      throw const CallProblem(CallEnd.off);
    }
  }

  /// Picks up, once the app is on the screen: Android gives the microphone only then.
  void answer() {
    final c = _now;
    if (c == null || !c.incoming || c.over) return;
    unawaited(ref.read(appShownProvider)().then((_) async => await c.answer()));
  }

  void decline() {
    final c = _now;
    if (c != null && c.incoming) unawaited(c.refuse());
  }

  void hangUp() => _now?.hangUp();

  Future<void> mute({required bool on}) => _now?.mute(on: on) ?? Future.value();

  Future<void> speaker({required bool on}) async {
    final c = _now;
    if (c == null) return;
    try {
      await c.loud(on: on);
    } on Object catch (e, st) {
      reportQuiet('calls: speaker', e, st);
    }
    _tell(c);
  }

  /// The end, or its message, is read.
  void close() {
    if (_now?.over ?? true) {
      _clear?.cancel();
      _now = null;
      state = null;
    }
  }

  /// "Turn off calls from this link": whoever holds it can't ring any more.
  Future<bool> stopLink() async {
    final c = _now;
    final link = c?.person.link;
    if (c == null || link == null) return false;
    try {
      await ref.read(sharesRepositoryProvider).edit(link, calls: false);
    } on Object {
      return false;
    }
    _linkOff = true;
    if (identical(c, _now) && ref.mounted) {
      _show(c);
      if (c.step == CallStep.incoming) unawaited(c.refuse());
    }
    return true;
  }

  void _show(CallSession c) => state = CallView(
    person: c.person,
    incoming: c.incoming,
    step: c.step,
    end: c.end,
    since: c.since,
    muted: c.muted,
    speaker: c.speaker,
    linkOff: _linkOff,
  );

  void _changed(CallSession c) {
    if (!ref.mounted || !identical(c, _now)) return;
    _show(c);
    _tell(c);
    if (c.over) {
      _clear?.cancel();
      _clear = Timer(c.end == CallEnd.noMic ? problemShown : endShown, close);
    }
  }

  /// Android's half follows the call: the ringing stops, the call's own notification comes and goes, the tone plays.
  void _tell(CallSession c) {
    final channel = ref.read(callChannelProvider);
    final before = _told;
    _told = c.step;
    final ring = _ring;
    if (ring != null &&
        before == CallStep.incoming &&
        c.step != CallStep.incoming) {
      unawaited(channel.over(ring, missed: c.end == CallEnd.missed));
    }
    if (c.over) {
      if (before != CallStep.ended) unawaited(channel.ended());
      return;
    }
    final tone = c.step == CallStep.ringing;
    if (tone || before == CallStep.ringing) {
      if (before != c.step) unawaited(channel.tone(on: tone));
    }
    // From here on the microphone is on (`asking` is still the permission).
    if (c.step != CallStep.incoming && c.step != CallStep.asking) {
      unawaited(
        channel.talking(callName(c.person), speaker: c.speaker, since: c.since),
      );
    }
  }
}

final callsControllerProvider = NotifierProvider<CallsController, CallView?>(
  CallsController.new,
);

/// Calls can be made from this phone: the server has them set up, this build has a broker, and it is a phone.
final canCallProvider = Provider<bool>(
  (ref) =>
      ref.watch(appConfigProvider).mqttUrl != null &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) &&
      ref.watch(friendsControllerProvider.select((f) => f.me?.calls ?? false)),
);

/// Waits until the app is on the screen, at most a few seconds.
final appShownProvider = Provider<Future<void> Function()>(
  (_) => () async {
    for (var i = 0; i < 50; i++) {
      final now = WidgetsBinding.instance.lifecycleState;
      if (now == null || now == AppLifecycleState.resumed) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  },
);
