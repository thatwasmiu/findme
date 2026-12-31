import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:findme/core/crash/crash_reports.dart';
import 'package:findme/core/perf/api_timing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The 🐞 debug console exists only in dev builds (`--flavor dev`); prod builds compile it out. iOS has no flavors
/// yet, so CI's test .ipa asks for it with `--dart-define=DEBUG_CONSOLE=true`.
const bool debugConsoleEnabled =
    appFlavor == 'dev' || bool.fromEnvironment('DEBUG_CONSOLE');

sealed class DebugEntry {
  DebugEntry() : at = DateTime.now();
  final DateTime at;
}

/// One HTTP call. [status] null: no answer (offline, timeout).
class HttpEntry extends DebugEntry {
  HttpEntry({
    required this.method,
    required this.what,
    required this.status,
    required this.ms,
    this.error,
    this.url,
    this.request,
    this.response,
  });

  final String method;

  /// The masked path (`/api/friends/•`) or the Cognito action (`Cognito InitiateAuth`).
  final String what;
  final int? status;
  final int ms;

  /// The server's error code (`UserNotFoundException`, `self`…) or why there was no answer.
  final String? error;

  /// The full URL, and the bodies as indented JSON with secrets masked (`showBody`). Null: none.
  final String? url;
  final String? request;
  final String? response;

  bool get failed => status == null || status! >= 400;
}

class ErrorEntry extends DebugEntry {
  ErrorEntry(this.type, String message)
    : message = message.length > 400
          ? '${message.substring(0, 400)}…'
          : message;
  final String type;
  final String message;
}

/// One live-broker event (`LiveSender`): connecting, refused, published… Never the token, the account id, the
/// topic or a position.
class MqttEntry extends DebugEntry {
  MqttEntry(this.what, {this.failed = false});
  final String what;
  final bool failed;
}

/// One GPS fix as the phone handed it over ([at] = when it arrived). Never the position: only its accuracy, how
/// long after the fix before it, how far from it, and how late it arrived. Also GPS starting and stopping.
class FixEntry extends DebugEntry {
  FixEntry(this.what, {this.rough = false});
  final String what;

  /// Too rough for the server to store as a new place, or GPS stopped: red.
  final bool rough;
}

/// Whose fault a stutter was. [drawing]: the graphics side was late on a phone with a good processor, so it is the app
/// drawing too much or a phone with weak graphics; only another phone can tell.
enum LagCause { app, phone, drawing }

/// One stutter (`LagCheck`): the screen, how many frames came late and why, and how fast the phone was just then.
class LagEntry extends DebugEntry {
  LagEntry(this.what, this.cause);
  final String what;
  final LagCause cause;
}

/// What the console shows, newest first. In memory only: nothing leaves the phone or survives a restart.
// ponytail: one global log, not a provider; the dio interceptor and the error hooks live outside Riverpod.
class DebugLog extends ChangeNotifier {
  static final instance = DebugLog();
  static const max = 200;

  /// Fixes come every 5-10 s: 200 would be half an hour at most. This is about two hours of walking.
  static const maxFixes = 1000;

  final http = <HttpEntry>[];
  final errors = <ErrorEntry>[];
  final live = <MqttEntry>[];
  final fixes = <FixEntry>[];
  final lag = <LagEntry>[];

  void add(DebugEntry e) {
    final list = switch (e) {
      HttpEntry() => http,
      ErrorEntry() => errors,
      MqttEntry() => live,
      FixEntry() => fixes,
      LagEntry() => lag,
    };
    list.insert(0, e);
    if (list.length > (e is FixEntry ? maxFixes : max)) list.removeLast();
    _changed();
  }

  bool _notifyQueued = false;

  /// Listeners hear about entries in a microtask, once per burst, never synchronously: an entry can arrive mid-build
  /// (a build error through [hookErrors]), where the 🐞 badge's rebuild throws, and that error comes back here. Entries
  /// added while listeners run (their own errors) are kept but start no new round, or that loop never ends.
  void _changed() {
    if (_notifyQueued) return;
    _notifyQueued = true;
    scheduleMicrotask(() {
      notifyListeners();
      _notifyQueued = false;
    });
  }

