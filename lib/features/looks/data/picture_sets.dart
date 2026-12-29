import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Sets of map pictures imported from a file on the phone (👤 Hình trên bản đồ). A set is one JSON file, made by
/// `tool/map/make_picture_pack.py` from a folder of PNGs:
///
/// ```json
/// {
///   "findmePictures": 1,
///   "name": "Kẹo ngọt",
///   "sprite": { "1x": { "index": { … }, "png": "<base64>" }, "2x": { … } }
/// }
/// ```
///
/// Only pictures are read: no layer, colour or address, so a set can't make the phone call anyone or slow the map down
/// more than the app's own sets do.

/// The largest a picture may be on the map, in logical px at its full size (the app's own are 32).
const maxPictureSize = 48;

/// Why a file was refused, for the picker's message.
enum PictureSetProblem { notASet, tooBig, outsideAddress, missing, badImage }

class PictureSetError implements Exception {
  const PictureSetError(this.problem, [this.names = const []]);
  final PictureSetProblem problem;

  /// The pictures it lacks ([PictureSetProblem.missing]).
  final List<String> names;

  @override
  String toString() => 'PictureSetError(${problem.name})';
}

/// A set that passed the checks, ready to be saved.
class PictureSet {
  const PictureSet({
    required this.id,
    required this.name,
    required this.sprite,
  });

  /// From the file's bytes, so importing the same file twice keeps one copy.
  final String id;
  final String name;

  /// `game.json`, `game.png`, `game@2x.json`, `game@2x.png`.
  final Map<String, Uint8List> sprite;
}

/// Reads and checks a set's file. Throws [PictureSetError] with the first reason it can't be used.
Future<PictureSet> parsePictureSet(Uint8List bytes) async {
  if (bytes.length > maxPackBytes) {
    throw const PictureSetError(PictureSetProblem.tooBig);
  }
  final Object? data;
  try {
    data = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const PictureSetError(PictureSetProblem.notASet);
  }
  final name = data is Map ? data['name'] : null;
  if (data is! Map ||
      data['findmePictures'] != 1 ||
      name is! String ||
      name.trim().isEmpty ||
      data['sprite'] is! Map) {
    throw const PictureSetError(PictureSetProblem.notASet);
  }
  final Map<String, Uint8List> sprite;
  try {
    sprite = readSprite(data['sprite']);
  } on StylePackError catch (e) {
    throw PictureSetError(
      e.problem == StylePackProblem.outsideAddress
          ? PictureSetProblem.outsideAddress
          : PictureSetProblem.badImage,
    );
  }
  for (final suffix in ['', '@2x']) {
    final index = jsonDecode(utf8.decode(sprite['game$suffix.json']!)) as Map;
    final missing = neededPictures.difference(index.keys.toSet());
    if (missing.isNotEmpty) {
      throw PictureSetError(PictureSetProblem.missing, missing.toList());
    }
    for (final MapEntry(:key, :value) in index.entries) {
      final e = value as Map;
      final ratio = e['pixelRatio'];
      final w = e['width'] as int;
      final h = e['height'] as int;
      if (ratio is! num ||
          ratio <= 0 ||
          w <= 0 ||
          h <= 0 ||
          (drawnPictures.contains(key) &&
              (w / ratio > maxPictureSize || h / ratio > maxPictureSize))) {
        throw const PictureSetError(PictureSetProblem.badImage);
      }
    }
    // The name boxes and patterns are in there too: a sheet that doesn't open would take them off the map.
    if (!await _opens(sprite['game$suffix.png']!)) {
      throw const PictureSetError(PictureSetProblem.badImage);
    }
  }
  return PictureSet(id: packId(bytes), name: packName(name), sprite: sprite);
}

Future<bool> _opens(Uint8List png) async {
  try {
    (await _decode(png)).dispose();
    return true;
  } on Object {
    return false;
  }
}

Future<ui.Image> _decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// A saved set as the map uses it.
typedef SavedPictures = ({String spriteUrl, Set<String> names});

