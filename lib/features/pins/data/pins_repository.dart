import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _sessionRefresh = Duration(hours: 6); // the cookie lives 12 h
const int _chunk = 1024 * 1024; // what a dropped connection can cost at most, and small enough for CloudFront's timeout
const _cookieName = 'fm_user';
const _friendsCookie = 'fm_shared_friends';
const _stall = Duration(seconds: 60);

/// For the answer to a chunk: the system may still hold all of it when dio thinks it is sent, and at 10 KB a second
/// 1 MiB takes over a minute and a half.
const _chunkAnswer = Duration(minutes: 3);

const _nameTries = 4;
const _nameRetry = Duration(seconds: 3);

String? _refused(String? error) => switch (error) {
  'too-big' => s.fileTooBig,
  'quota' => s.photoQuotaUsed,
  'full' => s.serverFull,
  'type' => s.fileTypeUnsupported,
  _ => null,
};

/// What to tell the person. [error] is Look Back's machine word; no [status] = it never got an answer.
String uploadMessage(int? status, String? error) =>
    _refused(error) ?? (status == null ? s.lostConnection : s.uploadFailed);

class PinUploadFailed implements Exception {
  const PinUploadFailed(this.message, [this.word, this.status]);
  final String message;

  /// Look Back's machine word (`too-big`, `quota`…), if it gave one.
  final String? word;

  /// null: no answer at all.
  final int? status;

  /// Nobody refused the file: no connection, a server in trouble, or a login to renew. It can go later.
  bool get later => canWait(status);
}

/// An answer that says nothing about the file itself, so the same call may work later (null = no answer at all).
bool canWait(int? status) =>
    status == null ||
    status >= 500 ||
    const {401, 408, 409, 423, 429}.contains(status);

/// The upload address to go on from ([PinsRepository.uploadTus]'s `from`) is not there: Look Back drops unfinished
/// uploads after 24 h, and forgets the address of a finished one once the photo is processed.
class UploadGone implements Exception {
  const UploadGone();
}

/// A file from the camera or the gallery, sent as the phone has it: Look Back converts, turns upright, resizes and
/// makes every smaller copy. It decides by [type]; one it does not take answers "type".
class PinFile {
  const PinFile(this.path, this.name);

  final String path;
  final String name;

  static const _types = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'heic': 'image/heic',
    'heif': 'image/heif',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
  };

  String get type =>
      _types[name.split('.').last.toLowerCase()] ?? 'application/octet-stream';
}

typedef PinInput = ({double lat, double lon, String? name, String? note});

/// Photo pins live on Look Back, reached on this app's own address under /lb (port of the web's `pins.ts` and
/// `pinUpload.ts`). A Find Me token buys a short ticket, the ticket buys a cookie. Reading pins fails quietly: Look
/// Back being away must never disturb the map.
///
/// The cookie is kept in memory only and this object is rebuilt on every sign-in, so the next account never holds
/// the previous one's (the server keeps no session, there is nothing to delete there).
class PinsRepository {
  PinsRepository(
    this._cfg,
    this._api, {
    Dio? dio,
    this._now = DateTime.now,
    List<Duration> retryDelays = const [
      Duration.zero,
      Duration(seconds: 1),
      Duration(seconds: 3),
      Duration(seconds: 5),
    ],
  }) : _dio = dio ?? appDio(),
       _delays = retryDelays;

  final AppConfig _cfg;
  final ApiClient _api;
  final Dio _dio;
  final DateTime Function() _now;
  final List<Duration> _delays;

  String? _cookie;
  String? _sharedCookie; // opens friends' shared pictures
  DateTime? _exchangedAt;

  String get _lb => '${_cfg.web}/lb/api/findme';

  String mediaUrl(String key) => '${_cfg.web}/lb/media/$key';

  /// For images and video: they have no other way to prove who is asking.
  Map<String, String> get mediaHeaders {
    final all = [?_cookie, ?_sharedCookie];
    return all.isEmpty ? const {} : {'Cookie': all.join('; ')};
  }

  static String? _cookieFrom(Response<dynamic> r, String name) => r
      .headers['set-cookie']
      ?.map((c) => c.split(';').first)
      .where((c) => c.startsWith('$name='))
      .firstOrNull;

