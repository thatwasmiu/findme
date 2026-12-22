import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's own Vietnam map (travel-heatmap's Map publish workflow puts it on R2): `<mapUrl>/latest.json` names the
/// newest `vietnam-<date>.pmtiles`, and `assets/map/style.json` (Protomaps' light style recoloured as a parchment RPG map,
/// Vietnamese labels) is filled in with that file's address. MapLibre reads only the parts of the file it needs.
const mapStyleAsset = 'assets/map/style.json';

/// The land colour of `assets/map/style.json`, for what sits behind the map while it loads.
const ownMapLand = Color(0xFFC4A46B);

/// A map file's name: `vietnam-<yyyymmdd>.pmtiles`.
final mapFileName = RegExp(r'^vietnam-(\d{8})\.pmtiles$');

/// The newest map file `latest.json` names and its size in bytes.
typedef MapRelease = ({String file, int bytes});

/// The release `latest.json` names, or null when it names none or something unexpected.
MapRelease? mapReleaseFromLatest(Object? latest) {
  final data = latest is String ? _decode(latest) : latest;
  if (data is! Map) return null;
  final file = data['file'];
  final bytes = data['bytes'];
  if (file is! String || !mapFileName.hasMatch(file)) return null;
  return (file: file, bytes: bytes is int && bytes > 0 ? bytes : 0);
}

/// The map file `latest.json` names, or null when it names none or something unexpected.
String? mapFileFromLatest(Object? latest) => mapReleaseFromLatest(latest)?.file;

Object? _decode(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

/// [template] with its source pointed at the map file at [fileUrl].
String fillMapStyle(String template, String fileUrl) =>
    template.replaceAll('{{PMTILES_URL}}', 'pmtiles://$fileUrl');

/// latest.json at [base], or null with no answer.
Future<MapRelease?> fetchMapRelease(String base) async {
  try {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    final res = await dio.get<Object?>('$base/latest.json');
    return mapReleaseFromLatest(res.data);
  } on Object {
    return null;
  }
}

/// SharedPreferences key: the map file the last start used, so the next one draws at once.
const mapFileKey = 'findme.mapFile';

/// The map file to stream from [base]. With one remembered from an earlier start it is returned at once, with no
/// wait for `latest.json`, which is asked in the background: a newer file is remembered and [onNewer] runs, so the
/// map switches to it. With none remembered, it waits for `latest.json` (null with no answer).
Future<String?> currentMapFile(
  String base,
  void Function() onNewer, {
  Future<MapRelease?> Function(String base) fetch = fetchMapRelease,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final known = prefs.getString(mapFileKey);
  final remembered = known != null && mapFileName.hasMatch(known)
      ? known
      : null;
  Future<String?> ask() async {
    final release = await fetch(base);
    if (release == null) return null;
    if (release.file != remembered) {
      await prefs.setString(mapFileKey, release.file);
    }
    return release.file;
  }

  if (remembered == null) return await ask();
  unawaited(
    ask().then((file) {
      if (file != null && file != remembered) onNewer();
    }),
  );
  return remembered;
}

/// The style JSON for the app's own map; null = no map address set, or no saved map, nothing remembered and no
/// answer from `latest.json`. A map saved on the phone (offline_map.dart) wins and needs no network for its shapes.
/// With a map address set the app never falls back to OpenStreetMap's tiles (map_view.dart).
// ponytail: labels and icons still come from Protomaps' fonts and sprite online (MapLibre keeps the ones it has
// fetched); keeping them in the app is the next step of the plan.
final vectorMapStyleProvider = FutureProvider<String?>((ref) async {
  final base = ref.watch(appConfigProvider).map;
  if (base == null) return null;
  try {
    final saved = await ref.watch(savedMapProvider.future);
    final String url;
    if (saved != null) {
      url = 'file://$saved';
    } else {
      final file = await currentMapFile(base, ref.invalidateSelf);
      if (file == null) return null;
      url = '$base/$file';
    }
    final template = await rootBundle.loadString(mapStyleAsset);
    return fillMapStyle(template, url);
  } on Object {
    return null;
  }
});
