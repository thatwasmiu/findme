import 'package:findme/features/calls/domain/call_message.dart';
import 'package:flutter/foundation.dart';

/// The other person in a call: a friend, or someone who has one of your share links open.
@immutable
class CallPerson {
  const CallPerson.friend(String this.id, String this.name, {this.avatar})
    : link = null,
      label = null;
  const CallPerson.link(String this.link, String this.label, {this.name})
    : id = null,
      avatar = null;

  /// What a push knows before the server has answered: a name, and the link's label for a link call.
  const CallPerson.unknown({this.name, this.label})
    : id = null,
      link = null,
      avatar = null;

  /// The friend's account id.
  final String? id;

  /// The share link's id (its secret: never logged).
  final String? link;

  /// Null: a link viewer who gave none.
  final String? name;

  /// The link's own name.
  final String? label;

  /// The friend's picture, a Look Back media id.
  final String? avatar;

  bool get byLink => label != null;
}

/// A ring from the push: [ticket] is what the server takes to let this phone in (sealed, it says nothing by itself).
@immutable
class IncomingRing {
  const IncomingRing({
    required this.ticket,
    required this.until,
    this.name,
    this.label,
  });

  final String ticket;

  /// When the ringing ends.
  final DateTime until;
  final String? name;
  final String? label;

  static final _ticket = RegExp(r'^[A-Za-z0-9_-]{40,1024}$');

  /// The push's data, or null when it is not a ring.
  static IncomingRing? fromData(Map<Object?, Object?> data) {
    final ticket = data['ticket'];
    final until = int.tryParse('${data['until'] ?? ''}');
    if (ticket is! String || !_ticket.hasMatch(ticket) || until == null) {
      return null;
    }
    String? text(String k) => switch (data[k]) {
      final String v when v.trim().isNotEmpty => v,
      _ => null,
    };
    return IncomingRing(
      ticket: ticket,
      until: DateTime.fromMillisecondsSinceEpoch(until * 1000),
      name: text('name'),
      label: text('label'),
    );
  }

  CallPerson get person => CallPerson.unknown(name: name, label: label);
}

/// This phone rang someone: the way to meet them on the broker while it rings (`pass` ends soon after).
typedef CallRing = ({String id, String pass, Duration ring});

/// This phone was rung and may answer. `peerPass` and `peerIce` go to the caller only when it does.
typedef CallJoin = ({
  String id,
  CallPerson from,

  /// Both ends go through the relay only, so neither learns the other's network address (every link call).
  bool relayOnly,
  String pass,
  List<CallRelay> ice,
  String peerPass,
  int peerExp,
  List<CallRelay> peerIce,
});

/// Where a call is.
enum CallStep {
  /// Someone rings you.
  incoming,

  /// You tapped call: the microphone, then the server.
  asking,

  /// The server rings them; their phone has not said anything yet.
  calling,

  /// Their phone rings.
  ringing,

  /// Picked up, no sound yet.
  connecting,
  talking,

  /// The sound stopped; a new way is being looked for.
  mending,
  ended,
}

/// Why it ended.
enum CallEnd {
  hungUp,
  declined,
  busy,
  noAnswer,

  /// You did not pick up in time, or they gave up.
  missed,

  /// Picked up on another of your phones.
  elsewhere,

  /// They have no phone that can ring.
  noPhone,

  /// Too many calls in a few minutes.
  slow,

  /// The server said no: calls are off, or no longer friends.
  off,

  /// The call was already over when you picked up.
  gone,
  offline,
  noMic,

  /// No sound came through.
  failed,

  /// The sound stopped and did not come back.
  lost,

  /// Two hours: the longest call.
  limit,
}

/// The server's or the phone's "no".
class CallProblem implements Exception {
  const CallProblem(this.why);
  final CallEnd why;
}
