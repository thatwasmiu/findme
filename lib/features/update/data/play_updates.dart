import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_update/in_app_update.dart';

/// A newer build Google Play offers this install (guide 28).
@immutable
class PlayUpdate {
  const PlayUpdate({
    required this.versionCode,
    this.flexible = false,
    this.immediate = false,
    this.downloaded = false,
  });

  /// The build Play offers (the "Play release" workflow's version code).
  final int versionCode;

  /// Play allows the update in the background: its small "Update available" box, the app stays usable while it
  /// downloads, then a restart installs it.
  final bool flexible;

  /// Play allows its full-screen update page.
  final bool immediate;

  /// Already downloaded by an earlier flexible update: only the restart is left.
  final bool downloaded;
}

/// How Play's update box ended.
enum UpdateAnswer {
  /// Flexible: downloaded, ready to install. Immediate: Play installed it (the app usually restarts first).
  done,

  /// "Not now" or the box was closed.
  declined,

  /// Play could not ask or could not download.
  failed,
}

/// Google Play's in-app updates (the in_app_update plugin over Play's own library). Android only, and only on a copy
/// that Play installed: a sideloaded APK, a debug build from `flutter run`, an iPhone, no Play Store or no network
/// all read as "no update". Nothing here throws.
abstract interface class PlayUpdates {
  /// The update Play offers, or null.
  Future<PlayUpdate?> check();

  /// Play's small update box; completes once the download finished (or the box was declined). Call [check] first.
  Future<UpdateAnswer> startFlexible();

  /// Play's full-screen update page. Call [check] first.
  Future<UpdateAnswer> startImmediate();

  /// Installs what [startFlexible] downloaded: Play restarts the app.
  Future<void> install();
}

class InAppPlayUpdates implements PlayUpdates {
  const InAppPlayUpdates();

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<PlayUpdate?> check() async {
    if (!_android) return null;
    try {
      final info = await InAppUpdate.checkForUpdate();
      final downloaded = info.installStatus == InstallStatus.downloaded;
      final available =
          info.updateAvailability == UpdateAvailability.updateAvailable ||
          (info.updateAvailability ==
                  UpdateAvailability.developerTriggeredUpdateInProgress &&
              downloaded);
      if (!available) return null;
      return PlayUpdate(
        versionCode: info.availableVersionCode ?? 0,
        flexible: info.flexibleUpdateAllowed,
        immediate: info.immediateUpdateAllowed,
        downloaded: downloaded,
      );
    } on Object catch (e) {
      // Not installed from Play (Play says "not owned"), no Play Store, offline: simply no update.
      debugPrint('update check failed: ${e.runtimeType}');
      return null;
    }
  }

  @override
  Future<UpdateAnswer> startFlexible() =>
      _answer(InAppUpdate.startFlexibleUpdate);

  @override
  Future<UpdateAnswer> startImmediate() =>
      _answer(InAppUpdate.performImmediateUpdate);

  Future<UpdateAnswer> _answer(Future<AppUpdateResult> Function() start) async {
    if (!_android) return UpdateAnswer.failed;
    try {
      return switch (await start()) {
        AppUpdateResult.success => UpdateAnswer.done,
        AppUpdateResult.userDeniedUpdate => UpdateAnswer.declined,
        AppUpdateResult.inAppUpdateFailed => UpdateAnswer.failed,
      };
    } on Object catch (e, st) {
      reportQuiet('update: failed', e, st);
      return UpdateAnswer.failed;
    }
  }

  @override
  Future<void> install() async {
    if (!_android) return;
    try {
      await InAppUpdate.completeFlexibleUpdate();
    } on Object catch (e, st) {
      reportQuiet('update: install failed', e, st);
    }
  }
}

final playUpdatesProvider = Provider<PlayUpdates>(
  (_) => const InAppPlayUpdates(),
);
