import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/looks/data/map_pictures.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's own Vietnam map (travel-heatmap's Map publish workflow puts it on R2): `<mapUrl>/latest.json` names the
/// newest `vietnam-<date>.pmtiles` (zoom 14, the offline download) and, under `stream`, `vietnam-<date>-z15.pmtiles`
/// (zoom 15, more places and building names, streamed online), and `assets/map/style.json` (Protomaps' light style made
/// into a cute game map, Vietnamese labels) is filled in with that file's address. MapLibre reads only the parts of
/// the file it needs.
const mapStyleAsset = 'assets/map/style.json';

/// The land colour of `assets/map/style.json`, for what sits behind the map while it loads.
const ownMapLand = Color(0xFFFFF1D6);

/// The map's own sprite (place badges, name boxes, tree and ripple patterns), drawn by `tool/map/game_sprite.py`.
const mapSpriteFolder = 'assets/map/sprite';

/// A sprite's files: MapLibre adds `.json` / `.png` (and `@2x`) to the sprite address itself. `game` = the round
/// badges; the others are the sets of [MapPictures].
List<String> mapSpriteFiles([String sprite = 'game']) => [
  '$sprite.json',
  '$sprite.png',
  '$sprite@2x.json',
  '$sprite@2x.png',
];

/// A map file's name: `vietnam-<yyyymmdd>.pmtiles`.
final mapFileName = RegExp(r'^vietnam-(\d{8})\.pmtiles$');

/// A streamed map file's name: `vietnam-<yyyymmdd>-z<zoom>.pmtiles`.
final streamFileName = RegExp(r'^vietnam-(\d{8})-z\d{1,2}\.pmtiles$');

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

/// The file to stream online: `latest.json`'s `stream` file (zoom 15) when it names one, else its `file`; null when
/// it names nothing usable.
String? streamFileFromLatest(Object? latest) {
  final data = latest is String ? _decode(latest) : latest;
  if (data is! Map) return null;
  final stream = data['stream'];
  final file = stream is Map ? stream['file'] : null;
  if (file is String && streamFileName.hasMatch(file)) return file;
  return mapFileFromLatest(data);
}

