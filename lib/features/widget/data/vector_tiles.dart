import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/features/trail/data/map_styles.dart';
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
  VectorWidgetTiles(
    this.mapUrl,
    this.mapsDir, {
    this.colours = const WidgetMapColours(),
  });

  final String mapUrl;
  final Directory mapsDir;

  /// The picked map style's colours (👤 Kiểu bản đồ); the app's own by default.
  final WidgetMapColours colours;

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
      return await paintTile(decodeMvt(mvt), key, parent, colours: colours);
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

// The land-use and land-cover colours of assets/map/style.json; land, parks, water, buildings and roads come from
// [WidgetMapColours], so an imported style can change them.
/// Land uses drawn in the park colour.
const _parkKinds = {
  'park',
  'national_park',
  'nature_reserve',
  'protected_area',
  'forest',
  'cemetery',
  'golf_course',
  'allotments',
  'village_green',
  'playground',
  'garden',
  'grass',
};

const _landuse = <String, Color>{
  'hospital': Color(0xFFFFDCDC),
  'industrial': Color(0xFFEEE1CC),
  'school': Color(0xFFFFF0B3),
  'university': Color(0xFFFFF0B3),
  'college': Color(0xFFFFF0B3),
  'beach': Color(0xFFFFE6A8),
  'zoo': Color(0xFFB8E3A5),
  'aerodrome': Color(0xFFE8E4F5),
  'pedestrian': Color(0xFFFBE7C6),
  'pier': Color(0xFFE8D3B0),
};

const _landcover = <String, Color>{
  'grassland': Color(0xFFC9E8A8),
  'barren': Color(0xFFF3E2C0),
  'urban_area': Color(0xFFF8E6C8),
  'farmland': Color(0xFFE6EEB0),
  'glacier': Color(0xFFF4F7FB),
  'scrub': Color(0xFFB9E0A0),
  'forest': Color(0xFF8FD18A),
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
  TileKey parent, {
  WidgetMapColours colours = const WidgetMapColours(),
}) async {
  final c = colours;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = tileSizePx.toDouble();
  canvas.drawRect(Offset.zero & Size.square(size), Paint()..color = c.earth);
  canvas.clipRect(Offset.zero & Size.square(size));

  final scale = 1 << (key.z - parent.z);
  Offset Function(double, double) at(MvtLayer l) {
    final unit = l.extent / scale; // tile units across [key]
    final ox = (key.x - parent.x * scale) * unit;
    final oy = (key.y - parent.y * scale) * unit;
    final k = size / unit;
    return (x, y) => Offset((x - ox) * k, (y - oy) * k);
  }

  void fill(
    String layer,
    Color? Function(MvtFeature) colour, {
    Offset shift = Offset.zero,
    double outline = 0,
  }) {
    final l = layers[layer];
    if (l == null) return;
    final p = at(l);
    for (final f in l.features) {
      if (f.type != 3) continue;
      final fillColour = colour(f);
      if (fillColour == null) continue;
      final path = _path(f, p, close: true).shift(shift);
      canvas.drawPath(path, Paint()..color = fillColour);
      if (outline > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..color = c.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = outline
            ..strokeJoin = StrokeJoin.round,
        );
      }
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

  fill('earth', (_) => c.earth);
  fill('landcover', (f) => _landcover[kind(f)]);
  fill(
    'landuse',
    (f) => _parkKinds.contains(kind(f)) ? c.park : _landuse[kind(f)],
  );
  fill('water', (_) => c.water, outline: 1.5);
  stroke(
    'water',
    (f) => kind(f) == 'river' || kind(f) == 'stream',
    c.water,
    (f) => kind(f) == 'river' ? 4 : 1.5,
  );
  bool building(MvtFeature f) =>
      kind(f) == 'building' || kind(f) == 'building_part';
  // The hard shadow first, a little down and right, then the building with its navy outline.
  fill(
    'buildings',
    (f) => building(f) ? c.shadow : null,
    shift: const Offset(2, 3),
  );
  fill('buildings', (f) => building(f) ? c.building : null, outline: 1);
  bool path(MvtFeature f) => kind(f) == 'other' || kind(f) == 'path';
  stroke(
    'roads',
    (f) => road(f) && !path(f),
    c.ink,
    (f) => _roadWidth(kind(f)) + 2.5,
  );
  stroke('roads', (f) => road(f) && path(f), c.ink, (f) => _roadWidth(kind(f)));
  stroke(
    'roads',
    (f) => road(f) && !path(f) && kind(f) != 'highway',
    c.road,
    (f) => _roadWidth(kind(f)),
  );
  stroke(
    'roads',
    (f) => road(f) && kind(f) == 'highway',
    c.highway,
    (f) => _roadWidth(kind(f)),
  );
  stroke('roads', (f) => kind(f) == 'rail', c.ink, (_) => 1.5);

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