  bool get _sessionIsOld =>
      _exchangedAt == null ||
      _now().difference(_exchangedAt!) > _sessionRefresh;

  /// Trade the login for a Look Back cookie. false: signed out, no account (admin login), or Look Back away.
  Future<bool> ensureSession() async {
    try {
      final t =
          await _api.send('POST', '/media-ticket') as Map<String, dynamic>;
      final s = await _dio.post<dynamic>(
        '$_lb/session',
        data: {'ticket': t['ticket']},
        options: Options(
          contentType: Headers.jsonContentType,
          validateStatus: (_) => true,
        ),
      );
      final cookie = _cookieFrom(s, _cookieName);
      if (cookie == null || (s.statusCode ?? 0) >= 300) return false;
      _cookie = cookie;
      _exchangedAt = _now();
      return true;
    } on Object {
      return false;
    }
  }

  Future<Response<dynamic>> _once(
    String method,
    String url, {
    Object? data,
    Map<String, String>? headers,
    String? contentType,
    void Function(int, int)? onSendProgress,
    CancelToken? cancel,
    Duration? answerIn,
  }) => _dio.request<dynamic>(
    url,
    data: data,
    onSendProgress: onSendProgress,
    cancelToken: cancel,
    options: Options(
      method: method,
      headers: {...mediaHeaders, ...?headers},
      contentType: contentType,
      receiveTimeout: answerIn,
      validateStatus: (_) => true,
    ),
  );

  /// One call, with one re-exchange if the cookie has run out.
  Future<Response<dynamic>> _call(
    String method,
    String url, {
    Object? data,
    Map<String, String>? headers,
    String? contentType,
    void Function(int, int)? onSendProgress,
    CancelToken? cancel,
    Duration? answerIn,
  }) async {
    Future<Response<dynamic>> go() => _once(
      method,
      url,
      data: data,
      headers: headers,
      contentType: contentType,
      onSendProgress: onSendProgress,
      cancel: cancel,
      answerIn: answerIn,
    );
    final r = await go();
    return r.statusCode == 401 && await ensureSession() ? await go() : r;
  }

  Future<dynamic> _must(String method, String path, [Object? body]) async {
    final Response<dynamic> r;
    try {
      r = await _call(
        method,
        '$_lb$path',
        data: body,
        contentType: body == null ? null : Headers.jsonContentType,
      );
    } on DioException {
      throw const NetworkError();
    }
    final status = r.statusCode ?? 0;
    if (status < 200 || status >= 300) throw HttpError(status);
    return r.data;
  }

  /// A fresh 60-second Find Me ticket, for opening Look Back somewhere this object's cookie can't go (the trip album
  /// WebView, on Look Back's own address). null: signed out or Find Me away.
  Future<String?> ticket() async {
    try {
      final t =
          await _api.send('POST', '/media-ticket') as Map<String, dynamic>;
      return t['ticket'] as String?;
    } on Object {
      return null;
    }
  }

  /// null = couldn't read them (not "no pins"): keep what is on the map.
  Future<List<Pin>?> openPins() async {
    if (_sessionIsOld && !await ensureSession()) return null;
    try {
      final r = await _call('GET', '$_lb/pins');
      if (r.statusCode != 200) return null;
      return [
        for (final p in r.data as List<dynamic>)
          Pin.fromJson(p as Map<String, dynamic>),
      ];
    } on Object {
      return null;
    }
  }

  Future<Pin> createPin(PinInput p) async => Pin.fromJson(
    await _must('POST', '/pins', {
      'lat': p.lat,
      'lon': p.lon,
      'name': ?p.name,
      'note': ?p.note,
    }) as Map<String, dynamic>,
  );

  Future<void> deletePin(String id) => _must('DELETE', '/pins/$id');

  /// The "Chia sẻ" switch on one picture: all friends, and links with "Ảnh" on, see it.
  Future<void> setShared(String mediaId, {required bool shared}) =>
      _must('PUT', '/media/$mediaId/shared', {'shared': shared});

