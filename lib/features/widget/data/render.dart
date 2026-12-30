import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/trail/presentation/paw_layer.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:findme/features/widget/domain/tile_math.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter/material.dart';

const _furrTigerHeight = 56.0;

/// The widget's picture: pastel map, paw trail, Ferr on the latest spot. OpenStreetMap's credit is a view in
/// `trail_widget.xml`, not part of the picture: the launcher crops the picture when its cells are not square.
///
/// [tint] = OpenStreetMap's tiles, made pastel; the app's own map (vector_tiles.dart) already has its own colours.
Future<Uint8List> renderWidgetPng(
  WidgetScene scene,
  Map<TileKey, Uint8List> tiles,
  Uint8List furrTiger, {
  bool tint = true,
  TrailStyle trail = TrailStyle.paws,
  PrintSheet? print,
}) async {
  final here = scene.here;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final area = Size.square(widgetSizePx.toDouble());
  canvas.drawRect(Offset.zero & area, Paint()..color = Palette.land);

  final tilePaint = Paint();
  if (tint) tilePaint.colorFilter = const ColorFilter.matrix(pastelMatrix);
  for (final MapEntry(:key, :value) in tiles.entries) {
    final image = await _decode(value);
    if (image == null) continue; // a damaged tile stays land colour
    final at = tileRect(key, centreLat: here.lat, centreLon: here.lon);
    canvas.drawImage(image, at.topLeft, tilePaint);
    image.dispose();
  }

  paintTrail(
    canvas,
    scene.trail,
    project: (p) =>
        toImage(p.lat, p.lon, centreLat: here.lat, centreLon: here.lon),
    area: area,
    size: pawSize(widgetZoom),
    style: trail,
    print: print,
  );

  final spot = toImage(
    here.lat,
    here.lon,
    centreLat: here.lat,
    centreLon: here.lon,
  );
  canvas.drawCircle(
    spot.translate(0, -_furrTigerHeight / 2),
    34,
    Paint()
      ..color = Palette.pink.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
  );
  final cat = await _decode(furrTiger);
  if (cat != null) {
    final width = _furrTigerHeight * cat.width / cat.height;
    // His feet stand on the point, as on the app's map.
    final to = Rect.fromLTWH(
      spot.dx - width / 2,
      spot.dy - _furrTigerHeight,
      width,
      _furrTigerHeight,
    );
    final from =
        Offset.zero & Size(cat.width.toDouble(), cat.height.toDouble());
    canvas.drawImageRect(
      cat,
      from,
      to,
      Paint()..filterQuality = FilterQuality.medium,
    );
    cat.dispose();
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(widgetSizePx, widgetSizePx);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
}

Future<ui.Image?> _decode(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } on Object {
    return null;
  }
}
