import 'package:findme/features/calls/domain/call.dart';
import 'package:flutter/foundation.dart';

/// Firebase's public app config for push (chapter 27 of the server guide), passed at build time like the rest of
/// `config/*.json` (`terraform output app_config_dev` / `app_config_prod` in the server repo's `firebase/`).
/// Missing keys = push off: the app builds and runs as before, with no `google-services.json` anywhere.
@immutable
class PushConfig {
  const PushConfig({
    required this.projectId,
    required this.senderId,
    required this.appId,
    required this.apiKey,
  });

  /// This platform's config, or null when the build has none (or the platform has no push).
  static PushConfig? fromMap(Map<String, String?> m, TargetPlatform platform) {
    final (appKey, keyKey) = switch (platform) {
      TargetPlatform.android => (
        'FIREBASE_ANDROID_APP_ID',
        'FIREBASE_ANDROID_API_KEY',
      ),
      TargetPlatform.iOS => ('FIREBASE_IOS_APP_ID', 'FIREBASE_IOS_API_KEY'),
      _ => (null, null),
    };
    if (appKey == null || keyKey == null) return null;
    final values = [
      m['FIREBASE_PROJECT_ID'],
      m['FIREBASE_SENDER_ID'],
      m[appKey],
      m[keyKey],
    ];
    if (values.any((v) => v == null || v.isEmpty)) return null;
    return PushConfig(
      projectId: values[0]!,
      senderId: values[1]!,
      appId: values[2]!,
      apiKey: values[3]!,
    );
  }

  static PushConfig? fromEnvironment(TargetPlatform platform) => fromMap(const {
    'FIREBASE_PROJECT_ID': String.fromEnvironment('FIREBASE_PROJECT_ID'),
    'FIREBASE_SENDER_ID': String.fromEnvironment('FIREBASE_SENDER_ID'),
    'FIREBASE_ANDROID_APP_ID': String.fromEnvironment(
      'FIREBASE_ANDROID_APP_ID',
    ),
    'FIREBASE_ANDROID_API_KEY': String.fromEnvironment(
      'FIREBASE_ANDROID_API_KEY',
    ),
    'FIREBASE_IOS_APP_ID': String.fromEnvironment('FIREBASE_IOS_APP_ID'),
    'FIREBASE_IOS_API_KEY': String.fromEnvironment('FIREBASE_IOS_API_KEY'),
  }, platform);

  final String projectId;
  final String senderId;
  final String appId;
  final String apiKey;
}

/// What a push is about, from its `data.kind`: the server sends `trip` (a trip reached the end you set), `link`
/// (a share link expired) and `note` (someone holding one of your links sent a note); the check-in service on Google
/// Cloud sends `checkin` (the evening streak reminder); `together` is a friend's together ask, or their answer
/// (travel-heatmap chapter 32); `call` is someone ringing (chapter 35): Android rings by itself (`CallBridge.kt`), an
/// iPhone shows it like any other push.
enum PushKind { trip, link, checkin, note, together, call }

/// A share link viewer's note (travel-heatmap chapter 31): their words, the link's name, their name if they gave one,
/// and `room`, their open page's id, where a reply goes. Never stored by the app either.
@immutable
class LinkNote {
  const LinkNote({
    required this.text,
    required this.label,
    this.name,
    this.room,
    this.lat,
    this.lon,
    this.acc,
  });

  final String text;
  final String label;
  final String? name;

  /// Null: the page can't take a reply.
  final String? room;

  /// Where the viewer was when they sent it, only if they chose to send it (never stored); acc in metres.
  final double? lat;
  final double? lon;
  final double? acc;

  bool get hasSpot => lat != null && lon != null;

  static final _room = RegExp(r'^[A-Za-z0-9_-]{22}$');

  static LinkNote? fromData(Map<String, dynamic> data) {
    final text = data['text'];
    final label = data['label'];
    if (text is! String || text.trim().isEmpty || label is! String) {
      return null;
    }
    final name = data['name'];
    final room = data['room'];
    // FCM data values are strings; a spot counts only when both halves are real coordinates.
    double? num(String k, double lo, double hi) {
      final v = double.tryParse('${data[k] ?? ''}');
      return v != null && v.isFinite && v >= lo && v <= hi ? v : null;
    }

    final lat = num('lat', -90, 90);
    final lon = num('lon', -180, 180);
    final spot = lat != null && lon != null;
    return LinkNote(
      text: text,
      label: label,
      name: name is String && name.trim().isNotEmpty ? name : null,
      room: room is String && _room.hasMatch(room) ? room : null,
      lat: spot ? lat : null,
      lon: spot ? lon : null,
      acc: spot ? num('acc', 0, 100000) : null,
    );
  }
}

/// A push: its text (shown by the system when the app is in the background) and what it is about.
@immutable
class PushNote {
  const PushNote({
    required this.kind,
    this.title,
    this.body,
    this.note,
    this.ring,
  });

  final PushKind kind;
  final String? title;
  final String? body;

  /// The note, for [PushKind.note].
  final LinkNote? note;

  /// The ring, for [PushKind.call].
  final IncomingRing? ring;

  /// Null for a push this app version does not know (or a note without its words).
  static PushNote? fromData(
    Map<String, dynamic> data, {
    String? title,
    String? body,
  }) {
    final kind = switch (data['kind']) {
      'trip' => PushKind.trip,
      'link' => PushKind.link,
      'checkin' => PushKind.checkin,
      'note' => PushKind.note,
      'together' => PushKind.together,
      'call' => PushKind.call,
      _ => null,
    };
    if (kind == null) return null;
    if (kind == PushKind.note) {
      final note = LinkNote.fromData(data);
      return note == null
          ? null
          : PushNote(kind: kind, title: title, body: body, note: note);
    }
    if (kind == PushKind.call) {
      final ring = IncomingRing.fromData(data);
      return ring == null
          ? null
          : PushNote(kind: kind, title: title, body: body, ring: ring);
    }
    return PushNote(kind: kind, title: title, body: body);
  }
}
