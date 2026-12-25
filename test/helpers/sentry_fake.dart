import 'dart:convert';

import 'package:findme/core/crash/crash_reports.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Sentry with the app's own options and filters, whose envelopes stay here instead of going to the network.
class FakeSentry implements Transport {
  final List<String> _raw = [];

  /// Everything that would have left the phone, as text.
  String get sent => _raw.join('\n');

  /// Inside `tester.runAsync`, or in a plain test: envelopes are written by real async work.
  static Future<FakeSentry> start() async {
    final fake = FakeSentry();
    forgetQuiet();
    final options = SentryFlutterOptions();
    await Sentry.init(
      (o) {
        sentryOptions(o as SentryFlutterOptions, screen: true);
        o
          ..dsn = 'https://key@o0.ingest.sentry.io/0'
          // Slow or skipped frames, native contexts and the like need a phone; the spans and filters do not.
          ..transport = fake;
      },
      // The only way to use the Flutter options without the phone's native SDK.
      // ignore: invalid_use_of_internal_member
      options: options,
    );
    addTearDown(Sentry.close);
    return fake;
  }

  @override
  Future<SentryId?> send(SentryEnvelope envelope) async {
    final parts = await envelope
        .envelopeStream(SentryOptions(dsn: 'https://key@o0.ingest.sentry.io/0'))
        .toList();
    _raw.add(utf8.decode([for (final p in parts) ...p]));
    return envelope.header.eventId;
  }

  Iterable<Map<String, dynamic>> get _items =>
      LineSplitter.split(sent)
          .where((l) => l.startsWith('{'))
          .map((l) => jsonDecode(l) as Map<String, dynamic>);

  /// The spans sent, attributes flattened to their values.
  Future<
    List<({String name, String status, bool alone, Map<String, Object?> data})>
  >
  spans() async {
    await _flush();
    return [
      for (final i in _items)
        if (i['items'] case final List<dynamic> items)
          for (final s in items.cast<Map<String, dynamic>>())
            if (s['span_id'] != null && s['name'] != null)
              (
                name: s['name'] as String,
                status: s['status'] as String,
                alone: s['parent_span_id'] == null,
                data: {
                  for (final a in ((s['attributes'] as Map?) ?? {}).entries)
                    a.key as String: (a.value as Map)['value'],
                },
              ),
    ];
  }

  Future<List<Map<String, dynamic>>> events() async {
    await _flush();
    return [
      for (final i in _items)
        if (i['exception'] != null || i['message'] != null) i,
    ];
  }

  /// Ended spans reach the buffer a few turns later; then it is emptied now, not after its 5 s.
  Future<void> _flush() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    // No public flush.
    // ignore: invalid_use_of_internal_member
    await Sentry.currentHub.options.telemetryProcessor.flush();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
