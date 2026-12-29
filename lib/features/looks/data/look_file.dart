import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/data/map_pictures.dart';
import 'package:findme/features/looks/data/own_picture.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/data/sounds.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A whole look in one file, to give to someone else (👤 Toàn bộ giao diện): what is picked in every row, with the
/// imported pictures, colours, sounds and map packs in it. Made by `LookFiles.save`, one JSON file:
///
/// ```json
/// {
///   "findmeLook": 1,
///   "name": "Mùa thu",
///   "character": "fox",                              // the app's own, by name
///   "outfit": "plain", "trail": "stars",
///   "print": { "name": "Lá", "file": "<base64>" },   // or imported, whole
///   "markers": { "stop": { … }, "pin": null },       // null: the app's own
///   "colours": { "name": "Lá phong", "colours": { "panel": "#…", "gold": "#…" } },
///   "sounds": { "nearby": { … } },
///   "mapPictures": "town", "mapStyle": null
/// }
/// ```
///
/// A part that isn't there is left as it is. Every part goes through the same check as when it is imported alone, and
/// all of them before anything changes: a look is taken whole or not at all.
const int maxLookBytes = 28 * 1024 * 1024;

/// An imported part: its name and its bytes, checked. `source` names it on the phone.
typedef _Part = ({String name, Uint8List source, Uint8List checked});

/// Something the file says: null = the app's own.
typedef _Said<T> = ({T? value});

class LookFiles {
  const LookFiles(this._ref);

  final Ref _ref;

  ImportStore get _files => _ref.read(importStoreProvider);

  /// What is picked now, as a look file.
  Future<Uint8List> save(String name) async {
    final looks = _ref.read(looksProvider);
    final sounds = await _ref.read(soundsProvider.future);
    final pictures = await _ref.read(mapPicturesProvider.future);
    final style = await _ref.read(mapStyleChoiceProvider.future);
    final colours = _ref.read(coloursProvider);
    Future<Object?> part(ImportKind kind, Imported? own) async => own == null
        ? null
        : {
            'name': await _files.name(kind, own.id) ?? name,
            'file': base64Encode(await File(own.path).readAsBytes()),
          };
    final set = pictures.file;
    return utf8.encode(
      jsonEncode({
        'findmeLook': 1,
        'name': name,
        'character':
            await part(ImportKind.characters, looks.ownCharacter) ??
            looks.character.name,
        'outfit': looks.outfit.name,
        'trail': looks.trail.name,
        'print': await part(ImportKind.prints, looks.ownPrint),
        'markers': {
          for (final spot in MarkerSpot.values)
            spot.name: await part(ImportKind.markers, looks.markers[spot]),
        },
        'colours': colours == null ? null : await _colours(colours),
        'sounds': {
          for (final which in OwnSound.values)
            which.name: await part(ImportKind.sounds, sounds[which]),
        },
        'mapPictures': set == null
            ? pictures.set.name
            : await _ref.read(pictureSetStoreProvider).file(set) ??
                  MapPictures.badges.name,
        'mapStyle': style == null
            ? null
            : await _ref.read(mapStyleStoreProvider).file(style),
      }),
    );
  }

  Future<Object?> _colours(String id) async {
    final own = await _files.find(ImportKind.colours, id);
    if (own == null) return null;
    final data = jsonDecode(await File(own.path).readAsString()) as Map;
    return {'name': data['name'], 'colours': data['colours']};
  }

  /// Checks a look file, saves its parts beside the ones already imported and picks them all; answers its name. Throws
  /// [ImportError], [PictureSetError] or [StylePackError]; then nothing has changed.
  Future<String> use(Uint8List bytes) async {
    if (bytes.length > maxLookBytes) {
      throw const ImportError(ImportProblem.tooBig);
    }
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const ImportError(ImportProblem.notALook);
    }
    final name = data is Map ? data['name'] : null;
    if (data is! Map ||
        data['findmeLook'] != 1 ||
        name is! String ||
        name.trim().isEmpty) {
      throw const ImportError(ImportProblem.notALook);
    }

    // 1. Read and check everything.
    final character = await _picture(data, 'character', characterSide);
    final print = await _picture(data, 'print', printSide);
    final marks = <MarkerSpot, _Said<_Part>>{};
    final markers = _map(data['markers']);
    for (final spot in MarkerSpot.values) {
      final said = await _picture(markers, spot.name, markerSide);
      if (said != null) marks[spot] = said;
    }
    final noises = <OwnSound, _Said<_Part>>{};
    final sounds = _map(data['sounds']);
    if (_ref.read(soundPlayerProvider).available) {
      for (final which in OwnSound.values) {
        final said = _sound(sounds, which.name);
        if (said != null) noises[which] = said;
      }
    }
    final given = data['colours'];
    if (given != null) readColours(_map(given));
    final pack = data['mapPictures'];
    final set = pack is Map ? await parsePictureSet(_json(pack)) : null;
    final own = data['mapStyle'];
    final style = own is Map ? parseStylePack(_json(own)) : null;

    await _ready();