  void clear() {
    http.clear();
    errors.clear();
    live.clear();
    fixes.clear();
    lag.clear();
    _lastFix = null;
    notifyListeners();
  }

  DateTime? _lastFix;

  /// A fix from the GPS: `acc 12 m  +10 s  14 m  late 1 s` = accuracy, time since the fix before it, distance from
  /// it ([movedM]), and how long after the GPS took it the app got it (large: the phone held fixes back). Then the
  /// speed the GPS measured, and `held, 85 m off` when the fix was kept at the last spot and how far from it the phone
  /// claimed to be ([heldOffM], `DriftGuard`).
  void fix(
    DateTime at,
    double acc, {
    double? movedM,
    double? speed,
    double? heldOffM,
    String? sense,
    bool rough = false,
  }) {
    final gap = _lastFix == null ? null : at.difference(_lastFix!).inSeconds;
    _lastFix = at;
    add(
      FixEntry(
        [
          'acc ${acc.round()} m',
          if (gap != null) '+$gap s',
          if (movedM != null) '${movedM.round()} m',
          'late ${DateTime.now().difference(at).inSeconds} s',
          if (speed != null) '${speed.toStringAsFixed(1)} m/s',
          if (heldOffM != null) 'held, ${heldOffM.round()} m off',
          if (sense != null && sense.isNotEmpty) sense,
        ].join('  '),
        rough: rough,
      ),
    );
  }

  /// GPS started or stopped, and why, between its fixes: `stopped: LocationServiceDisabledException, locationOff`.
  void gps(String what, {bool failed = false}) =>
      add(FixEntry('GPS $what', rough: failed));

  void mqtt(String what, {bool failed = false}) =>
      add(MqttEntry(what, failed: failed));

  DateTime? _lastTile;

  /// A map tile that did not load. A blocked tile server fails dozens at once: one entry per 30 s at most, so they
  /// do not push everything else out of the list.
  void tileFailed(Object error) {
    final now = DateTime.now();
    if (_lastTile != null && now.difference(_lastTile!).inSeconds < 30) return;
    _lastTile = now;
    add(ErrorEntry('Map tile', error.toString()));
  }

  /// Flutter errors (layout, build) and uncaught async errors go to the console too; the old handlers still run.
  void hookErrors() {
    final flutter = FlutterError.onError;
    FlutterError.onError = (d) {
      add(
        ErrorEntry(d.exception.runtimeType.toString(), d.exceptionAsString()),
      );
      flutter?.call(d);
    };
    final platform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, s) {
      add(ErrorEntry(e.runtimeType.toString(), e.toString()));
      return platform?.call(e, s) ?? false;
    };
  }
}

// Path words that are routes, not data. Everything else (friend, share and request ids) shows as •.
const _routeWords = {
  'api',
  'ingest',
  'track',
  'me',
  'phone',
  'friends',
  'requests',
  'accept',
  'decline',
  'shares',
  'live',
  'today',
  'media-ticket',
  'lb',
  'findme',
  'session',
  'pins',
  'share',
  'uploads',
  'media',
  'client-files',
  'client-result',
  'thumb',
  'display',
  'auth',
  'social',
  'signup',
  'verify',
  'mqtt-pass',
  'ingest-token',
  'devices',
  'push',
  'bag',
  'setup',
  'together',
  'itineraries',
  'trips',
  'trip-albums',
  'by-trip',
  'card-album',
  'card-media',
  'pin-grant',
  'shared',
  'checkins',
};

/// A URL as the console may show it: route words kept, ids masked, query values dropped (they hold times and
/// friend ids). CLAUDE.md: never show tokens, coordinates, share ids, friend codes, emails or passwords.
String maskUrl(Uri u) {
  final path = u.pathSegments
      .where((s) => s.isNotEmpty)
      .map((s) => _routeWords.contains(s) ? s : '•')
      .join('/');
  final keys = u.queryParameters.keys.join('&');
  return '/$path${keys.isEmpty ? '' : '?$keys'}';
}

bool _isGoogle(Uri u) => u.host.endsWith('.googleapis.com');

