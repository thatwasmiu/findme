import 'dart:typed_data';

import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences key: the enum's name, or `file:<id>` for an imported set; absent = the round badges.
const mapPicturesKey = 'findme.mapPictures';
const _file = 'file:';

/// The set of map pictures picked in 👤. It stays on this phone, and like the map style it outlives a sign-out.
class MapPicturesChoice extends AsyncNotifier<PicturesPick> {
  @override
  Future<PicturesPick> build() async {
    try {
      final saved =
          (await SharedPreferences.getInstance()).getString(mapPicturesKey) ??
          '';
      if (saved.startsWith(_file)) {
        return (set: MapPictures.badges, file: saved.substring(_file.length));
      }
      // Nothing saved, or a newer app's set: the badges.
      final set = MapPictures.values.asNameMap()[saved];
      return set == null ? plainPictures : (set: set, file: null);
    } on Object {
      return plainPictures; // unreadable
    }
  }

  Future<void> pick(MapPictures set) => _pick((set: set, file: null), set.name);

  /// An imported set, by its id.
  Future<void> pickFile(String id) =>
      _pick((set: MapPictures.badges, file: id), '$_file$id');

  Future<void> _pick(PicturesPick pick, String saved) async {
    state = AsyncData(pick);
    try {
      await (await SharedPreferences.getInstance()).setString(
        mapPicturesKey,
        saved,
      );
    } on Object {
      // not saved: shown until the app closes
    }
  }

  /// Reads, checks and saves a set's file, then picks it. Throws [PictureSetError].
  Future<void> import(Uint8List bytes) async {
    final set = await parsePictureSet(bytes);
    await ref.read(pictureSetStoreProvider).install(set);
    ref.invalidate(savedPictureSetsProvider);
    await pickFile(set.id);
  }

  /// Removes an imported set; the map goes back to the badges if it was the picked one.
  Future<void> delete(String id) async {
    if (state.value?.file == id) await pick(MapPictures.badges);
    await ref.read(pictureSetStoreProvider).delete(id);
    ref.invalidate(savedPictureSetsProvider);
  }
}

final mapPicturesProvider =
    AsyncNotifierProvider<MapPicturesChoice, PicturesPick>(
      MapPicturesChoice.new,
    );
