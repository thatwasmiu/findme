import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/features/trail/data/offline_map.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:findme/features/widget/data/mvt.dart';
import 'package:findme/features/widget/data/pmtiles.dart';
import 'package:findme/features/widget/domain/tile_math.dart';
import 'package:flutter/painting.dart';

/// The widget's map tiles from the app's own Vietnam map: the widget draws in the background, where MapLibre can't
/// run, so each 256 px tile is painted here from the vector tile one zoom-14 tile holds (the file stops at 14), in the
/// colours of `assets/map/style.json`. No labels, as on a map this small they would be unreadable anyway.
///
/// The file is the one saved on the phone (👤 Bản đồ ngoại tuyến) when there is one, else the newest on [mapUrl].
class VectorWidgetTiles {
  VectorWidgetTiles(this.mapUrl, this.mapsDir);

  final String mapUrl;
  final Directory mapsDir;

  PmTiles? _archive;
  String? _archiveFor;
  late DateTime _checked;

  /// Fits `TileCache`'s fetch: the PNG for [key], or null on any failure (the cache then keeps the old picture).
  Future<Uint8List?> png(TileKey key) async {
    try {
      final archive = await _open();
      if (archive == null) return null;
      final shift = key.z - sourceZoom;
      final parent = shift > 0
          ? TileKey(sourceZoom, key.x >> shift, key.y >> shift)
          : key;
      final mvt = await archive.tile(parent.z, parent.x, parent.y);
      if (mvt == null) return null;
      return await paintTile(decodeMvt(mvt), key, parent);
    } on Object {
      return null;
    }
  }

  /// The saved file if any (checked each time: a download or delete changes it), else the server's newest, asked
  /// once a day.
  Future<PmTiles?> _open() async {
    final saved = await OfflineMapStore(() async => mapsDir).saved();
    if (saved != null) {
      if (_archiveFor != saved.path) {
        _archive = PmTiles(FileSource(saved));
        _archiveFor = saved.path;
      }
      return _archive;
    }
    if (_archiveFor?.startsWith('/') ?? false) {
      _archive = _archiveFor = null; // the saved file was deleted
    }
    final now = DateTime.now();
    if (_archive == null ||
        now.difference(_checked) > const Duration(days: 1)) {
      final release = await fetchMapRelease(mapUrl);
      if (release != null) {
        final url = '$mapUrl/${release.file}';
        if (_archiveFor != url) {
          _archive = PmTiles(HttpSource(Uri.parse(url)));
          _archiveFor = url;
        }
        _checked = now;
      }
    }
    return _archive;
  }
}

/// The zoom the vector tiles are read at: the file's deepest.
const sourceZoom = 14;

// Colours from assets/map/style.json (the RPG map look: parchment land, green woods, blue water, gold roads).
const _earth = Color(0xFFEFDFB8);
const _park = Color(0xFFA9C77C);
const _water = Color(0xFF7FB3C8);
const _building = Color(0xFFC9A27E);
const _casing = Color(0xFF7A5A3A);
const _road = Color(0xFFF2D27E);
const _pathColour = Color(0xFF9C7B52);
const _rail = Color(0xFF5E4A3A);

const _landuse = <String, Color>{
  'park': _park,
  'national_park': _park,
  'nature_reserve': _park,
  'protected_area': _park,
  'forest': _park,
  'cemetery': _park,
  'golf_course': _park,
  'allotments': _park,
  'village_green': _park,
  'playground': _park,
  'garden': _park,
  'grass': _park,
  'hospital': Color(0xFFE6C4B0),
  'industrial': Color(0xFFD2C19E),
  'school': Color(0xFFE5CDA2),
  'university': Color(0xFFE5CDA2),
  'college': Color(0xFFE5CDA2),
  'beach': Color(0xFFF1DC96),
  'zoo': Color(0xFFBFD08C),
  'aerodrome': Color(0xFFD6C7A2),
  'pedestrian': Color(0xFFE8D4A8),
  'pier': Color(0xFFC4AB80),
};

