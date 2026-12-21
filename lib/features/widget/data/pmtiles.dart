import 'dart:io';
import 'dart:typed_data';

/// Bytes at an offset of a PMTiles archive: a file on the phone or an HTTP Range request.
abstract interface class ByteSource {
  Future<Uint8List> read(int offset, int length);
}

/// The archive saved on the phone (offline_map.dart).
class FileSource implements ByteSource {
  FileSource(this.file);

  final File file;

  @override
  Future<Uint8List> read(int offset, int length) async {
    final raf = await file.open();
    try {
      await raf.setPosition(offset);
      return await raf.read(length);
    } finally {
      await raf.close();
    }
  }
}

/// The archive on R2, read part by part.
class HttpSource implements ByteSource {
  HttpSource(this.url);

  final Uri url;

  @override
  Future<Uint8List> read(int offset, int length) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(url);
      req.headers.set(
        HttpHeaders.rangeHeader,
        'bytes=$offset-${offset + length - 1}',
      );
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode != HttpStatus.partialContent) {
        await res.drain<void>();
        throw HttpException('range ${res.statusCode}', uri: url);
      }
      final out = BytesBuilder(copy: false);
      await res.forEach(out.add);
      return out.takeBytes();
    } finally {
      client.close();
    }
  }
}

/// A PMTiles v3 reader: just enough to fetch one tile by z/x/y (https://github.com/protomaps/PMTiles/blob/main/spec/v3/spec.md).
/// Directories are kept in memory once read.
class PmTiles {
  PmTiles(this.source);

  final ByteSource source;
  _Header? _header;
  final _dirs = <int, List<_Entry>>{};

  /// The tile's bytes, gunzipped (an MVT for a vector archive), or null when the archive has none there.
  Future<Uint8List?> tile(int z, int x, int y) async {
    final h = _header ??= _Header(await source.read(0, 127));
    if (z < h.minZoom || z > h.maxZoom) return null;
    final id = zxyToTileId(z, x, y);
    var dirOffset = h.rootOffset;
    var dirLength = h.rootLength;
    for (var depth = 0; depth < 4; depth++) {
      final entries = await _dir(dirOffset, dirLength, h);
      final e = _find(entries, id);
      if (e == null) return null;
      if (e.runLength > 0) {
        final bytes = await source.read(h.dataOffset + e.offset, e.length);
        return _inflate(bytes, h.tileCompression);
      }
      dirOffset = h.leafOffset + e.offset;
      dirLength = e.length;
    }
    return null;
  }

  Future<List<_Entry>> _dir(int offset, int length, _Header h) async {
    final cached = _dirs[offset];
    if (cached != null) return cached;
    final raw = _inflate(
      await source.read(offset, length),
      h.internalCompression,
    );
    return _dirs[offset] = _decodeDir(raw);
  }
}

/// The tile id: the tiles of every lower zoom, then the tile's place on a Hilbert curve.
int zxyToTileId(int z, int x, int y) {
  var acc = 0;
  for (var i = 0; i < z; i++) {
    acc += 1 << (2 * i);
  }
  var tx = x;
  var ty = y;
  var d = 0;
  for (var s = (1 << z) ~/ 2; s > 0; s ~/= 2) {
    final rx = (tx & s) > 0 ? 1 : 0;
    final ry = (ty & s) > 0 ? 1 : 0;
    d += s * s * ((3 * rx) ^ ry);
    if (ry == 0) {
      if (rx == 1) {
        tx = s - 1 - tx;
        ty = s - 1 - ty;
      }
      final t = tx;
      tx = ty;
      ty = t;
    }
  }
  return acc + d;
}

class _Header {
  _Header(Uint8List b) {
    if (b.length < 127 ||
        String.fromCharCodes(b.sublist(0, 7)) != 'PMTiles' ||
        b[7] != 3) {
      throw const FormatException('not a PMTiles v3 archive');
    }
    final v = ByteData.sublistView(b);
    int u64(int at) => v.getUint64(at, Endian.little);
    rootOffset = u64(8);
    rootLength = u64(16);
    leafOffset = u64(40);
    dataOffset = u64(56);
    internalCompression = b[97];
    tileCompression = b[98];
    minZoom = b[100];
    maxZoom = b[101];
  }

  late final int rootOffset;
  late final int rootLength;
  late final int leafOffset;
  late final int dataOffset;
  late final int internalCompression;
  late final int tileCompression;
  late final int minZoom;
  late final int maxZoom;
}

class _Entry {
  _Entry(this.tileId, this.runLength, this.length, this.offset);

  final int tileId;
  final int runLength;
  final int length;
  final int offset;
}

/// 1 = none, 2 = gzip (the only two Protomaps builds use).
Uint8List _inflate(Uint8List bytes, int compression) => switch (compression) {
  0 || 1 => bytes,
  2 => Uint8List.fromList(gzip.decode(bytes)),
  _ => throw FormatException('compression $compression'),
};

List<_Entry> _decodeDir(Uint8List b) {
  var at = 0;
  int varint() {
    var result = 0;
    var shift = 0;
    while (true) {
      final byte = b[at++];
      result += (byte & 0x7f) * (1 << shift);
      if (byte < 0x80) return result;
      shift += 7;
    }
  }

  final n = varint();
  final ids = List<int>.filled(n, 0);
  var last = 0;
  for (var i = 0; i < n; i++) {
    last += varint();
    ids[i] = last;
  }
  final runs = [for (var i = 0; i < n; i++) varint()];
  final lengths = [for (var i = 0; i < n; i++) varint()];
  final offsets = List<int>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    final v = varint();
    offsets[i] = v == 0 && i > 0 ? offsets[i - 1] + lengths[i - 1] : v - 1;
  }
  return [
    for (var i = 0; i < n; i++) _Entry(ids[i], runs[i], lengths[i], offsets[i]),
  ];
}

/// The entry holding [id]: a tile run that covers it, or the leaf directory where it would be.
_Entry? _find(List<_Entry> entries, int id) {
  var lo = 0;
  var hi = entries.length - 1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final c = entries[mid].tileId;
    if (c < id) {
      lo = mid + 1;
    } else if (c > id) {
      hi = mid - 1;
    } else {
      return entries[mid];
    }
  }
  if (hi < 0) return null;
  final e = entries[hi];
  if (e.runLength == 0) return e; // a leaf directory starting before id
  return id - e.tileId < e.runLength ? e : null;
}
