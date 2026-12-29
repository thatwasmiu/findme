import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Room for the coloured edge around the picture, and the edge's width, in the sheet's px.
const double _cell = 96;
const double _edge = 7;

/// An imported print ready to be drawn by the thousand: one image with the picture once per colour of the day, each
/// with an edge in that colour, so a trail still tells the time. The map then draws a whole trail with a single
/// `drawAtlas`, where the paws take two paths a print. Null when the file can't be read: the trail's own style shows.
Future<PrintSheet?> loadPrintSheet(String path) async {
  ui.Image? image;
  try {
    image = await decodePicture(await File(path).readAsBytes());
    return await makePrintSheet(image);
  } on Object {
    return null;
  } finally {
    image?.dispose();
  }
}

/// [picture] is square (own_picture.dart made it so).
Future<PrintSheet> makePrintSheet(ui.Image picture) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final from = ui.Rect.fromLTWH(
    0,
    0,
    picture.width.toDouble(),
    picture.height.toDouble(),
  );
  final at = <ui.Color, ui.Rect>{};
  for (final (i, colour) in dayColours.indexed) {
    final cell = ui.Rect.fromLTWH(i * _cell, 0, _cell, _cell);
    final box = cell.deflate(_edge + 3);
    // The picture's own shape pushed out all around, in white (like the paws' halo), then in the day's colour; then
    // the picture itself.
    for (final (colour, out) in [
      (const ui.Color(0xFFFFFFFF), _edge + 2.5),
      (colour, _edge),
    ]) {
      final edge = ui.Paint()
        ..colorFilter = ui.ColorFilter.mode(colour, ui.BlendMode.srcIn)
        ..filterQuality = ui.FilterQuality.medium;
      for (var k = 0; k < 24; k++) {
        canvas.drawImageRect(
          picture,
          from,
          box.shift(ui.Offset.fromDirection(k * math.pi / 12, out)),
          edge,
        );
      }
    }
    canvas.drawImageRect(
      picture,
      from,
      box,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    at[colour] = cell;
  }
  final drawing = recorder.endRecording();
  try {
    return PrintSheet(
      await drawing.toImage((_cell * dayColours.length).round(), _cell.round()),
      at,
    );
  } finally {
    drawing.dispose();
  }
}

Future<ui.Image> decodePicture(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// The picked print's sheet; null without one: then nothing is read.
final printSheetProvider = FutureProvider<PrintSheet?>((ref) async {
  final path = ref.watch(looksProvider.select((l) => l.ownPrint?.path));
  if (path == null) return null;
  // Not disposed by hand: the map may still draw the old one while the next is read. It is small, and goes with the
  // garbage collector.
  return await loadPrintSheet(path);
});

/// An imported print's sheet for its tile, while the picker is open.
// ignore: specify_nonobvious_property_types, the family's type isn't exported
final printSampleProvider = FutureProvider.autoDispose
    .family<PrintSheet?, String>((ref, id) async {
      final own = await ref
          .watch(importStoreProvider)
          .find(ImportKind.prints, id);
      return own == null ? null : await loadPrintSheet(own.path);
    });
