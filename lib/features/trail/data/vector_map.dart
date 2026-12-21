import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's own Vietnam map (travel-heatmap's Map publish workflow puts it on R2): `<mapUrl>/latest.json` names the
/// newest `vietnam-<date>.pmtiles`, and `assets/map/style.json` (Protomaps' light style in the app's pastel colours,
/// Vietnamese labels) is filled in with that file's address. MapLibre reads only the parts of the file it needs.
const mapStyleAsset = 'assets/map/style.json';

final _mapFile = RegExp(r'^vietnam-\d{8}\.pmtiles$');

/// The map file `latest.json` names, or null when it names none or something unexpected.
String? mapFileFromLatest(Object? latest) {
  final data = latest is String ? _decode(latest) : latest;
  if (data is! Map) return null;
  final file = data['file'];
  return file is String && _mapFile.hasMatch(file) ? file : null;
}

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

/// The style JSON for the app's own map; null = no map address set, or no answer: the map uses OpenStreetMap's tiles.
// ponytail: asks for latest.json at every start and does not remember the file, so with no signal the map falls back
// to OSM's tiles (cached ones only); the offline download comes in the next step of the plan.
final vectorMapStyleProvider = FutureProvider<String?>((ref) async {
  final base = ref.watch(appConfigProvider).map;
  if (base == null) return null;
  try {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    final res = await dio.get<Object?>('$base/latest.json');
    final file = mapFileFromLatest(res.data);
    if (file == null) return null;
    final template = await rootBundle.loadString(mapStyleAsset);
    return fillMapStyle(template, '$base/$file');
  } on Object {
    return null;
  }
});