    // 2. Save it. A sound comes first: only the phone's own player can tell whether it plays.
    final soundIds = <OwnSound, String?>{};
    for (final MapEntry(key: which, value: said) in noises.entries) {
      final part = said.value;
      soundIds[which] = part == null
          ? null
          : await _ref
                .read(soundsProvider.notifier)
                .add(part.name, part.source);
    }
    Future<Imported?> keep(ImportKind kind, _Part? part) async => part == null
        ? null
        : await _files.install(
            kind,
            part.name,
            source: part.source,
            checked: part.checked,
          );
    var looks = _ref.read(looksProvider);
    if (character != null) {
      final picture = await keep(ImportKind.characters, character.value);
      looks = looks.copyWith(
        ownCharacter: () => picture,
        character: _named(Character.values, data['character']),
      );
    }
    if (print != null) {
      final picture = await keep(ImportKind.prints, print.value);
      looks = looks.copyWith(ownPrint: () => picture);
    }
    final spots = {...looks.markers};
    for (final MapEntry(key: spot, value: said) in marks.entries) {
      final picture = await keep(ImportKind.markers, said.value);
      if (picture == null) {
        spots.remove(spot);
      } else {
        spots[spot] = picture;
      }
    }
    looks = looks.copyWith(
      markers: spots,
      outfit: _named(FurrOutfit.values, data['outfit']),
      trail: _named(TrailStyle.values, data['trail']),
    );

    // 3. Pick it.
    await _ref.read(looksProvider.notifier).use(looks);
    for (final MapEntry(key: which, value: id) in soundIds.entries) {
      await _ref.read(soundsProvider.notifier).pick(which, id);
    }
    final choice = _ref.read(mapPicturesProvider.notifier);
    if (set != null) {
      await choice.import(_json(pack as Map));
    } else if (_named(MapPictures.values, pack) case final named?) {
      await choice.pick(named);
    }
    final styles = _ref.read(mapStyleChoiceProvider.notifier);
    if (style != null) {
      await styles.import(_json(own as Map));
    } else if (data.containsKey('mapStyle')) {
      await styles.pick(null);
    }
    // The colours last: they draw the whole app again.
    final paint = _ref.read(coloursProvider.notifier);
    if (given != null) {
      await paint.import(_json({'findmeColours': 1, ..._map(given)}));
    } else if (data.containsKey('colours')) {
      await paint.pick(null);
    }
    for (final kind in ImportKind.values) {
      _ref.invalidate(savedImportsProvider(kind));
    }
    return packName(name);
  }

  /// What is saved is read first: read after a pick, it would take the pick's place.
  Future<void> _ready() => Future.wait([
    _ref.read(soundsProvider.future),
    _ref.read(mapPicturesProvider.future),
    _ref.read(mapStyleChoiceProvider.future),
  ]);

  /// Everything the app's own again. What was imported stays in the lists, to be picked another time.
  Future<void> reset() async {
    await _ready();
    await _ref.read(looksProvider.notifier).use(plainLooks);
    for (final which in OwnSound.values) {
      await _ref.read(soundsProvider.notifier).pick(which, null);
    }
    await _ref.read(mapPicturesProvider.notifier).pick(MapPictures.badges);
    await _ref.read(mapStyleChoiceProvider.notifier).pick(null);
    await _ref.read(coloursProvider.notifier).pick(null);
  }
}

final lookFilesProvider = Provider<LookFiles>(LookFiles.new);

/// Nothing is picked but the app's own: the reset button has nothing to do.
final plainLookProvider = Provider<bool>(
  (ref) =>
      ref.watch(looksProvider) == plainLooks &&
      ref.watch(coloursProvider) == null &&
      (ref.watch(soundsProvider).value ?? const {}).isEmpty &&
      (ref.watch(mapPicturesProvider).value ?? plainPictures) ==
          plainPictures &&
      ref.watch(mapStyleChoiceProvider).value == null,
);

Map<Object?, Object?> _map(Object? v) => v is Map ? v : const {};

/// One of the app's own, by its name in the file; null for one this version doesn't have.
T? _named<T extends Enum>(List<T> values, Object? name) =>
    name is String ? values.asNameMap()[name] : null;

Uint8List _json(Map<Object?, Object?> part) => utf8.encode(jsonEncode(part));

/// The picture under [key]: null when the file says nothing about it.
Future<_Said<_Part>?> _picture(
  Map<Object?, Object?> data,
  String key,
  int side,
) async {
  if (!data.containsKey(key)) return null;
  final part = _part(data[key]);
  if (part == null) return (value: null);
  return (
    value: (
      name: part.name,
      source: part.source,
      checked: await squarePicture(part.source, side: side),
    ),
  );
}

_Said<_Part>? _sound(Map<Object?, Object?> data, String key) {
  if (!data.containsKey(key)) return null;
  final part = _part(data[key]);
  if (part == null) return (value: null);
  if (part.source.length > maxSoundBytes) {
    throw const ImportError(ImportProblem.tooBig);
  }
  if (!looksLikeSound(part.source)) {
    throw const ImportError(ImportProblem.notASound);
  }
  return (value: (name: part.name, source: part.source, checked: part.source));
}

({String name, Uint8List source})? _part(Object? part) {
  if (part is! Map) return null; // null, or one of the app's own by name
  final name = part['name'];
  final file = part['file'];
  if (name is! String || file is! String) {
    throw const ImportError(ImportProblem.notALook);
  }
  try {
    return (name: importName(name, 'Find Me'), source: base64Decode(file));
  } on FormatException {
    throw const ImportError(ImportProblem.notALook);
  }
}
