import 'dart:async';

import 'package:findme/core/config/version.dart';
import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Sentry project key, from `SENTRY_DSN` in `config/*.json`. Empty = no crash reports (tests, forks, example config).
const sentryDsn = String.fromEnvironment('SENTRY_DSN');

/// Starts Sentry, then [run]s the app inside it. Without a DSN it just runs.
///
/// Nothing that identifies a person or a place may leave the phone: no user, no request, no print breadcrumbs, and
/// every string in an event goes through [scrub]. Native (Java/Kotlin, NDK, ANR) events skip the Dart `beforeSend`;
/// they carry stack traces and device info only.
Future<void> withCrashReports(FutureOr<void> Function() run) async {
  if (sentryDsn.isEmpty) {
    await run();
    return;
  }
  await SentryFlutter.init((o) {
    o
      ..dsn = sentryDsn
      ..release = 'findme@$appVersion'
      ..environment = kReleaseMode ? 'release' : 'debug'
      ..sendDefaultPii = false
      ..enablePrintBreadcrumbs = false
      ..attachScreenshot = false
      ..attachViewHierarchy = false
      ..beforeSend = ((e, _) => scrubEvent(e))
      ..beforeBreadcrumb = ((b, _) => b == null ? null : scrubBreadcrumb(b));
  }, appRunner: run);
}

SentryEvent scrubEvent(SentryEvent e) {
  e
    ..user = null
    ..request = null
    ..serverName = null
    ..breadcrumbs = e.breadcrumbs?.map(scrubBreadcrumb).toList();
  final m = e.message;
  if (m != null) {
    e.message = SentryMessage(scrub(m.formatted));
  }
  for (final x in e.exceptions ?? const <SentryException>[]) {
    final v = x.value;
    if (v != null) x.value = scrub(v);
  }
  final t = e.transaction;
  if (t != null) e.transaction = scrub(t);
  // FlutterError's widget description and "information" (can quote state values)
  final d = e.contexts['flutter_error_details'];
  if (d is Map) {
    e.contexts['flutter_error_details'] = d.map(
      (k, v) => MapEntry(k, v is String ? scrub(v) : v),
    );
  }
  return e;
}

Breadcrumb scrubBreadcrumb(Breadcrumb b) {
  final m = b.message;
  if (m != null) b.message = scrub(m);
  b.data = null; // http/navigation data can hold urls, ids and arguments
  return b;
}

final _rules = <(RegExp, String)>[
  (RegExp(r'[^\s@/]+@[^\s@/]+\.[A-Za-z]{2,}'), '<email>'),
  (RegExp(r'Bearer\s+\S+', caseSensitive: false), 'Bearer <token>'),
  // a url's query string carries tokens and tickets (only after a url: `String?` in type errors stays)
  (RegExp(r'''(?<=https?://[^\s?'"]*)\?[^\s#'"]*'''), '?<query>'),
  // coordinates: GPS gives 5+ decimals; 4 keeps ~10 m
  (RegExp(r'-?\d{1,3}\.\d{4,}'), '<num>'),
  // share/trip ids (base64url), hex tokens, JWT parts: long and holding a digit
  (RegExp(r'(?<![A-Za-z0-9_-])(?=[A-Za-z0-9_-]*\d)[A-Za-z0-9_-]{16,}'), '<id>'),
  // friend codes: 8 symbols from 23456789ABCDEFGHJKLMNPQRSTUVWXYZ
  (RegExp('(?<![A-Za-z0-9])[2-9A-HJ-NP-Z]{8}(?![A-Za-z0-9])'), '<code>'),
];

/// Takes out emails, tokens, query strings, coordinates, ids and friend codes.
/// ponytail: pattern-based, so a secret in an unknown shape gets through; add a rule when one shows up in Sentry.
String scrub(String s) {
  var out = s;
  for (final (re, to) in _rules) {
    out = out.replaceAll(re, to);
  }
  return out;
}
