import 'package:findme/app.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/config/version.dart';
import 'package:findme/core/crash/crash_reports.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/crash_labels.dart';
import 'package:findme/features/calls/call_boot.dart';
import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/pins/upload_boot.dart';
import 'package:findme/features/tracker/boot.dart';
import 'package:findme/features/tracker/data/geolocator_source.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/widget/data/live_trail_widget.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

Future<void> main() async {
  ensureScreenBinding();
  debugPrint('Find Me $appVersion');
  if (debugConsoleEnabled) DebugLog.instance.hookErrors();
  await loadLang(); // the saved choice, else the phone's language
  await loadColours(); // the picked ones, else navy and gold
  await withCrashReports(_runApp, screen: true);
}

void _runApp() {
  try {
    final cfg = AppConfig.fromEnvironment();
    runApp(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(cfg),
          locationSourceProvider.overrideWithValue(GeolocatorSource()),
          trailWidgetProvider.overrideWithValue(
            liveTrailWidget(defaultTargetPlatform),
          ),
        ],
        child: const FindMeApp(),
      ),
    );
  } on StateError catch (e) {
    runApp(
      ConfigErrorApp(e.message),
    ); // missing config: say how to fix it instead of crashing
  }
}

List<Override> _headless() => [
  appConfigProvider.overrideWithValue(AppConfig.fromEnvironment()),
  locationSourceProvider.overrideWithValue(GeolocatorSource()),
  trailWidgetProvider.overrideWithValue(liveTrailWidget(defaultTargetPlatform)),
];

/// Run by Android's `BootReceiver` after a reboot when tracking was on: no screen, just the tracker.
@pragma('vm:entry-point')
Future<void> trackerBoot() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLang(); // the tracker's notification speaks it too
  await withCrashReports(
    () async =>
        watchLabels(await startTrackerHeadless(_headless()), map: false),
  );
}

/// Run by Android's `UploadWorker` when photos wait, there is a connection and the app is not running: sends them.
@pragma('vm:entry-point')
Future<void> photoUploads() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLang();
  await withCrashReports(() async {
    await sendPhotosHeadless(_headless());
  });
}

/// Run by Android's `RingService` when someone calls and the app is not running: this phone tells the caller it rings.
@pragma('vm:entry-point')
Future<void> callRing() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLang();
  await withCrashReports(() async {
    await ringHeadless(_headless());
  });
}

/// Run by Android's `TripBridge` when the Quick Settings tile or the widget button is tapped and no engine runs:
/// the tracker, then the command (`toggle`: start with the last preset, or end).
@pragma('vm:entry-point')
Future<void> tripCommand(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLang();
  await withCrashReports(() async {
    final c = await startTrackerHeadless(_headless());
    watchLabels(c, map: false);
    if (args.isNotEmpty && args.first == 'toggle') {
      await c.read(trackerControllerProvider.notifier).toggleTrip();
    }
  });
}
