import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// A failure the app got over by itself, as Sentry shows it: `push: register failed: PlatformException unknown
/// AUTHENTICATION_FAILED`. Never the error's own text: a FormatException quotes the answer it could not read.
class QuietFailure implements Exception {
  const QuietFailure(this.what, this.why);

  /// Which part, then what did not work: `live: …`. A fixed text.
  final String what;
  final String why;

  @override
  String toString() => '$what: $why';
}

/// The same failure goes out once in this long while the app stays alive.
const quietEvery = Duration(hours: 24);

/// Different failures sent in [quietEvery], at most: Sentry's free plan takes 5000 errors a month from everyone
/// together.
const quietMax = 20;

final _sent = <String, DateTime>{};

/// Says on the console that [what] failed, and tells Sentry when it is not an everyday thing ([everyday]). For errors
/// the app catches and lives with: nobody sees them otherwise.
void reportQuiet(String what, Object error, [StackTrace? stack]) {
  debugPrint('$what (${error.runtimeType})');
  if (!Sentry.isEnabled || everyday(error)) return;
  final failure = QuietFailure(what, describe(error));
  if (!quietDue('$failure', DateTime.now())) return;
  unawaited(
    Sentry.captureException(
      failure,
      stackTrace: stack,
      withScope: (scope) async {
        scope
          ..level = SentryLevel.warning
          ..fingerprint = ['quiet', what, failure.why];
        await scope.setTag('area', what.split(':').first);
      },
    ),
  );
}

/// Whether [key] may go out at [now]; if so, remembers that it did.
@visibleForTesting
bool quietDue(String key, DateTime now) {
  _sent.removeWhere((_, at) => now.difference(at) >= quietEvery);
  if (_sent.containsKey(key) || _sent.length >= quietMax) return false;
  _sent[key] = now;
  return true;
}

@visibleForTesting
void forgetQuiet() => _sent.clear();

/// Nothing to fix in the app: no network, signed out, location switched off.
@visibleForTesting
bool everyday(Object e) => switch (e) {
  NetworkError() ||
  AuthExpired() ||
  AccountMissing() ||
  TimeoutException() ||
  SocketException() ||
  LocationServiceDisabledException() ||
  PermissionDeniedException() => true,
  DioException(:final response) => response == null,
  // Google's push service could not be reached.
  _ => describe(e).contains('SERVICE_NOT_AVAILABLE'),
};

/// The error's kind and its short codes, nothing from its text.
String describe(Object e) => switch (e) {
  QuietFailure(:final why) => why,
  ApiStatus(:final status) || HttpError(:final status) => 'HTTP $status',
  AuthError(:final code) => _join('AuthError', code),
  DioException(:final response) => 'HTTP ${response?.statusCode}',
  FirebaseException(:final plugin, :final code, :final message) => _join(
    'FirebaseException',
    '$plugin/$code',
    message,
  ),
  PlatformException(:final code, :final message) => _join(
    'PlatformException',
    code,
    message,
  ),
  GoogleSignInException(:final code, :final description) => _join(
    'GoogleSignInException',
    code.name,
    description,
  ),
  _ => '${e.runtimeType}',
};

final _code = RegExp(r'^[A-Za-z0-9_./ -]{1,60}$');

/// `AUTHENTICATION_FAILED`: how Google's services name what went wrong, inside a longer text.
final _constant = RegExp('[A-Z]{2,}(?:_[A-Z]+)+');

String _join(String type, String code, [String? message]) => [
  type,
  if (_code.hasMatch(code)) code,
  ?_constant.firstMatch(message ?? '')?[0],
].join(' ');
