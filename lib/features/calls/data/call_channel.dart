import 'dart:async';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What Android's side says: a phone rings ([ring]), and what was tapped on its notification.
enum CallAct { ring, answer, decline, hangUp }

typedef CallWord = ({CallAct act, IncomingRing? ring});

/// Android's side of a call (`CallBridge.kt`): the ringing and its notification, the notification that keeps the
/// microphone on while a call lasts, and the waiting tone. Dart holds the call itself. On iPhone every call is a no-op.
class CallChannel {
  static const _ch = MethodChannel('findme/calls');

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  void listen(void Function(CallWord w)? f) {
    if (!_android) return;
    _ch.setMethodCallHandler(
      f == null
          ? null
          : (call) async {
              final act = CallAct.values.asNameMap()[call.method];
              if (act != null) f((act: act, ring: _ring(call.arguments)));
            },
    );
  }

  static IncomingRing? _ring(Object? args) =>
      args is Map ? IncomingRing.fromData(args) : null;

  /// A phone rings since before Dart ran: that ring, and `answer` when it was picked up already. Null: none.
  Future<CallWord?> take() async {
    if (!_android) return null;
    try {
      final m = await _ch.invokeMapMethod<Object?, Object?>('take');
      final ring = _ring(m);
      return ring == null
          ? null
          : (
              act: m?['answered'] == true ? CallAct.answer : CallAct.ring,
              ring: ring,
            );
    } on Object {
      return null;
    }
  }

  /// The ringing is over. [missed]: Android leaves a note about the missed call.
  Future<void> over(IncomingRing ring, {required bool missed}) =>
      _call('over', {'ticket': ring.ticket, 'missed': missed});

  /// The call is on (picked up, or you call someone): a notification with [name] and Hang up, and the microphone stays on
  /// when the app is left.
  Future<void> talking(String name, {required bool speaker, DateTime? since}) =>
      _call('talking', {
        'name': name,
        'speaker': speaker,
        'since': since?.millisecondsSinceEpoch,
      });

  Future<void> ended() => _call('ended');

  /// The tone you hear while their phone rings.
  Future<void> tone({required bool on}) => _call('tone', on);

  Future<void> _call(String method, [Object? args]) async {
    if (!_android) return;
    try {
      await _ch.invokeMethod<void>(method, args);
    } on Object catch (e, st) {
      reportQuiet('calls: $method did not reach Android', e, st);
    }
  }
}

final callChannelProvider = Provider<CallChannel>((_) => CallChannel());