  /// A name for where a new pin is taken, when no stop is near: Find Me's cache, else its naming queue looks it up,
  /// so ask again every 3 s, 4 tries. '' when there is none or anything fails (the name is optional).
  Future<String> placeName(
    double lat,
    double lon, {
    Future<void> Function(Duration)? wait,
  }) async {
    final pause = wait ?? Future<void>.delayed;
    try {
      for (var i = 0; i < _nameTries; i++) {
        if (i > 0) await pause(_nameRetry);
        final r = await _api.send(
          'GET',
          '/place-name',
          query: {'lat': '$lat', 'lon': '$lon'},
        ) as Map<String, dynamic>;
        final name = r['name'] as String?;
        if (name != null || r['pending'] != true) return name ?? '';
      }
    } on Object {
      // quietly
    }
    return '';
  }

  /// A 15-minute pass to friends' shared pictures. null: no friends, or the call failed.
  Future<({String grant, int exp})?> pinGrant() async {
    try {
      final g = await _api.send('POST', '/pin-grant') as Map<String, dynamic>;
      final grant = g['grant'] as String?;
      final exp = (g['exp'] as num?)?.toInt();
      return grant == null || exp == null ? null : (grant: grant, exp: exp);
    } on Object {
      return null;
    }
  }

  /// The shared pins a grant opens, and the cookie for their files. Any failure: none, quietly.
  Future<List<Pin>> loadSharedPins(String grant) async {
    try {
      final r = await _dio.post<dynamic>(
        '$_lb/shared/session',
        data: {'grant': grant},
        options: Options(
          contentType: Headers.jsonContentType,
          validateStatus: (_) => true,
        ),
      );
      if (r.statusCode != 200) return const [];
      _sharedCookie = _cookieFrom(r, _friendsCookie) ?? _sharedCookie;
      return [
        for (final p in r.data as List<dynamic>)
          Pin.fromJson(p as Map<String, dynamic>),
      ];
    } on Object {
      return const [];
    }
  }

  /// null = no answer at all.
  Future<Response<dynamic>?> _try(
    String method,
    String url, {
    Object? data,
    Map<String, String>? headers,
    String? contentType,
    void Function(int, int)? onSendProgress,
    CancelToken? cancel,
    Duration? answerIn,
  }) async {
    try {
      return await _call(
        method,
        url,
        data: data,
        headers: {'Tus-Resumable': '1.0.0', ...?headers},
        contentType: contentType,
        onSendProgress: onSendProgress,
        cancel: cancel,
        answerIn: answerIn,
      );
    } on DioException {
      return null;
    }
  }

  /// [_try] for a chunk: a connection that takes nothing more for [_stall] (the phone went from Wi-Fi to 4G, or was
  /// asleep) is given up, instead of holding the upload until the system notices.
  Future<Response<dynamic>?> _sendChunk(
    String url,
    List<int> bytes,
    int from,
    void Function(int sent) onSent,
    CancelToken? stop,
  ) async {
    final cancel = CancelToken();
    unawaited(stop?.whenCancel.then((_) => cancel.cancel()));
    var stall = Timer(_stall, cancel.cancel);
    try {
      return await _try(
        'PATCH',
        url,
        data: bytes,
        contentType: 'application/offset+octet-stream',
        headers: {
          'Upload-Offset': '$from',
          Headers.contentLengthHeader: '${bytes.length}',
        },
        onSendProgress: (sent, total) {
          stall.cancel();
          // All handed over: from here the answer has its own time limit.
          if (sent < total) stall = Timer(_stall, cancel.cancel);
          onSent(sent);
        },
        cancel: cancel,
        answerIn: _chunkAnswer,
      );
    } finally {
      stall.cancel();
    }
  }

  // Like tus-js-client: 4xx will not get better, except a lost race over the offset (409) or a lock (423).
  static bool _retryable(Response<dynamic>? r) {
    final s = r?.statusCode ?? 0;
    return s < 400 || s >= 500 || s == 409 || s == 423;
  }

  static PinUploadFailed _failure(Response<dynamic>? r) {
    final body = r?.data;
    final word = body is Map ? body['error'] as String? : null;
    return PinUploadFailed(
      uploadMessage(r?.statusCode, word),
      word,
      r?.statusCode,
    );
  }

  static int? _offsetOf(Response<dynamic>? r) =>
      int.tryParse(r?.headers.value('upload-offset') ?? '');

