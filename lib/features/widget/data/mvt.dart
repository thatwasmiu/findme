import 'dart:convert';
import 'dart:typed_data';

/// A Mapbox Vector Tile, decoded by hand: layers of features with their kind tags and their geometry in tile units
/// (0 to [MvtLayer.extent]). Only what the widget draws is kept: the string tags and the shapes.
class MvtLayer {
  MvtLayer(this.name, this.extent, this.features);

  final String name;
  final int extent;
  final List<MvtFeature> features;
}

/// 1 = point, 2 = line, 3 = polygon.
class MvtFeature {
  MvtFeature(this.type, this.tags, this.rings);

  final int type;
  final Map<String, Object> tags;

  /// Lines, or polygon rings (outer and holes, in drawing order); each a list of x, y pairs.
  final List<List<double>> rings;
}

Map<String, MvtLayer> decodeMvt(Uint8List bytes) {
  final layers = <String, MvtLayer>{};
  final r = _Reader(bytes);
  while (!r.done) {
    final (field, wire) = r.key();
    if (field == 3 && wire == 2) {
      final layer = _layer(r.sub());
      layers[layer.name] = layer;
    } else {
      r.skip(wire);
    }
  }
  return layers;
}

MvtLayer _layer(_Reader r) {
  var name = '';
  var extent = 4096;
  final keys = <String>[];
  final values = <Object>[];
  final raw = <_Reader>[];
  while (!r.done) {
    final (field, wire) = r.key();
    switch ((field, wire)) {
      case (1, 2):
        name = r.string();
      case (2, 2):
        raw.add(r.sub());
      case (3, 2):
        keys.add(r.string());
      case (4, 2):
        values.add(_value(r.sub()));
      case (5, 0):
        extent = r.varint();
      default:
        r.skip(wire);
    }
  }
  return MvtLayer(name, extent, [
    for (final f in raw) _feature(f, keys, values),
  ]);
}

Object _value(_Reader r) {
  Object v = '';
  while (!r.done) {
    final (field, wire) = r.key();
    switch ((field, wire)) {
      case (1, 2):
        v = r.string();
      case (2, 5):
        v = r.f32();
      case (3, 1):
        v = r.f64();
      case (4, 0) || (5, 0):
        v = r.varint();
      case (6, 0):
        v = _zigzag(r.varint());
      case (7, 0):
        v = r.varint() != 0;
      default:
        r.skip(wire);
    }
  }
  return v;
}

MvtFeature _feature(_Reader r, List<String> keys, List<Object> values) {
  var type = 0;
  var tags = const <int>[];
  var geometry = const <int>[];
  while (!r.done) {
    final (field, wire) = r.key();
    switch ((field, wire)) {
      case (2, 2):
        tags = r.packed();
      case (3, 0):
        type = r.varint();
      case (4, 2):
        geometry = r.packed();
      default:
        r.skip(wire);
    }
  }
  final map = <String, Object>{
    for (var i = 0; i + 1 < tags.length; i += 2)
      if (tags[i] < keys.length && tags[i + 1] < values.length)
        keys[tags[i]]: values[tags[i + 1]],
  };
  return MvtFeature(type, map, _rings(geometry));
}

/// MoveTo (1), LineTo (2), ClosePath (7), each followed by zigzag deltas.
List<List<double>> _rings(List<int> g) {
  final rings = <List<double>>[];
  var ring = <double>[];
  var x = 0;
  var y = 0;
  var i = 0;
  while (i < g.length) {
    final cmd = g[i] & 7;
    final count = g[i] >> 3;
    i++;
    if (cmd == 7) {
      if (ring.length >= 2) ring.addAll([ring[0], ring[1]]);
      continue;
    }
    for (var n = 0; n < count && i + 1 < g.length; n++) {
      x += _zigzag(g[i++]);
      y += _zigzag(g[i++]);
      if (cmd == 1) {
        if (ring.isNotEmpty) rings.add(ring);
        ring = [];
      }
      ring.addAll([x.toDouble(), y.toDouble()]);
    }
  }
  if (ring.isNotEmpty) rings.add(ring);
  return rings;
}

int _zigzag(int n) => (n >> 1) ^ -(n & 1);

class _Reader {
  _Reader(this.b, [this.at = 0, int? end]) : end = end ?? b.length;

  final Uint8List b;
  int at;
  final int end;

  bool get done => at >= end;

  (int, int) key() {
    final k = varint();
    return (k >> 3, k & 7);
  }

  int varint() {
    var result = 0;
    var shift = 0;
    while (true) {
      final byte = b[at++];
      result |= (byte & 0x7f) << shift;
      if (byte < 0x80) return result;
      shift += 7;
    }
  }

  _Reader sub() {
    final len = varint();
    final r = _Reader(b, at, at + len);
    at += len;
    return r;
  }

  String string() {
    final len = varint();
    final s = utf8.decode(b.sublist(at, at + len), allowMalformed: true);
    at += len;
    return s;
  }

  double f32() {
    final v = ByteData.sublistView(b, at, at + 4).getFloat32(0, Endian.little);
    at += 4;
    return v;
  }

  double f64() {
    final v = ByteData.sublistView(b, at, at + 8).getFloat64(0, Endian.little);
    at += 8;
    return v;
  }

  List<int> packed() {
    final r = sub();
    final out = <int>[];
    while (!r.done) {
      out.add(r.varint());
    }
    return out;
  }

  void skip(int wire) {
    switch (wire) {
      case 0:
        varint();
      case 1:
        at += 8;
      case 2:
        at += varint();
      case 5:
        at += 4;
      default:
        throw FormatException('wire type $wire');
    }
  }
}
