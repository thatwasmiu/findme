import 'package:findme/features/calls/data/call_channel.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/calls/domain/call_session.dart';

/// The broker in memory: what was sent, and [say] for what the other side says.
class FakeWire implements CallWire {
  final sent = <CallMsg>[];
  final renewed = <String>[];
  String? id;
  String? side;
  String? pass;
  bool hurried = false;
  bool closed = false;
  void Function() _open = () {};
  void Function(CallMsg) _hear = (_) {};

  @override
  void open({
    required String id,
    required String side,
    required String pass,
    required void Function() onOpen,
    required void Function(CallMsg m) onMessage,
  }) {
    this.id = id;
    this.side = side;
    this.pass = pass;
    _open = onOpen;
    _hear = onMessage;
    onOpen();
  }

  void reconnect() => _open();
  void say(CallMsg m) => _hear(m);
  List<String> get kinds => [for (final m in sent) '${m.toJson()['k']}'];

  @override
  void send(CallMsg m) => sent.add(m);
  @override
  void renew(String pass) => renewed.add(pass);
  @override
  void hurry() => hurried = true;
  @override
  void close() => closed = true;
}

/// WebRTC in memory: offers and answers are numbered words.
class FakeMedia implements CallMedia {
  bool allowed = true;
  bool speakerFails = false;
  bool? relayOnly;
  List<CallRelay>? ice;
  int offers = 0;
  final log = <String>[];
  void Function(CallSound) sound = (_) {};
  void Function(CallCandidate) found = (_) {};
  bool closed = false;

  @override
  void listen({
    required void Function(CallSound s) onSound,
    required void Function(CallCandidate c) onCandidate,
  }) {
    sound = onSound;
    found = onCandidate;
  }

  @override
  Future<void> mic() async {
    log.add('mic');
    if (!allowed) throw const CallProblem(CallEnd.noMic);
  }

  @override
  Future<String> offer(List<CallRelay> ice, {required bool relayOnly}) async {
    this.ice = ice;
    this.relayOnly = relayOnly;
    return 'offer ${offers++}';
  }

  @override
  Future<String> answer(
    String offer,
    List<CallRelay> ice, {
    required bool relayOnly,
  }) async {
    this.ice = ice;
    this.relayOnly = relayOnly;
    log.add('take $offer');
    return 'answer to $offer';
  }

  @override
  Future<void> answered(String sdp) async => log.add('set $sdp');
  @override
  Future<void> candidate(CallCandidate c) async =>
      log.add('add ${c.candidate}');
  @override
  Future<void> mute({required bool on}) async => log.add('mute $on');
  @override
  Future<void> speaker({required bool on}) async {
    log.add('speaker $on');
    if (speakerFails) throw StateError('no such output');
  }

  @override
  Future<void> close() async => closed = true;
}

/// Android's half, written down.
class FakeCallChannel implements CallChannel {
  FakeCallChannel([this.waiting]);

  CallWord? waiting;
  final calls = <String>[];
  void Function(CallWord w)? heard;

  void say(CallAct act, [IncomingRing? ring]) =>
      heard?.call((act: act, ring: ring));

  @override
  void listen(void Function(CallWord w)? f) => heard = f;
  @override
  Future<CallWord?> take() async => waiting;
  @override
  Future<void> over(IncomingRing ring, {required bool missed}) async =>
      calls.add('over missed:$missed');
  @override
  Future<void> talking(
    String name, {
    required bool speaker,
    DateTime? since,
  }) async => calls.add('talking $name');
  @override
  Future<void> ended() async => calls.add('ended');
  @override
  Future<void> tone({required bool on}) async => calls.add('tone $on');
}

const relay = CallRelay(
  urls: ['turn:turn.test:3478?transport=udp'],
  username: 'u',
  credential: 'c',
);
final String ticket = 't' * 60;

IncomingRing aRing({String? id, DateTime? until, String? label}) =>
    IncomingRing(
      ticket: id ?? ticket,
      until: until ?? DateTime.now().add(const Duration(seconds: 45)),
      name: 'Bình',
      label: label,
    );

CallJoin joinOf(CallPerson from, {bool relayOnly = false}) => (
  id: 'c1',
  from: from,
  relayOnly: relayOnly,
  pass: 'pass-b',
  ice: [relay],
  peerPass: 'pass-a',
  peerExp: 99,
  peerIce: [relay],
);
