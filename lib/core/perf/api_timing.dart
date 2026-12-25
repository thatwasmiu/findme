import 'package:dio/dio.dart';
import 'package:findme/core/crash/crash_reports.dart';
import 'package:findme/core/debug/debug_log.dart' show callName;
import 'package:flutter/widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// A call that takes at least this long is slow.
const slowCall = Duration(seconds: 1);

/// Times the app's calls for Sentry (guide 21 §13). Sent:
/// - every call made while the app or a screen is opening, as a part of that opening;
/// - any other call that failed or took [slowCall], while someone looks at the app;
/// - in the background only what the server itself got wrong (5xx): no network is everyday there, and each report
///   would use the radio once more.
///
/// A call goes out as method, masked path, status and time ([callName]). Never the address, the ids in it, a header or
/// a body.
class ApiTiming extends Interceptor {
  ApiTiming({DateTime Function()? now, bool Function()? inFront})
    : _now = now ?? DateTime.now,
      _inFront = inFront ?? _onScreen;

  final DateTime Function() _now;
  final bool Function() _inFront;

  static const _key = 'apiTiming';

  // null: just started, no lifecycle message yet.
  static bool _onScreen() => switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    _ => false,
  };

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final front = _inFront();
    options.extra[_key] = (
      at: _now(),
      front: front,
      // Started now, not when the answer comes: the opening it belongs to stays open until its calls end.
      span: front && _opening
          ? Sentry.startInactiveSpan(
              _name(options),
              attributes: _about(options),
            )
          : null,
    );
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _done(response.requestOptions, status: response.statusCode);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _done(err.requestOptions, status: err.response?.statusCode, why: err.type);
    handler.next(err);
  }

  /// The app or a screen is opening: Sentry keeps such a span as the current one until it is quiet for 3 s.
  // The hub is marked internal, but the SDK has no public way to ask for the current streamed span.
  // ignore: invalid_use_of_internal_member
  static bool get _opening => Sentry.currentHub.getActiveSpan() != null;

  static String _name(RequestOptions o) =>
      '${o.method} ${callName(o).split('?').first}';

  static Map<String, SentryAttribute> _about(RequestOptions o) => {
    'sentry.op': SentryAttribute.string('http.client'),
    'http.request.method': SentryAttribute.string(o.method),
  };

  void _done(RequestOptions o, {int? status, DioExceptionType? why}) {
    final call = o.extra.remove(
      _key,
    ) as ({DateTime at, bool front, SentrySpanV2? span})?;
    if (call == null) return;
    final cancelled = why == DioExceptionType.cancel;
    final failed = !cancelled && (status == null || status >= 400);
    final result = {
      if (status != null)
        'http.response.status_code': SentryAttribute.int(status),
      if (failed)
        'error.type': SentryAttribute.string(
          status == null ? why?.name ?? 'unknown' : '$status',
        ),
      '${labelPrefix}slow_call': SentryAttribute.bool(
        _now().difference(call.at) >= slowCall,
      ),
    };
    void end(SentrySpanV2 span) {
      if (failed) span.status = SentrySpanStatusV2.error;
      span
        ..setAttributes(result)
        ..end(endTimestamp: _now());
    }

    if (call.span case final span?) return end(span);
    // Both: a phone that slept in between makes any call look slow.
    final front = call.front && _inFront();
    final slow = _now().difference(call.at) >= slowCall;
    if (front ? failed || slow : (status ?? 0) >= 500) {
      Sentry.startSpanSync<void>(
        _name(o),
        end,
        parentSpan: null,
        startTimestamp: call.at,
        attributes: _about(o),
      );
    }
  }
}
