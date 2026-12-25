import 'dart:async';

import 'package:findme/core/config/version.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:sentry_flutter/sentry_flutter.dart';

/// Sentry project key, from `SENTRY_DSN` in `config/*.json`. Empty = no crash reports (tests, forks, example config).
const sentryDsn = String.fromEnvironment('SENTRY_DSN');

/// This build reports to Sentry.
const bool crashReportsOn = sentryDsn != '';

/// The part of app starts, screen openings and calls that is timed: all of them. Someone using the app should cause a
/// few hundred spans an hour (an estimate; `ApiTiming` leaves the quick calls between screens out), and Sentry's free
/// plan takes 5 million a month.
// ponytail: everything is sent; lower this when Sentry's Stats page nears the plan's limit (hundreds of daily users).
const tracesSampleRate = 1.0;

/// Flutter's binding for the entry with a screen. Sentry's own one is needed to see frames; without a DSN the app
/// keeps the plain one.
void ensureScreenBinding() {
  if (crashReportsOn) {
    SentryWidgetsFlutterBinding.ensureInitialized();
  } else {
    WidgetsFlutterBinding.ensureInitialized();
  }
}

/// Starts Sentry, then [run]s the app inside it. Without a DSN it just runs.
///
/// [screen]: also times app starts, screens and calls (guide 21 §13). The entries without a screen never do: nobody
/// waits for them, and each timing sent would wake the phone's radio while it tracks in a pocket.
///
/// Nothing that identifies a person or a place may leave the phone: no user, no request, no print breadcrumbs, and
/// every string in an event goes through [scrub], every timing through [scrubSpan]. Native (Java/Kotlin, NDK, ANR)
/// events skip the Dart `beforeSend`; they carry stack traces, device info and the labels ([setLabel]) only, and the
/// native side sends no timings.
Future<void> withCrashReports(
  FutureOr<void> Function() run, {
  bool screen = false,
}) async {
  if (!crashReportsOn) {
    await run();
    return;
  }
  await SentryFlutter.init(
    (o) => sentryOptions(o, screen: screen),
    appRunner: run,
  );
}

/// What Sentry may collect, and the filters everything passes on its way out.
@visibleForTesting
void sentryOptions(SentryFlutterOptions o, {required bool screen}) {
  o
    ..dsn = sentryDsn
    ..release = 'findme@$appVersion'
    ..environment = kReleaseMode ? 'release' : 'debug'
    ..sendDefaultPii = false
    ..enablePrintBreadcrumbs = false
    ..attachScreenshot = false
    ..attachViewHierarchy = false
    ..tracesSampleRate = screen ? tracesSampleRate : null
    // Spans go out one by one; `beforeSendTransaction` never runs in this mode, `beforeSendSpan` does.
    ..traceLifecycle = SentryTraceLifecycle.stream
    ..beforeSend = ((e, _) => scrubEvent(e))
    ..beforeSendSpan = ((s, _) => scrubSpan(s))
    ..beforeBreadcrumb = ((b, _) => b == null ? null : scrubBreadcrumb(b));
}

/// A label on everything sent from now on: events (native ones too) and timings. Fixed words only, never something a
/// person typed.
void setLabel(String name, String value) {
  if (!Sentry.isEnabled) return;
  unawaited(
    Future.sync(() => Sentry.configureScope((s) => s.setTag(name, value))),
  );
  Sentry.setAttributes({'$labelPrefix$name': SentryAttribute.string(value)});
}

/// Our own attributes on spans start with this.
const labelPrefix = 'findme.';

/// The attributes a span may carry besides our own. Anything else (urls, the user, the phone's name or time zone, what
/// a later SDK adds) is dropped.
const _spanKeys = {
  'app.build',
  'app.version',
  'device.brand',
  'device.family',
  'device.manufacturer',
  'device.model',
  'device.memory_size',
  'device.processor_count',
  'error.type',
  'flutter.frame.deferred',
  'flutter.frame.warm_up',
  'flutter.version',
  'http.request.method',
  'http.response.status_code',
  'os.name',
  'os.version',
  'thread.id',
  'thread.name',
};
const List<String> _spanGroups = [
  'sentry.',
  'frames.',
  'app.vitals.',
  labelPrefix,
];

/// Made up by the SDK, and [scrub] would take them for a person's ids.
const _spanIds = {'sentry.segment.id', 'sentry.release'};

/// A timing: its name and texts go through [scrub], and only known attributes stay.
void scrubSpan(SentrySpanV2 span) {
  span.name = scrub(span.name);
  for (final e in span.attributes.entries) {
    final v = e.value.value;
    if (!_spanKeys.contains(e.key) && !_spanGroups.any(e.key.startsWith)) {
      span.removeAttribute(e.key);
    } else if (v is String && !_spanIds.contains(e.key)) {
      span.setAttribute(e.key, SentryAttribute.string(scrub(v)));
    }
  }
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
