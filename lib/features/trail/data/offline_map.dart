import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// The Vietnam map saved on this phone, so the map draws with no signal: `<app support>/maps/vietnam-<date>.pmtiles`,
/// fetched whole from `<mapUrl>/<file>`. MapLibre opens it as `pmtiles://file://<path>` (vector_map.dart).
///
/// A download writes `<file>.part` and renames it once it has every byte, so a half file is never used. A stopped
/// download keeps its `.part` and the next one asks only for the rest (an HTTP Range request; R2 answers 206).
class OfflineMapStore {
  OfflineMapStore(this._dir, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  final Future<Directory> Function() _dir;
  final Dio _dio;

  /// The saved map file, or null. With more than one (should not happen), the newest.
  Future<File?> saved() async {
    final dir = await _dir();
    if (!dir.existsSync()) return null;
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => mapFileName.hasMatch(_name(f)))
            .toList()
          ..sort((a, b) => _name(b).compareTo(_name(a)));
    return files.isEmpty ? null : files.first;
  }

  /// Fetches [release] from [base] into the maps folder, then removes every other map. [onProgress] gets the bytes
  /// on disk and the total. Throws on a network error, on [cancel], or when the file is not `release.bytes` long.
  Future<File> download(
    String base,
    MapRelease release, {
    void Function(int got, int total)? onProgress,
    CancelToken? cancel,
  }) async {
    final dir = await _dir();
    await dir.create(recursive: true);
    final done = File('${dir.path}/${release.file}');
    final part = File('${done.path}.part');
    var have = part.existsSync() ? part.lengthSync() : 0;
    if (release.bytes > 0 && have > release.bytes) {
      part.deleteSync();
      have = 0;
    }
    if (release.bytes == 0 || have < release.bytes) {
      final res = await _dio.get<ResponseBody>(
        '$base/${release.file}',
        cancelToken: cancel,
        options: Options(
          responseType: ResponseType.stream,
          headers: {if (have > 0) 'range': 'bytes=$have-'},
        ),
      );
      // 206 = the rest of the file; 200 = the whole file again (the server ignored the Range header).
      final resumed = res.statusCode == 206;
      var got = resumed ? have : 0;
      final sink = part.openWrite(
        mode: resumed ? FileMode.append : FileMode.write,
      );
      try {
        await for (final chunk in res.data!.stream) {
          sink.add(chunk);
          got += chunk.length;
          onProgress?.call(got, release.bytes);
        }
      } finally {
        await sink.close();
      }
    }
    final size = part.lengthSync();
    if (release.bytes > 0 && size != release.bytes) {
      if (size > release.bytes) part.deleteSync();
      throw StateError('map file is $size bytes, not ${release.bytes}');
    }
    part.renameSync(done.path);
    for (final f in dir.listSync().whereType<File>()) {
      if (_name(f) != release.file) f.deleteSync();
    }
    return done;
  }

  /// Removes the saved map and any unfinished download.
  Future<void> delete() async {
    final dir = await _dir();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }

  static String _name(File f) => f.uri.pathSegments.last;
}

final offlineMapStoreProvider = Provider<OfflineMapStore>(
  (ref) => OfflineMapStore(
    () async =>
        Directory('${(await getApplicationSupportDirectory()).path}/maps'),
  ),
);

/// The saved map's path, or null. Refreshed by [OfflineMapController] after a download or a delete.
final savedMapProvider = FutureProvider<String?>((ref) async {
  if (ref.watch(appConfigProvider).map == null) return null;
  return (await ref.watch(offlineMapStoreProvider).saved())?.path;
});

/// What the 👤 sheet shows about the offline map.
class OfflineMapState {
  const OfflineMapState({
    this.saved,
    this.latest,
    this.progress,
    this.failed = false,
  });

  /// The saved file's name (`vietnam-<date>.pmtiles`) and size, or null.
  final MapRelease? saved;

  /// The newest file on the server, or null with no answer.
  final MapRelease? latest;

  /// 0 to 1 while downloading, null otherwise.
  final double? progress;

  /// The last download stopped before the end (no signal, or [OfflineMapController.stop]).
  final bool failed;

  bool get downloading => progress != null;

  /// The server has a newer map than the saved one.
  bool get updatable =>
      saved != null && latest != null && latest!.file != saved!.file;
}

/// Downloads, stops and deletes the offline map. Kept alive, so closing the sheet does not stop a download; closing
/// the app does, and the next download carries on from the `.part` file.
class OfflineMapController extends AsyncNotifier<OfflineMapState> {
  CancelToken? _cancel;

  @override
  Future<OfflineMapState> build() async {
    final base = ref.watch(appConfigProvider).map;
    if (base == null) return const OfflineMapState();
    final store = ref.read(offlineMapStoreProvider);
    final file = await store.saved();
    final latest = await fetchMapRelease(base);
    return OfflineMapState(
      saved: file == null
          ? null
          : (file: OfflineMapStore._name(file), bytes: file.lengthSync()),
      latest: latest,
    );
  }

  Future<void> download() async {
    final base = ref.read(appConfigProvider).map;
    final now = state.value ?? const OfflineMapState();
    if (base == null || now.downloading) return;
    _set(now, progress: 0);
    final release = await fetchMapRelease(base) ?? now.latest;
    if (release == null) {
      _set(now, failed: true);
      return;
    }
    final cancel = _cancel = CancelToken();
    var shown = -1;
    try {
      final file = await ref
          .read(offlineMapStoreProvider)
          .download(
            base,
            release,
            cancel: cancel,
            onProgress: (got, total) {
              if (total <= 0) return;
              final pct = got * 100 ~/ total;
              if (pct == shown) return;
              shown = pct;
              _set(state.value ?? now, latest: release, progress: got / total);
            },
          );
      state = AsyncData(
        OfflineMapState(
          saved: (file: release.file, bytes: file.lengthSync()),
          latest: release,
        ),
      );
      ref.invalidate(savedMapProvider);
    } on Object {
      _set(state.value ?? now, latest: release, failed: true);
    } finally {
      _cancel = null;
    }
  }

  /// Stops the download; the part already fetched stays for the next one.
  void stop() => _cancel?.cancel();

  Future<void> delete() async {
    stop();
    await ref.read(offlineMapStoreProvider).delete();
    state = AsyncData(OfflineMapState(latest: state.value?.latest));
    ref.invalidate(savedMapProvider);
  }

  void _set(
    OfflineMapState from, {
    MapRelease? latest,
    double? progress,
    bool failed = false,
  }) => state = AsyncData(
    OfflineMapState(
      saved: from.saved,
      latest: latest ?? from.latest,
      progress: progress,
      failed: failed,
    ),
  );
}

final offlineMapProvider =
    AsyncNotifierProvider<OfflineMapController, OfflineMapState>(
      OfflineMapController.new,
    );