/// Imported sets on the phone: `<root>/<id>/` holds the four sprite files and, written last, `set.json` with the name.
class PictureSetStore {
  PictureSetStore(this._root);

  final Future<Directory> Function() _root;

  Future<Directory> _dir(String id) async =>
      Directory('${(await _root()).path}/$id');

  /// Saves [set] (again, if the same file was imported before).
  Future<void> install(PictureSet set) async {
    final dir = await _dir(set.id);
    if (dir.existsSync()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    for (final e in set.sprite.entries) {
      await File('${dir.path}/${e.key}').writeAsBytes(e.value, flush: true);
    }
    await File('${dir.path}/set.json')
        .writeAsString(jsonEncode({'name': set.name}), flush: true);
  }

  /// The saved sets, by name.
  Future<List<SavedStyle>> list() async {
    final root = await _root();
    if (!root.existsSync()) return const [];
    final out = <SavedStyle>[];
    for (final d in root.listSync().whereType<Directory>()) {
      try {
        final meta = jsonDecode(File('${d.path}/set.json').readAsStringSync());
        out.add((
          id: d.uri.pathSegments.lastWhere((s) => s.isNotEmpty),
          name: (meta as Map)['name'] as String,
        ));
      } on Object {
        // a half-written or broken folder: not offered
      }
    }
    return out..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> delete(String id) async {
    final dir = await _dir(id);
    if (dir.existsSync()) await dir.delete(recursive: true);
  }

  /// The set's sprite address and the pictures in it, or null when it's gone.
  Future<SavedPictures?> load(String id) async {
    try {
      final dir = await _dir(id);
      if (!File('${dir.path}/set.json').existsSync()) return null;
      final index = jsonDecode(
        await File('${dir.path}/game.json').readAsString(),
      );
      return (
        spriteUrl: 'file://${dir.path}/game',
        names: (index as Map).keys.cast<String>().toSet(),
      );
    } on Object {
      return null;
    }
  }

  /// The set as a file again, for a look file; null when it's gone.
  Future<Map<String, Object?>?> file(String id) async {
    try {
      final dir = await _dir(id);
      final meta = jsonDecode(
        await File('${dir.path}/set.json').readAsString(),
      );
      return {
        'findmePictures': 1,
        'name': (meta as Map)['name'],
        'sprite': await spriteFile(dir),
      };
    } on Object {
      return null;
    }
  }

  /// The set's larger sheet and where each picture sits on it, for the picker; null when it's gone.
  Future<PictureSheet?> sheet(String id) async {
    try {
      final dir = await _dir(id);
      final index = jsonDecode(
        await File('${dir.path}/game@2x.json').readAsString(),
      ) as Map;
      final image = await _decode(
        await File('${dir.path}/game@2x.png').readAsBytes(),
      );
      return (
        image: image,
        at: {
          for (final MapEntry(:key, value: e as Map) in index.entries)
            key as String: ui.Rect.fromLTWH(
              (e['x'] as int).toDouble(),
              (e['y'] as int).toDouble(),
              (e['width'] as int).toDouble(),
              (e['height'] as int).toDouble(),
            ),
        },
      );
    } on Object {
      return null;
    }
  }
}

typedef PictureSheet = ({ui.Image image, Map<String, ui.Rect> at});

final pictureSetStoreProvider = Provider<PictureSetStore>(
  (ref) => PictureSetStore(
    () async => Directory(
      '${(await getApplicationSupportDirectory()).path}/map-pictures',
    ),
  ),
);

final savedPictureSetsProvider = FutureProvider<List<SavedStyle>>(
  (ref) => ref.watch(pictureSetStoreProvider).list(),
);

/// An imported set's sheet, open only while the picker is.
// ignore: specify_nonobvious_property_types, the family's type isn't exported
final pictureSheetProvider = FutureProvider.autoDispose
    .family<PictureSheet?, String>((ref, id) async {
      final sheet = await ref.watch(pictureSetStoreProvider).sheet(id);
      if (sheet != null) {
        if (ref.mounted) {
          ref.onDispose(sheet.image.dispose);
        } else {
          sheet.image.dispose();
        }
      }
      return sheet;
    });