  /// Any other Look Back call (the bag's pictures, trip albums), with the cookie and one re-exchange. null = no
  /// answer at all.
  Future<Response<dynamic>?> lookBack(
    String method,
    String path, [
    Object? body,
  ]) async {
    if (_sessionIsOld && !await ensureSession()) return null;
    try {
      return await _call(
        method,
        '$_lb$path',
        data: body,
        contentType: body == null ? null : Headers.jsonContentType,
      );
    } on DioException {
      return null;
    }
  }

  /// One photo of a pin; the rest as [uploadTus].
  Future<String> uploadFile(
    String pinId,
    PinFile file,
    void Function(double fraction) onProgress, {
    String? from,
    Future<void> Function(String address)? onAddress,
    CancelToken? stop,
  }) => uploadTus(
    {'pinId': pinId},
    file,
    onProgress,
    from: from,
    onAddress: onAddress,
    stop: stop,
  );

  /// Resumable upload (tus 1.0.0) in 1 MiB chunks. A dropped connection asks the server how far it got and goes on.
  /// Returns the upload id, which is also the media id. The file goes as it is; Look Back's worker does all the
  /// processing, and the media shows as `processing` until it is done.
  ///
  /// To go on after the app was closed, keep the address [onAddress] gives and hand it back as [from]; throws
  /// [UploadGone] when Look Back no longer has it. [stop] ends it between two answers (it then throws a
  /// [PinUploadFailed] that can go later).
  Future<String> uploadTus(
    Map<String, String> metadata,
    PinFile file,
    void Function(double fraction) onProgress, {
    String? from,
    Future<void> Function(String address)? onAddress,
    CancelToken? stop,
  }) async {
    final raf = await File(file.path).open();
    void stopped() {
      if (stop?.isCancelled ?? false) throw _failure(null);
    }

    try {
      final size = await raf.length();
      final meta = {...metadata, 'filename': file.name, 'filetype': file.type}
          .entries
          .map((e) => '${e.key} ${base64.encode(utf8.encode(e.value))}')
          .join(',');
      var location = from;
      var offset = 0;
      if (location != null) {
        final head = await _try('HEAD', _at(location), cancel: stop);
        final at = head?.statusCode == 200 ? _offsetOf(head) : null;
        if (at == null) {
          throw canWait(head?.statusCode) ? _failure(head) : const UploadGone();
        }
        offset = at;
      }
      for (var i = 0; location == null; i++) {
        stopped();
        final r = await _try(
          'POST',
          '$_lb/uploads',
          headers: {'Upload-Length': '$size', 'Upload-Metadata': meta},
          cancel: stop,
        );
        if (r?.statusCode == 201) {
          location = r!.headers.value('location');
          if (location == null) throw _failure(r);
          await onAddress?.call(location);
        } else {
          if (!_retryable(r) || i == _delays.length) throw _failure(r);
          await Future<void>.delayed(_delays[i]);
        }
      }
      final url = _at(location);

      var tries = 0;
      while (offset < size) {
        stopped();
        await raf.setPosition(offset);
        final bytes = await raf.read(_chunk);
        final start = offset;
        final r = await _sendChunk(
          url,
          bytes,
          start,
          (sent) => onProgress((start + sent) / size),
          stop,
        );
        final moved = r?.statusCode == 204 ? _offsetOf(r) : null;
        if (moved != null) {
          offset = moved;
          tries = 0;
          onProgress(offset / size);
          continue;
        }
        if (!_retryable(r) || tries == _delays.length) throw _failure(r);
        await Future<void>.delayed(_delays[tries++]);
        stopped();
        final head = await _try('HEAD', url, cancel: stop);
        if (head?.statusCode == 200) offset = _offsetOf(head) ?? offset;
      }
      return Uri.parse(url).pathSegments.last;
    } finally {
      await raf.close();
    }
  }

  String _at(String location) =>
      Uri.parse(_cfg.web).resolve(location).toString();
}

final pinsRepositoryProvider = Provider<PinsRepository>((ref) {
  ref.watch(signedInProvider); // a new cookie for every sign-in
  return PinsRepository(
    ref.watch(appConfigProvider),
    ref.watch(apiClientProvider),
  );
});
