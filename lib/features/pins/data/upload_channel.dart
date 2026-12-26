import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Android's side of the photo uploads (`UploadWorker.kt`). Dart sends the photos; Android keeps the app awake while it
/// does, and starts Dart again without a screen when there is a connection and photos are left. On iPhone every call
/// does nothing: photos go up while the app is open.
class UploadChannel {
  static const _ch = MethodChannel('findme/uploads');

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  /// Photos wait: Android runs the worker as soon as there is a connection.
  Future<void> wanted() => _call('wanted');

  /// Dart has stopped sending. [left]: photos still wait for a connection, so the worker tries again later.
  Future<void> settled({required bool left}) => _call('settled', left);

  /// The worker runs and this app already does: send now.
  void onGo(void Function() f) {
    if (!_android) return;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'go') f();
    });
  }

  /// Never fails the caller: without the worker, photos still go up while the app is open.
  Future<void> _call(String method, [Object? args]) async {
    if (!_android) return;
    try {
      await _ch.invokeMethod<void>(method, args);
    } on Object catch (e, st) {
      reportQuiet('uploads: $method did not reach Android', e, st);
    }
  }
}

final uploadChannelProvider = Provider<UploadChannel>((_) => UploadChannel());
