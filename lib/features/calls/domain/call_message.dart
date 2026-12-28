import 'dart:convert';

/// The relay (and, for a friend, the address finder) that one side of a call may use: `iceServers` of WebRTC. The
/// password works for this call only and ends with it (travel-heatmap chapter 35).
class CallRelay {
  const CallRelay({required this.urls, this.username, this.credential});

  final List<String> urls;
  final String? username;
  final String? credential;

  Map<String, Object?> toJson() => {
    'urls': urls,
    'username': ?username,
    'credential': ?credential,
  };

  static final _url = RegExp('^(stun|turns?):');

  /// Null for anything that is not a short list of relays.
  static List<CallRelay>? parse(Object? v) {
    if (v is! List || v.length > 4) return null;
    final all = <CallRelay>[];
    for (final s in v) {
      if (s is! Map) return null;
      final urls = s['urls'];
      if (urls is! List ||
          !urls.every((u) => _str(u, 200) && _url.hasMatch(u as String))) {
        return null;
      }
      final name = s['username'];
      final pass = s['credential'];
      if ((name != null && !_str(name, 200)) ||
          (pass != null && !_str(pass, 200))) {
        return null;
      }
      all.add(
        CallRelay(
          urls: urls.cast<String>().toList(),
          username: name as String?,
          credential: pass as String?,
        ),
      );
    }
    return all;
  }
}

/// One way to reach a side of the call.
class CallCandidate {
  const CallCandidate(this.candidate, {this.mid, this.line});

  final String candidate;
  final String? mid;
  final int? line;
}

/// What the two ends say to each other over the live broker (`call/<id>/a` and `/b`), the same words as the link page's
/// (travel-heatmap web/src/call.ts). The broker passes them on and keeps nothing.
sealed class CallMsg {
  const CallMsg();

  Map<String, Object?> toJson();

  String encode() => jsonEncode(toJson());

  /// Null for anything that is not a message this app knows.
  static CallMsg? parse(String payload) {
    try {
      final m = jsonDecode(payload);
      if (m is! Map) return null;
      final sdp = m['sdp'];
      final n = m['n'] is int ? m['n'] as int : 0;
      switch (m['k']) {
        case 'hi':
          return const CallHi();
        case 'ring':
          return const CallRings();
        case 'again':
          return const CallAgain();
        case 'bye':
          return const CallBye();
        case 'no':
          return CallNo(_str(m['r'], 20) ? m['r'] as String : null);
        case 'offer':
          return _str(sdp, 8192) ? CallOffer(sdp as String, n) : null;
        case 'answer':
          return _str(sdp, 8192) ? CallAnswer(sdp as String, n) : null;
        case 'accept':
          final ice = CallRelay.parse(m['ice']);
          return ice != null && _str(sdp, 8192) && _str(m['pass'], 1024)
              ? CallAccept(
                  sdp: sdp as String,
                  ice: ice,
                  pass: m['pass'] as String,
                  exp: (m['exp'] as num).toInt(),
                )
              : null;
        case 'ice':
          final c = m['c'];
          if (c is! Map || !_str(c['candidate'], 1024)) return null;
          final mid = c['sdpMid'];
          final line = c['sdpMLineIndex'];
          if ((mid != null && !_str(mid, 32)) ||
              (line != null && line is! int)) {
            return null;
          }
          return CallIce(
            CallCandidate(
              c['candidate'] as String,
              mid: mid as String?,
              line: line as int?,
            ),
          );
      }
    } on Object {
      // not a message
    }
    return null;
  }
}

/// I am here (again): the other side sends its latest state once more.
class CallHi extends CallMsg {
  const CallHi();
  @override
  Map<String, Object?> toJson() => {'k': 'hi'};
}

/// The phone rings.
class CallRings extends CallMsg {
  const CallRings();
  @override
  Map<String, Object?> toJson() => {'k': 'ring'};
}