Object? _decode(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

/// [template] with its source pointed at the map file at [fileUrl] and its sprite at [spriteUrl]. With no sprite the
/// style has none: the map still draws, without place badges, name boxes or the tree and ripple patterns. [pictures]
/// are the drawn ones in the sprite at [spriteUrl]; none = the badges.
String fillMapStyle(
  String template,
  String fileUrl, {
  String? spriteUrl,
  Set<String> pictures = const {},
}) {
  final style = jsonDecode(
    template.replaceAll('{{PMTILES_URL}}', 'pmtiles://$fileUrl'),
  ) as Map<String, dynamic>;
  if (spriteUrl == null) {
    style.remove('sprite');
  } else {
    style['sprite'] = spriteUrl;
  }
  return jsonEncode(spriteUrl == null ? style : withPictures(style, pictures));
}

/// Copies the files of [sprite] out of the app into [dir] (MapLibre reads a sprite from an address, and `file://` works
/// with no signal) and returns the sprite's address. A file already there with the same bytes is left alone.
Future<String> installMapSprite(
  Directory dir,
  Future<ByteData> Function(String asset) load, {
  String sprite = 'game',
}) async {
  await dir.create(recursive: true);
  for (final name in mapSpriteFiles(sprite)) {
    final data = await load('$mapSpriteFolder/$name');
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final file = File('${dir.path}/$name');
    if (file.existsSync() && _same(file.readAsBytesSync(), bytes)) continue;
    await file.writeAsBytes(bytes, flush: true);
  }
  return 'file://${dir.path}/$sprite';
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A set's sprite address on the phone, or null when it can't be copied (the map then draws without it).
// ignore: specify_nonobvious_property_types, the family's type isn't exported
final mapSpriteProvider = FutureProvider.family<String?, MapPictures>((
  ref,
  set,
) async {
  try {
    final support = await getApplicationSupportDirectory();
    return await installMapSprite(
      Directory('${support.path}/map-sprite'),
      rootBundle.load,
      sprite: set.sprite,
    );
  } on Object {
    return null;
  }
});

/// latest.json at [base] as JSON data, or null with no answer.
Future<Object?> fetchLatest(String base) async {
  try {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    return (await dio.get<Object?>('$base/latest.json')).data;
  } on Object {
    return null;
  }
}

/// The offline file latest.json at [base] names, or null with no answer.
Future<MapRelease?> fetchMapRelease(String base) async =>
    mapReleaseFromLatest(await fetchLatest(base));

/// The file to stream that latest.json at [base] names, or null with no answer.
Future<String?> fetchStreamFile(String base) async =>
    streamFileFromLatest(await fetchLatest(base));

/// SharedPreferences key: the map file the last start streamed, so the next one draws at once.
const mapFileKey = 'findme.mapFile';

/// The map file to stream from [base]. With one remembered from an earlier start it is returned at once, with no
/// wait for `latest.json`, which is asked in the background: a newer file is remembered and [onNewer] runs, so the
/// map switches to it. With none remembered, it waits for `latest.json` (null with no answer).
Future<String?> currentMapFile(
  String base,
  void Function() onNewer, {
  Future<String?> Function(String base) fetch = fetchStreamFile,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final known = prefs.getString(mapFileKey);
  final remembered =
      known != null &&
          (mapFileName.hasMatch(known) || streamFileName.hasMatch(known))
      ? known
      : null;
  Future<String?> ask() async {
    final file = await fetch(base);
    if (file == null) return null;
    if (file != remembered) await prefs.setString(mapFileKey, file);
    return file;
  }

  if (remembered == null) return await ask();
  unawaited(
    ask().then((file) {
      if (file != null && file != remembered) onNewer();
    }),
  );
  return remembered;
}

/// The file to stream when this start has a signal: asked once per app start, or null with no answer.
final onlineStreamFileProvider = FutureProvider<String?>((ref) async {
  final base = ref.watch(appConfigProvider).map;
  return base == null ? null : await fetchStreamFile(base);
});

/// The style JSON for the app's own map; null = no map address set, or no saved map, nothing remembered and no
/// answer from `latest.json`. Online it streams the zoom-15 file (`stream` in latest.json, more places and building
/// names). With a map saved on the phone (offline_map.dart) the map opens on that at once, with no network, and
/// switches to the stream once latest.json answers. With a map address set the app never falls back to
/// OpenStreetMap's tiles (map_view.dart).
// ponytail: online and offline is decided once per start: if the signal goes later, places not yet seen stay blank
// until the next start opens the saved file.
// ponytail: label fonts still come from Protomaps online (MapLibre keeps the ones it has fetched); the sprite is in
// the app.
final vectorMapStyleProvider = FutureProvider<String?>((ref) async {
  final base = ref.watch(appConfigProvider).map;
  if (base == null) return null;
  try {
    final saved = await ref.watch(savedMapProvider.future);
    final String url;
    final online = saved == null
        ? null
        : ref.watch(onlineStreamFileProvider).value;
    if (online != null) {
      url = '$base/$online';
    } else if (saved != null) {
      url = 'file://$saved';
    } else {
      final file = await currentMapFile(base, ref.invalidateSelf);
      if (file == null) return null;
      url = '$base/$file';
    }
    var template = await rootBundle.loadString(mapStyleAsset);
    final pictures = await ref.watch(mapPicturesProvider.future);
    SavedPictures? drawn;
    // An imported style (👤 Kiểu bản đồ) brings only its layers and maybe its sprite; sources and fonts stay ours. One
    // with its own sprite was drawn to go together, so it keeps its pictures whatever set is picked.
    final picked = await ref.watch(mapStyleChoiceProvider.future);
    if (picked != null) {
      final store = ref.read(mapStyleStoreProvider);
      final layers = await store.layers(picked);
      if (layers != null) {
        template = withLayers(template, layers);
        final own = await store.spriteUrl(picked);
        if (own != null) drawn = (spriteUrl: own, names: const {});
      }
    }
    if (pictures.file case final file? when drawn == null) {
      drawn = await ref.read(pictureSetStoreProvider).load(file);
    }
    final set = pictures.set;
    return fillMapStyle(
      template,
      url,
      spriteUrl:
          drawn?.spriteUrl ?? await ref.watch(mapSpriteProvider(set).future),
      pictures: drawn?.names ?? set.names,
    );
  } on Object {
    return null;
  }
});