/// A call as the console and Sentry name it: the masked path, or the sign-in provider's action
/// (`Cognito InitiateAuth`, `Firebase signInWithPassword`).
String callName(RequestOptions o) {
  final target = o.headers['X-Amz-Target'] as String?;
  if (target != null) return 'Cognito ${target.split('.').last}';
  return _isGoogle(o.uri)
      ? 'Firebase ${o.uri.path.split(RegExp('[:/]')).last}'
      : maskUrl(o.uri);
}

final _secret = RegExp(
  r'password|token|secret|verifier|^code$|^email$|coordinates|ticket|sharecode|^lat$|^lon$',
  caseSensitive: false,
);

/// A body as the console shows it: JSON indented, any value under a key with password / token / secret / verifier / code / email / ticket / shareCode / lat / lon /
/// coordinates in its name replaced by •••, cut at [maxChars]. Null or empty: null.
String? showBody(Object? data, {int maxChars = 20000}) {
  if (data == null || data == '') return null;
  if (data is Uint8List) return '(${data.length} bytes)'; // an upload chunk
  Object? v = data;
  if (v is String) {
    try {
      v = jsonDecode(v);
    } on FormatException {
      return _cut(data as String, maxChars);
    }
  }
  // A download's stream (or a form) is no JSON: named, never read. Throwing here would fail the request itself.
  final json = JsonEncoder.withIndent('  ', (_) => '(not JSON)');
  return _cut(json.convert(_redact(v)), maxChars);
}

Object? _redact(Object? v) => switch (v) {
  Map() => {
    for (final e in v.entries)
      '${e.key}': _secret.hasMatch('${e.key}') ? '•••' : _redact(e.value),
  },
  List() => [for (final x in v) _redact(x)],
  _ => v,
};

String _cut(String s, int max) => s.length <= max
    ? s
    : '${s.substring(0, max)}\n… (${s.length} characters in all)';

/// Times every request and writes it to [DebugLog] with its URL and both bodies (secrets masked). The
/// Authorization header is never read.
class DebugHttpLog extends Interceptor {
  DebugHttpLog([DebugLog? log]) : _log = log ?? DebugLog.instance;
  final DebugLog _log;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra['debugStart'] = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _write(response.requestOptions, response.statusCode, response.data, null);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _write(
      err.requestOptions,
      err.response?.statusCode,
      err.response?.data,
      err.type.name,
    );
    handler.next(err);
  }

  void _write(RequestOptions o, int? status, Object? body, String? why) {
    final start = o.extra['debugStart'] as DateTime?;
    // Google's sign-in: emails and tokens inside strings no key name gives away, so no bodies at all.
    final google = _isGoogle(o.uri);
    _log.add(
      HttpEntry(
        method: o.method,
        what: callName(o),
        status: status,
        ms: start == null ? 0 : DateTime.now().difference(start).inMilliseconds,
        error: why ?? (status != null && status >= 400 ? _code(body) : null),
        url: google ? '${o.uri.origin}${o.uri.path}' : o.uri.toString(),
        request: google ? null : showBody(o.data),
        response: google ? null : showBody(body),
      ),
    );
  }

  /// Cognito's `__type`, or the `error` of the API or Firebase: short codes, never user data.
  static String? _code(Object? body) {
    var b = body;
    if (b is String) {
      try {
        b = jsonDecode(b);
      } on FormatException {
        return null;
      }
    }
    if (b is! Map) return null;
    var c = b['__type'] ?? b['error'];
    if (c is Map) {
      // Firebase: {error: {message: 'CODE : text'}}
      c = '${c['message']}'.split(' ').first;
    }
    return c is String && c.length <= 60 ? c.split('#').last : null;
  }
}

/// The Dio every real client starts from: with the console's logger in dev builds, Sentry's timing when
/// the build reports there, and time limits, so a network that
/// stops answering ends as "could not connect" (60 s: CloudFront waits that long for Look Back).
Dio appDio() =>
    Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 60),
        ),
      )
      ..interceptors.addAll([
        if (debugConsoleEnabled) DebugHttpLog(),
        if (crashReportsOn) ApiTiming(),
      ]);