/// Picked up: the first offer, and what the caller gets only now: the relay and a pass for the whole call.
class CallAccept extends CallMsg {
  const CallAccept({
    required this.sdp,
    required this.ice,
    required this.pass,
    required this.exp,
  });
  final String sdp;
  final List<CallRelay> ice;
  final String pass;
  final int exp;
  @override
  Map<String, Object?> toJson() => {
    'k': 'accept',
    'sdp': sdp,
    'ice': [for (final s in ice) s.toJson()],
    'pass': pass,
    'exp': exp,
  };
}

/// Not picked up: `declined` or `busy`.
class CallNo extends CallMsg {
  const CallNo(this.reason);
  final String? reason;
  @override
  Map<String, Object?> toJson() => {'k': 'no', 'r': ?reason};
}

/// A new way after the network changed. [n] counts the offers (the one in [CallAccept] is 0), and its answer says it too.
class CallOffer extends CallMsg {
  const CallOffer(this.sdp, this.n);
  final String sdp;
  final int n;
  @override
  Map<String, Object?> toJson() => {'k': 'offer', 'sdp': sdp, 'n': n};
}

class CallAnswer extends CallMsg {
  const CallAnswer(this.sdp, this.n);
  final String sdp;
  final int n;
  @override
  Map<String, Object?> toJson() => {'k': 'answer', 'sdp': sdp, 'n': n};
}

class CallIce extends CallMsg {
  const CallIce(this.c);
  final CallCandidate c;
  @override
  Map<String, Object?> toJson() => {
    'k': 'ice',
    'c': {'candidate': c.candidate, 'sdpMid': c.mid, 'sdpMLineIndex': c.line},
  };
}

/// The caller lost the sound: make a new offer.
class CallAgain extends CallMsg {
  const CallAgain();
  @override
  Map<String, Object?> toJson() => {'k': 'again'};
}

class CallBye extends CallMsg {
  const CallBye();
  @override
  Map<String, Object?> toJson() => {'k': 'bye'};
}

bool _str(Object? v, int max) => v is String && v.length <= max;

/// A description fit for a small relay: one voice at 24 kbit/s that goes quiet when nobody speaks, 40 ms a packet (half
/// the packets, so half the overhead), and no address in the `raddr` part. The same as the link page's `voiceSdp`.
String voiceSdp(String sdp) {
  final opus = RegExp(
    r'^a=rtpmap:(\d+) opus/48000',
    multiLine: true,
    caseSensitive: false,
  ).firstMatch(sdp)?[1];
  const want = {
    'minptime': '10',
    'useinbandfec': '1',
    'usedtx': '1',
    'maxaveragebitrate': '24000',
    'stereo': '0',
    'sprop-stereo': '0',
  };
  final time = RegExp('^a=(max)?ptime:');
  final out = <String>[];
  for (final l in sdp.split(RegExp(r'\r?\n'))) {
    if (time.hasMatch(l)) continue;
    if (opus != null && l.startsWith('a=rtpmap:$opus ')) {
      out
        ..add(l)
        ..add('a=ptime:40');
    } else if (opus != null && l.startsWith('a=fmtp:$opus ')) {
      final had = {
        for (final p in l.substring(l.indexOf(' ') + 1).split(';'))
          if (p.contains('='))
            p.substring(0, p.indexOf('=')).trim(): p.substring(
              p.indexOf('=') + 1,
            ),
      };
      final all = {...had, ...want};
      out.add(
        'a=fmtp:$opus ${all.entries.map((e) => '${e.key}=${e.value}').join(';')}',
      );
    } else {
      out.add(l.startsWith('a=candidate:') ? noAddress(l) : l);
    }
  }
  return out.join('\r\n');
}

/// A relay candidate names the address it was made from in `raddr`: that one stays here.
String noAddress(String candidate) => candidate.replaceFirst(
  RegExp(r' raddr \S+ rport \d+'),
  ' raddr 0.0.0.0 rport 0',
);

/// "0:07", "12:30", "1:02:03".
String talkedFor(Duration d) {
  final sec = d.isNegative ? 0 : d.inSeconds;
  String two(int n) => '$n'.padLeft(2, '0');
  final m = sec ~/ 60;
  return m < 60
      ? '$m:${two(sec % 60)}'
      : '${m ~/ 60}:${two(m % 60)}:${two(sec % 60)}';
}
