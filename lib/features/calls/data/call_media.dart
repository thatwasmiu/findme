import 'dart:async';

import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/calls/domain/call_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// The microphone and the sound of one call, over WebRTC: encrypted between the two phones, also through the relay.
/// The package asks for the microphone permission itself, the first time.
class RtcMedia implements CallMedia {
  MediaStream? _mic;
  RTCPeerConnection? _pc;
  bool _closed = false;
  bool _muted = false;
  void Function(CallSound s)? _onSound;
  void Function(CallCandidate c)? _onCandidate;

  @override
  void listen({
    required void Function(CallSound s) onSound,
    required void Function(CallCandidate c) onCandidate,
  }) {
    _onSound = onSound;
    _onCandidate = onCandidate;
  }

  @override
  Future<void> mic() async {
    try {
      final m = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      if (_closed) return await _drop(m);
      _mic = m;
    } on Object {
      throw const CallProblem(CallEnd.noMic); // refused, or used elsewhere
    }
  }

  Future<RTCPeerConnection> _open(
    List<CallRelay> ice, {
    required bool relayOnly,
  }) async {
    final had = _pc;
    if (had != null) return had;
    final pc = _pc = await createPeerConnection({
      'iceServers': [for (final s in ice) s.toJson()],
      // Relay only: neither side learns the other's network address.
      'iceTransportPolicy': relayOnly ? 'relay' : 'all',
      'bundlePolicy': 'max-bundle',
      'sdpSemantics': 'unified-plan',
    });
    pc
      ..onIceCandidate = (c) {
        final text = c.candidate;
        if (text == null || text.isEmpty || _closed) return;
        _onCandidate?.call(
          CallCandidate(noAddress(text), mid: c.sdpMid, line: c.sdpMLineIndex),
        );
      }
      ..onConnectionState = (s) {
        if (_closed) return;
        switch (s) {
          case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
            _onSound?.call(CallSound.up);
          case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
            _onSound?.call(CallSound.shaky);
          case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
            _onSound?.call(CallSound.down);
          case RTCPeerConnectionState.RTCPeerConnectionStateNew ||
              RTCPeerConnectionState.RTCPeerConnectionStateConnecting ||
              RTCPeerConnectionState.RTCPeerConnectionStateClosed:
            break;
        }
      };
    return pc;
  }

  Future<void> _addMic(RTCPeerConnection pc) async {
    final mic = _mic;
    if (mic == null) return;
    for (final t in mic.getAudioTracks()) {
      t.enabled = !_muted;
      await pc.addTrack(t, mic);
    }
  }

  @override
  Future<String> offer(List<CallRelay> ice, {required bool relayOnly}) async {
    final first = _pc == null;
    final pc = await _open(ice, relayOnly: relayOnly);
    if (first) {
      await _addMic(pc);
    } else {
      // Not createOffer's `iceRestart`: the package drops that one silently on some platforms, and the call never mends.
      await pc.restartIce();
    }
    final o = await pc.createOffer();
    await pc.setLocalDescription(o);
    return voiceSdp(o.sdp!);
  }

  @override
  Future<String> answer(
    String offer,
    List<CallRelay> ice, {
    required bool relayOnly,
  }) async {
    final first = _pc == null;
    final pc = await _open(ice, relayOnly: relayOnly);
    await pc.setRemoteDescription(RTCSessionDescription(offer, 'offer'));
    if (first) await _addMic(pc);
    final a = await pc.createAnswer();
    await pc.setLocalDescription(a);
    return voiceSdp(a.sdp!);
  }

  @override
  Future<void> answered(String sdp) async =>
      await _pc?.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));

  @override
  Future<void> candidate(CallCandidate c) async =>
      await _pc?.addCandidate(RTCIceCandidate(c.candidate, c.mid, c.line));

  @override
  Future<void> mute({required bool on}) async {
    _muted = on;
    for (final t in _mic?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = !on;
    }
  }

  @override
  Future<void> speaker({required bool on}) => Helper.setSpeakerphoneOn(on);

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _onSound = null;
    _onCandidate = null;
    final pc = _pc;
    final mic = _mic;
    _pc = null;
    _mic = null;
    try {
      await pc?.close();
      if (mic != null) await _drop(mic);
      await pc?.dispose();
    } on Object {
      // already gone
    }
  }

  static Future<void> _drop(MediaStream m) async {
    for (final t in m.getTracks()) {
      await t.stop();
    }
    await m.dispose();
  }
}

/// A new microphone and connection for one call.
final callMediaProvider = Provider<CallMedia Function()>((_) => RtcMedia.new);