const _landcover = <String, Color>{
  'grassland': Color(0xFFD3DC9E),
  'barren': Color(0xFFE6CF9E),
  'urban_area': Color(0xFFE4D1A8),
  'farmland': Color(0xFFE2D99C),
  'glacier': Color(0xFFF6F3EA),
  'scrub': Color(0xFFBFCD86),
  'forest': Color(0xFF8FB46A),
};

/// Road width at the widget's zoom (16), in pixels, by kind.
double _roadWidth(String kind) => switch (kind) {
  'highway' => 7,
  'major_road' => 6,
  'medium_road' => 5,
  'minor_road' => 3.5,
  _ => 1.5,
};

/// Paints the part of the zoom-[parent] tile that [key] covers as a [tileSizePx] square PNG.
Future<Uint8List> paintTile(
  Map<String, MvtLayer> layers,
  TileKey key,
  TileKey parent,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = tileSizePx.toDouble();
  canvas.drawRect(Offset.zero & Size.square(size), Paint()..color = _earth);
  canvas.clipRect(Offset.zero & Size.square(size));

  final scale = 1 << (key.z - parent.z);
  Offset Function(double, double) at(MvtLayer l) {
    final unit = l.extent / scale; // tile units across [key]
    final ox = (key.x - parent.x * scale) * unit;
    final oy = (key.y - parent.y * scale) * unit;
    final k = size / unit;
    return (x, y) => Offset((x - ox) * k, (y - oy) * k);
  }

  void fill(String layer, Color? Function(MvtFeature) colour) {
    final l = layers[layer];
    if (l == null) return;
    final p = at(l);
    for (final f in l.features) {
      if (f.type != 3) continue;
      final c = colour(f);
      if (c == null) continue;
      canvas.drawPath(_path(f, p, close: true), Paint()..color = c);
    }
  }

  void stroke(
    String layer,
    bool Function(MvtFeature) keep,
    Color colour,
    double Function(MvtFeature) width,
  ) {
    final l = layers[layer];
    if (l == null) return;
    final p = at(l);
    for (final f in l.features) {
      if (f.type != 2 || !keep(f)) continue;
      canvas.drawPath(
        _path(f, p, close: false),
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = width(f)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  String kind(MvtFeature f) => '${f.tags['kind'] ?? ''}';
  bool road(MvtFeature f) =>
      !f.tags.containsKey('is_tunnel') && kind(f) != 'rail';

  fill('earth', (_) => _earth);
  fill('landcover', (f) => _landcover[kind(f)]);
  fill('landuse', (f) => _landuse[kind(f)]);
  fill('water', (_) => _water);
  stroke(
    'water',
    (f) => kind(f) == 'river' || kind(f) == 'stream',
    _water,
    (f) => kind(f) == 'river' ? 4 : 1.5,
  );
  fill(
    'buildings',
    (f) =>
        kind(f) == 'building' || kind(f) == 'building_part' ? _building : null,
  );
  stroke('roads', road, _casing, (f) => _roadWidth(kind(f)) + 1.5);
  stroke(
    'roads',
    (f) => road(f) && (kind(f) == 'other' || kind(f) == 'path'),
    _pathColour,
    (f) => _roadWidth(kind(f)),
  );
  stroke(
    'roads',
    (f) => road(f) && kind(f) != 'other' && kind(f) != 'path',
    _road,
    (f) => _roadWidth(kind(f)),
  );
  stroke('roads', (f) => kind(f) == 'rail', _rail, (_) => 1.5);

  final picture = recorder.endRecording();
  final image = await picture.toImage(tileSizePx, tileSizePx);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

Path _path(
  MvtFeature f,
  Offset Function(double, double) at, {
  required bool close,
}) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final ring in f.rings) {
    if (ring.length < 4) continue;
    final first = at(ring[0], ring[1]);
    path.moveTo(first.dx, first.dy);
    for (var i = 2; i + 1 < ring.length; i += 2) {
      final pt = at(ring[i], ring[i + 1]);
      path.lineTo(pt.dx, pt.dy);
    }
    if (close) path.close();
  }
  return path;
}
