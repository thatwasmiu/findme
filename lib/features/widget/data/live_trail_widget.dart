import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/widget/data/file_day_log.dart';
import 'package:findme/features/widget/data/home_widget_host.dart';
import 'package:findme/features/widget/data/render.dart';
import 'package:findme/features/widget/data/tile_cache.dart';
import 'package:findme/features/widget/data/vector_tiles.dart';
import 'package:findme/features/widget/data/widget_updater.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';

/// The real widget on Android. iPhone needs a WidgetKit extension first (guide chapter 17), so nothing happens there.
TrailWidget liveTrailWidget(TargetPlatform platform) {
  if (platform == TargetPlatform.android) {
    return WidgetUpdater(_load, DateTime.now);
  }
  if (platform == TargetPlatform.iOS) unawaited(_iosSpike());
  return NoTrailWidget();
}

/// ponytail: iPhone widget parked (docs/HANDOFF.md). The test widget `ios/FindMeWidget` stays as a check: this writes
/// the time to the App Group so it can show whether the signing gives one. Replace with the real widget once it does.
Future<void> _iosSpike() async {
  try {
    await HomeWidget.setAppGroupId('group.app.findme.mobile');
    final now = DateTime.now();
    final hm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    await HomeWidget.saveWidgetData<String>('spike', hm);
    await HomeWidget.updateWidget(iOSName: 'FindMeWidget');
  } on Object catch (_) {} // a widget problem must never stop the app
}

Future<WidgetParts> _load() async {
  final root = await getApplicationSupportDirectory();
  // This folder is excluded from Android backup (res/xml/backup_rules.xml): it holds locations.
  final dir = Directory('${root.path}/widget');
  await dir.create(recursive: true);
  final asset = await rootBundle.load('assets/images/furr_tiger.webp');
  final furrTiger = asset.buffer.asUint8List(
    asset.offsetInBytes,
    asset.lengthInBytes,
  );
  // The app's own map when MAP_URL is set (painted here: no MapLibre in the background), else OpenStreetMap's tiles.
  // Each keeps its own folder, so a build that switches never mixes the two.
  final mapUrl = AppConfig.fromEnvironment().map;
  final vector = mapUrl == null
      ? null
      : VectorWidgetTiles(
          mapUrl,
          Directory('${root.path}/maps'),
          colours: _pickedColours(root.path),
        );
  return WidgetParts(
    days: FileDayLog(dir),
    tiles: TileCache(
      Directory('${dir.path}/${vector == null ? 'tiles' : 'map_tiles'}'),
      vector?.png ?? fetchOsmTile,
      DateTime.now,
    ),
    host: HomeWidgetHost(dir),
    render: (scene, tiles) =>
        renderWidgetPng(scene, tiles, furrTiger, tint: vector == null),
  );
}

/// The colours of the map style picked in 👤 Kiểu bản đồ, written there for the widget; the app's own otherwise.
WidgetMapColours _pickedColours(String support) {
  try {
    final f = File(widgetColoursPath(support));
    if (f.existsSync()) {
      return WidgetMapColours.fromJson(jsonDecode(f.readAsStringSync()));
    }
  } on Object {
    // unreadable: the app's own colours
  }
  return const WidgetMapColours();
}
