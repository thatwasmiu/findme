import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// What people import in 👤 beside map styles and map pictures, which have stores of their own. The names are folders on
/// the phone: never rename one.
enum ImportKind { characters, markers, prints, colours, sounds }

/// The largest file read for a picture, a sound or a set of colours.
const int maxImportBytes = 12 * 1024 * 1024;

/// Why a file was refused, for the picker's message.
enum ImportProblem {
  tooBig,
  notAPicture,
  hugePicture,
  emptyPicture,
  notColours,
  hardToRead,
  notASound,
  notALook,
}

class ImportError implements Exception {
  const ImportError(this.problem, [this.detail]);
  final ImportProblem problem;

  /// What exactly, where the message can say so.
  final Object? detail;

  @override
  String toString() => 'ImportError(${problem.name})';
}

/// Imported files on this phone, and nowhere else: `<root>/<kind>/<id>/` holds the checked file and, written last,
/// `meta.json` with its name.
class ImportStore {
  ImportStore(this._root);

  final Future<Directory> Function() _root;

  Future<Directory> _dir(ImportKind kind, String id) async =>
      Directory('${(await _root()).path}/${kind.name}/$id');

  /// The file itself, whether it is there or not.
  Future<String> path(ImportKind kind, String id) async =>
      '${(await _dir(kind, id)).path}/file';

  /// A file beside the kinds' folders, for what runs without Dart (sounds.dart).
  Future<String> livePath(String name) async {
    final root = await (await _root()).create(recursive: true);
    return '${root.path}/$name';
  }

  /// The saved file, or null when it's gone (a phone restored from a backup keeps the pick, not the file).
  Future<Imported?> find(ImportKind kind, String? id) async {
    if (id == null || !_id.hasMatch(id)) return null;
    final file = File(await path(kind, id));
    return file.existsSync() ? (id: id, path: file.path) : null;
  }

  /// Saves [checked] under an id made from [source], the file as it was picked: importing it twice keeps one copy.
  Future<Imported> install(
    ImportKind kind,
    String name, {
    required Uint8List source,
    required Uint8List checked,
  }) async {
    final id = packId(source);
    final dir = await _dir(kind, id);
    if (dir.existsSync()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    await File('${dir.path}/file').writeAsBytes(checked, flush: true);
    await File('${dir.path}/meta.json')
        .writeAsString(jsonEncode({'name': name}), flush: true);
    return (id: id, path: '${dir.path}/file');
  }

  /// The saved ones, by name.
  Future<List<SavedStyle>> list(ImportKind kind) async {
    final root = Directory('${(await _root()).path}/${kind.name}');
    if (!root.existsSync()) return const [];
    final out = <SavedStyle>[];
    for (final d in root.listSync().whereType<Directory>()) {
      try {
        final meta = jsonDecode(File('${d.path}/meta.json').readAsStringSync());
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

  Future<String?> name(ImportKind kind, String id) async =>
      (await list(kind)).where((x) => x.id == id).firstOrNull?.name;

  Future<void> delete(ImportKind kind, String id) async {
    final dir = await _dir(kind, id);
    if (dir.existsSync()) await dir.delete(recursive: true);
  }

  static final _id = RegExp(r'^[0-9a-f]{16}$');
}

/// Shared with the home screen widget and the start of the app, which run without the providers.
final appImports = ImportStore(
  () async =>
      Directory('${(await getApplicationSupportDirectory()).path}/looks'),
);

final importStoreProvider = Provider<ImportStore>((_) => appImports);

/// What is saved of one kind, for its picker.
// ignore: specify_nonobvious_property_types, the family's type isn't exported
final savedImportsProvider =
    FutureProvider.family<List<SavedStyle>, ImportKind>(
      (ref, kind) => ref.watch(importStoreProvider).list(kind),
    );

/// Where an imported file is, for its tile; null when it's gone.
// ignore: specify_nonobvious_property_types, the family's type isn't exported
final importPathProvider = FutureProvider.autoDispose
    .family<String?, (ImportKind, String)>(
      (ref, x) async =>
          (await ref.watch(importStoreProvider).find(x.$1, x.$2))?.path,
    );

/// A file's name as the picker shows it: no ending, no line breaks, at most 40 letters.
String importName(String fileName, String otherwise) {
  final base = fileName
      .replaceFirst(RegExp(r'\.[A-Za-z0-9]{1,5}$'), '')
      .replaceAll(RegExp(r'[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]'), ' ')
      .trim();
  return packName(base.isEmpty ? otherwise : base);
}
