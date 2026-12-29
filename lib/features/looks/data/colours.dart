import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:findme/core/theme/colours.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's colours from a file (👤 Màu ứng dụng). A small JSON file, easy to write by hand:
///
/// ```json
/// {
///   "findmeColours": 1,
///   "name": "Rừng thông",
///   "colours": { "panel": "#1f4d3a", "gold": "#f2a65a" }
/// }
/// ```
///
/// `panel` (behind most words) and `gold` (the buttons that act) are needed, the rest is worked out from them:
/// [AppColours.names] has the other names. A set whose words can't be read is refused, here and again each time the app
/// starts, so no file can leave the app unreadable.

/// SharedPreferences key: the picked set's id; absent = navy and gold.
const coloursKey = 'findme.colours';

/// A set that passed the checks.
typedef ColourSet = ({String name, AppColours colours});

/// Reads and checks a colour file. Throws [ImportError].
ColourSet parseColours(Uint8List bytes) {
  if (bytes.length > 64 * 1024) {
    throw const ImportError(ImportProblem.notColours);
  }
  final Object? data;
  try {
    data = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const ImportError(ImportProblem.notColours);
  }
  if (data is! Map || data['findmeColours'] != 1) {
    throw const ImportError(ImportProblem.notColours);
  }
  return readColours(data);
}

/// The set in [data], a colour file's or a look file's part.
ColourSet readColours(Map<Object?, Object?> data) {
  final name = data['name'];
  final given = data['colours'];
  if (name is! String || name.trim().isEmpty || given is! Map) {
    throw const ImportError(ImportProblem.notColours);
  }
  final colours = <String, Color>{};
  for (final MapEntry(:key, :value) in given.entries) {
    if (!AppColours.names.contains(key)) continue; // a newer app's
    final colour = hexColour(value);
    if (colour == null) throw const ImportError(ImportProblem.notColours);
    colours[key as String] = colour;
  }
  if (!colours.containsKey('panel') || !colours.containsKey('gold')) {
    throw const ImportError(ImportProblem.notColours);
  }
  final set = AppColours.from(colours);
  final bad = set.unreadable();
  if (bad.isNotEmpty) {
    throw ImportError(ImportProblem.hardToRead, bad.first);
  }
  return (name: packName(name), colours: set);
}

/// The colours picked on this phone, or navy and gold. [store]: tests bring their own.
Future<({String? id, AppColours colours})> savedColours({
  ImportStore? store,
}) async {
  const plain = (id: null, colours: AppColours.navy);
  try {
    final id = (await SharedPreferences.getInstance()).getString(coloursKey);
    if (id == null) return plain; // most phones: nothing else is read
    final own = await (store ?? appImports).find(ImportKind.colours, id);
    if (own == null) return plain;
    final set = parseColours(await File(own.path).readAsBytes());
    return (id: id, colours: set.colours);
  } on Object {
    return plain; // unreadable, in either sense
  }
}

/// Before `runApp`, so the first frame already has them.
Future<void> loadColours() async {
  final saved = await savedColours();
  _picked = saved.id;
  Palette.now = saved.colours;
}

String? _picked;

/// The picked colour file's id, null = the app's own. FindMeApp listens and draws the whole app again.
class ColoursChoice extends Notifier<String?> {
  @override
  String? build() => _picked;

  Future<void> pick(String? id) async {
    var colours = AppColours.navy;
    if (id != null) {
      final own = await ref
          .read(importStoreProvider)
          .find(ImportKind.colours, id);
      if (own == null) return;
      colours = parseColours(await File(own.path).readAsBytes()).colours;
    }
    _picked = id;
    Palette.now = colours;
    state = id;
    try {
      final p = await SharedPreferences.getInstance();
      if (id == null) {
        await p.remove(coloursKey);
      } else {
        await p.setString(coloursKey, id);
      }
    } on Object {
      // not saved: shown until the app closes
    }
  }

  /// Reads, checks and saves a colour file, then picks it. Throws [ImportError].
  Future<void> import(Uint8List bytes) async {
    final set = parseColours(bytes);
    final own = await ref
        .read(importStoreProvider)
        .install(ImportKind.colours, set.name, source: bytes, checked: bytes);
    ref.invalidate(savedImportsProvider(ImportKind.colours));
    await pick(own.id);
  }

  Future<void> delete(String id) async {
    if (state == id) await pick(null);
    await ref.read(importStoreProvider).delete(ImportKind.colours, id);
    ref.invalidate(savedImportsProvider(ImportKind.colours));
  }
}

final coloursProvider = NotifierProvider<ColoursChoice, String?>(
  ColoursChoice.new,
);

/// An imported set's colours, for its tile in the picker.
// ignore: specify_nonobvious_property_types, the family's type isn't exported
final colourSetProvider = FutureProvider.autoDispose
    .family<AppColours?, String>((ref, id) async {
      final own = await ref
          .watch(importStoreProvider)
          .find(ImportKind.colours, id);
      if (own == null) return null;
      try {
        return parseColours(await File(own.path).readAsBytes()).colours;
      } on Object {
        return null;
      }
    });
