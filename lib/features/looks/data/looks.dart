import 'dart:async';
import 'dart:typed_data';

import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/own_picture.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences keys: the enum's name; absent = Furr, plain, paw prints.
const characterKey = 'findme.character';
const furrOutfitKey = 'findme.furrOutfit';
const trailStyleKey = 'findme.trailStyle';

/// An imported picture's id; absent = the app's own.
const ownCharacterKey = 'findme.ownCharacter';
const ownPrintKey = 'findme.ownPrint';
String markerKey(MarkerSpot spot) => 'findme.marker.${spot.name}';

/// The looks saved on this phone; the app's own for anything missing or unknown (an older app after a newer one), or
/// whose file is gone. [fresh]: read them from the phone again, for the home screen widget, which can be drawn by a part
/// of the app that started before the last pick. Files are looked for only where something imported is picked.
Future<Looks> savedLooks({bool fresh = false, ImportStore? store}) async {
  try {
    final p = await SharedPreferences.getInstance();
    if (fresh) await p.reload();
    final files = store ?? appImports;
    final markers = <MarkerSpot, Imported>{};
    for (final spot in MarkerSpot.values) {
      final own = await files.find(
        ImportKind.markers,
        p.getString(markerKey(spot)),
      );
      if (own != null) markers[spot] = own;
    }
    return Looks(
      character:
          Character.values.asNameMap()[p.getString(characterKey)] ??
          plainLooks.character,
      ownCharacter: await files.find(
        ImportKind.characters,
        p.getString(ownCharacterKey),
      ),
      outfit:
          FurrOutfit.values.asNameMap()[p.getString(furrOutfitKey)] ??
          plainLooks.outfit,
      trail:
          TrailStyle.values.asNameMap()[p.getString(trailStyleKey)] ??
          plainLooks.trail,
      ownPrint: await files.find(ImportKind.prints, p.getString(ownPrintKey)),
      markers: markers,
    );
  } on Object {
    return plainLooks; // unreadable
  }
}

/// Who stands on the map, the trail's style and the markers, picked in 👤. They stay on this phone (nothing is sent,
/// nobody else sees them) and, like the map style, they outlive a sign-out.
class LooksController extends Notifier<Looks> {
  bool _picked = false;

  @override
  Looks build() {
    unawaited(_load());
    return plainLooks;
  }

  ImportStore get _files => ref.read(importStoreProvider);

  /// `main` has already opened the settings for the language, so this lands before the first frame (an imported
  /// picture's file is looked for first).
  Future<void> _load() async {
    final saved = await savedLooks(store: _files);
    if (ref.mounted && !_picked) state = saved;
  }

  /// One of the app's characters.
  Future<void> play(Character character) =>
      _set(state.copyWith(character: character, ownCharacter: () => null));

  Future<void> wear(FurrOutfit outfit) => _set(state.copyWith(outfit: outfit));

  /// One of the app's trail styles.
  Future<void> draw(TrailStyle trail) =>
      _set(state.copyWith(trail: trail, ownPrint: () => null));

  /// The app's own marker again.
  Future<void> unmark(MarkerSpot spot) =>
      _set(state.copyWith(markers: {...state.markers}..remove(spot)));

  /// An imported picture, by its id. [spot]: which marker, for [ImportKind.markers].
  Future<void> pickOwn(ImportKind kind, String id, {MarkerSpot? spot}) async {
    final own = await _files.find(kind, id);
    if (own == null) return;
    await _set(switch (kind) {
      ImportKind.characters => state.copyWith(ownCharacter: () => own),
      ImportKind.prints => state.copyWith(ownPrint: () => own),
      ImportKind.markers => state.copyWith(
        markers: {...state.markers, spot!: own},
      ),
      _ => state,
    });
  }

  /// Checks and redraws a picture file and saves it; answers its id. Throws [ImportError].
  Future<String> add(ImportKind kind, String name, Uint8List bytes) async {
    final png = await squarePicture(
      bytes,
      side: switch (kind) {
        ImportKind.characters => characterSide,
        ImportKind.prints => printSide,
        _ => markerSide,
      },
    );
    final own = await _files.install(kind, name, source: bytes, checked: png);
    ref.invalidate(savedImportsProvider(kind));
    return own.id;
  }

  /// Removes an imported picture; what showed it goes back to the app's own.
  Future<void> delete(ImportKind kind, String id) async {
    final now = state;
    final next = now.copyWith(
      ownCharacter: () => now.ownCharacter?.id == id ? null : now.ownCharacter,
      ownPrint: () => now.ownPrint?.id == id ? null : now.ownPrint,
      markers: {
        for (final m in now.markers.entries)
          if (m.value.id != id) m.key: m.value,
      },
    );
    if (next != now) await _set(next);
    await _files.delete(kind, id);
    ref.invalidate(savedImportsProvider(kind));
  }

  /// All of [looks] at once: a look file's, or [plainLooks].
  Future<void> use(Looks looks) => _set(looks);

  Future<void> _set(Looks looks) async {
    final widget = ref.read(trailWidgetProvider);
    final old = state;
    _picked = true;
    state = looks;
    try {
      final p = await SharedPreferences.getInstance();
      Future<void> save(String key, String? value) async {
        if (value != null) {
          await p.setString(key, value);
        } else if (p.containsKey(key)) {
          await p.remove(key);
        }
      }

      await save(characterKey, looks.character.name);
      await save(ownCharacterKey, looks.ownCharacter?.id);
      await save(furrOutfitKey, looks.outfit.name);
      await save(trailStyleKey, looks.trail.name);
      await save(ownPrintKey, looks.ownPrint?.id);
      for (final spot in MarkerSpot.values) {
        await save(markerKey(spot), looks.markers[spot]?.id);
      }
    } on Object {
      return; // not saved: shown until the app closes
    }
    // The widget shows who is on the map and the trail, no markers.
    if (looks.copyWith(markers: const {}) != old.copyWith(markers: const {})) {
      await widget.refresh();
    }
  }
}

final looksProvider = NotifierProvider<LooksController, Looks>(
  LooksController.new,
);
