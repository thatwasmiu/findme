import 'dart:convert';
import 'dart:io';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/domain/pending_photo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Photos waiting to go up: the files themselves, and `queue.json` saying what each one is for. In a folder of the app
/// that the system never clears (the camera leaves its photo in the cache, which it may), left out of phone backups.
class UploadStore {
  UploadStore(this._dir);

  final Directory _dir;

  File get _queue => File('${_dir.path}/queue.json');

  /// Every operation waits for the one before it.
  Future<void> _last = Future.value();

  Future<T> _serial<T>(Future<T> Function() op) {
    final run = _last.then((_) => op());
    _last = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  /// [who]'s photos, oldest first.
  Future<List<PendingPhoto>> read(String who) => _serial(
    () async => [
      for (final p in await _all())
        if (p.who == who) p,
    ],
  );

  /// Takes the camera's file and writes its entry. Throws when the phone cannot keep it (no space).
  Future<PendingPhoto> add(
    PinFile file,
    PendingPhoto Function(String path) make,
  ) => _serial(() async {
    final id = make('').id;
    final ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : 'jpg';
    final kept = make('${_dir.path}/$id.$ext');
    final from = File(file.path);
    // Moved, not copied, when both folders are on the same disk.
    try {
      await from.rename(kept.path);
    } on FileSystemException {
      await from.copy(kept.path);
    }
    await _write([...await _all(), kept]);
    return kept;
  });

  /// The entry as it is now; one thrown away meanwhile stays away.
  Future<void> update(PendingPhoto photo) => _serial(() async {
    await _write([
      for (final p in await _all())
        if (p.id == photo.id) photo else p,
    ]);
  });

  /// The entry first: a crash in between leaves a stray file, never an entry without its photo.
  Future<void> remove(PendingPhoto photo) => _serial(() async {
    await _write([
      for (final p in await _all())
        if (p.id != photo.id) p,
    ]);
    await _delete(File(photo.path));
  });

  /// The account is gone: so are its photos.
  Future<void> forget(String who) => _serial(() async {
    final all = await _all();
    await _write([
      for (final p in all)
        if (p.who != who) p,
    ]);
    for (final p in all) {
      if (p.who == who) await _delete(File(p.path));
    }
  });

  Future<List<PendingPhoto>> _all() async {
    if (!_queue.existsSync()) return const [];
    try {
      return [
        for (final j
            in jsonDecode(await _queue.readAsString()) as List<dynamic>)
          PendingPhoto.fromJson(j as Map<String, dynamic>, _dir.path),
      ];
    } on FormatException catch (e, st) {
      reportQuiet('uploads: the list was not readable', e, st);
      return const [];
    }
  }

  /// Written beside it, then renamed over it: a crash leaves the old list or the new one, never half of one.
  Future<void> _write(List<PendingPhoto> photos) async {
    final tmp = File('${_queue.path}.tmp');
    await tmp.writeAsString(
      jsonEncode([for (final p in photos) p.toJson()]),
      flush: true,
    );
    await tmp.rename(_queue.path);
  }

  static Future<void> _delete(File f) async {
    try {
      await f.delete();
    } on FileSystemException {
      // already gone
    }
  }
}

final uploadStoreProvider = FutureProvider<UploadStore>((_) async {
  final dir = Directory(
    '${(await getApplicationSupportDirectory()).path}/uploads',
  );
  await dir.create(recursive: true);
  return UploadStore(dir);
});
