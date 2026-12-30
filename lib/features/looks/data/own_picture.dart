import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/features/looks/data/import_store.dart';

/// Pictures people import for the map: a character, a marker, a print. Whatever file comes in, what is saved is a new,
/// small, square PNG that the app drew itself, so nothing of the file's inside is kept and no picture can cost the map
/// more than the app's own do.
///
/// - see-through around the edges: the empty border is cut off and the rest fills the square, whole;
/// - a photo: its middle, with round corners.

/// A character's side: Ferr's own picture has 390.
const characterSide = 390;
const markerSide = 144;
const printSide = 72;

/// The longest side a picture may have, and the most pixels: decoding a bigger one can take all of a small phone's
/// memory. A JPEG is made smaller while it is read, so photos may be bigger.
const maxSide = 8192;
const int _maxPhotoPixels = 50 * 1000 * 1000;
const int _maxPixels = 20 * 1000 * 1000;

/// Reads, checks and redraws a picture file as a PNG of [side] x [side]. Throws [ImportError].
Future<Uint8List> squarePicture(Uint8List bytes, {required int side}) async {
  if (bytes.length > maxImportBytes) {
    throw const ImportError(ImportProblem.tooBig);
  }
  final source = await _read(bytes, side * 2);
  try {
    final content = await _content(source);
    if (content == null) throw const ImportError(ImportProblem.emptyPicture);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final box = ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble());
    final ui.Rect from;
    final ui.Rect to;
    if (content.photo) {
      final s = math.min(source.width, source.height).toDouble();
      from = ui.Rect.fromLTWH(
        (source.width - s) / 2,
        (source.height - s) / 2,
        s,
        s,
      );
      to = box;
      canvas.clipRRect(
        ui.RRect.fromRectAndRadius(box, ui.Radius.circular(side * 0.2)),
      );
    } else {
      from = content.at;
      final k = side * 0.96 / from.longestSide;
      to = ui.Rect.fromCenter(
        center: box.center,
        width: from.width * k,
        height: from.height * k,
      );
    }
    canvas.drawImageRect(
      source,
      from,
      to,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final out = await picture.toImage(side, side);
    picture.dispose();
    try {
      final png = await out.toByteData(format: ui.ImageByteFormat.png);
      return png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
    } finally {
      out.dispose();
    }
  } finally {
    source.dispose();
  }
}

/// The picture, its shorter side at most about [want] px.
Future<ui.Image> _read(Uint8List bytes, int want) async {
  final ui.ImageDescriptor file;
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    // Reads the size only.
    file = await ui.ImageDescriptor.encoded(buffer);
  } on Object {
    buffer.dispose();
    throw const ImportError(ImportProblem.notAPicture);
  }
  try {
    final w = file.width;
    final h = file.height;
    final photo = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
    if (w < 1 || h < 1) throw const ImportError(ImportProblem.notAPicture);
    if (w > maxSide ||
        h > maxSide ||
        w * h > (photo ? _maxPhotoPixels : _maxPixels)) {
      throw const ImportError(ImportProblem.hugePicture);
    }
    final k = math.max(1, math.min(w, h) / want);
    final codec = await file.instantiateCodec(
      targetWidth: math.max(1, (w / k).round()),
      targetHeight: math.max(1, (h / k).round()),
    );
    try {
      return (await codec.getNextFrame()).image; // a moving one: its first
    } finally {
      codec.dispose();
    }
  } on ImportError {
    rethrow;
  } on Object {
    throw const ImportError(ImportProblem.notAPicture);
  } finally {
    file.dispose();
    buffer.dispose();
  }
}

/// Where the picture is not see-through, and whether it is a photo (solid to all four corners); null when there is
/// nothing to see.
Future<({ui.Rect at, bool photo})?> _content(ui.Image image) async {
  final data = await image.toByteData();
  final px = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final w = image.width;
  final h = image.height;
  int alpha(int x, int y) => px[(y * w + x) * 4 + 3];
  if ([
    alpha(0, 0),
    alpha(w - 1, 0),
    alpha(0, h - 1),
    alpha(w - 1, h - 1),
  ].every((a) => a > 250)) {
    return (
      at: ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      photo: true,
    );
  }
  var left = w;
  var right = -1;
  var top = h;
  var bottom = -1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (alpha(x, y) < 16) continue;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      bottom = y;
    }
  }
  if (right < left) return null;
  return (
    at: ui.Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right + 1.0,
      bottom + 1.0,
    ),
    photo: false,
  );
}
