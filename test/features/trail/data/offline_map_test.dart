import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:findme/features/trail/presentation/offline_map_setting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves [file]'s bytes, honouring `Range: bytes=N-` with a 206 unless [ignoreRange].
class _FileServer implements HttpClientAdapter {
  _FileServer(this.file, {this.ignoreRange = false});

  final Uint8List file;
  final bool ignoreRange;
  final ranges = <String?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final range = options.headers['range'] as String?;
    ranges.add(range);
    final from = ignoreRange || range == null
        ? 0
        : int.parse(range.substring(6, range.length - 1));
    return ResponseBody.fromBytes(file.sublist(from), from > 0 ? 206 : 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory tmp;
  late Directory maps;
  final bytes = Uint8List.fromList(List.generate(1000, (i) => i % 251));
  const release = (file: 'vietnam-20261221.pmtiles', bytes: 1000);
  const base = 'https://maps.test';

  OfflineMapStore store(_FileServer server) =>
      OfflineMapStore(() async => maps, dio: Dio()..httpClientAdapter = server);

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('offline_map');
    maps = Directory('${tmp.path}/maps');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('latest.json: the file and its size', () {
    expect(
      mapReleaseFromLatest(const {
        'file': 'vietnam-20261221.pmtiles',
        'bytes': 285578526,
      }),
      (file: 'vietnam-20261221.pmtiles', bytes: 285578526),
    );
    expect(mapReleaseFromLatest(const {'file': 'vietnam-20261221.pmtiles'}), (
      file: 'vietnam-20261221.pmtiles',
      bytes: 0,
    ));
    expect(mapReleaseFromLatest(const {'file': 'x.pmtiles'}), isNull);
  });

  test('downloads the whole file and finds it as the saved map', () async {
    final s = store(_FileServer(bytes));
    expect(await s.saved(), isNull);
    final progress = <int>[];
    final file = await s.download(
      base,
      release,
      onProgress: (got, _) => progress.add(got),
    );
    expect(file.readAsBytesSync(), bytes);
    expect(progress.last, 1000);
    expect(
      (await s.saved())?.absolute.uri,
      file.absolute.uri,
    ); // Windows lists paths with \
    expect(File('${file.path}.part').existsSync(), isFalse);
  });

  test('a stopped download asks only for the rest', () async {
    maps.createSync(recursive: true);
    File('${maps.path}/${release.file}.part')
        .writeAsBytesSync(bytes.sublist(0, 400));
    final server = _FileServer(bytes);
    final file = await store(server).download(base, release);
    expect(server.ranges, ['bytes=400-']);
    expect(file.readAsBytesSync(), bytes);
  });

  test('a server that ignores the range sends it all again', () async {
    maps.createSync(recursive: true);
    File('${maps.path}/${release.file}.part')
        .writeAsBytesSync(bytes.sublist(0, 400));
    final file = await store(_FileServer(bytes, ignoreRange: true))
        .download(base, release);
    expect(file.readAsBytesSync(), bytes);
  });

  test('a short file is never used as the map', () async {
    final s = store(_FileServer(bytes.sublist(0, 600)));
    await expectLater(s.download(base, release), throwsStateError);
    expect(await s.saved(), isNull);
  });

  test('a new map replaces the old one, and delete removes it', () async {
    maps.createSync(recursive: true);
    File('${maps.path}/vietnam-20261101.pmtiles').writeAsBytesSync([1, 2]);
    final s = store(_FileServer(bytes));
    await s.download(base, release);
    expect(maps.listSync().map((f) => f.uri.pathSegments.last), [release.file]);
    await s.delete();
    expect(await s.saved(), isNull);
  });

  test('the date and size the sheet shows', () {
    expect(mapDate('vietnam-20261221.pmtiles'), '21/12/2026');
    expect(megabytes(285578526), '286 MB');
    expect(megabytes(0), '…');
  });
}
