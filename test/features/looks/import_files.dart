import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/sounds.dart';
import 'package:flutter_test/flutter_test.dart';

/// A store in a folder of its own, removed after the test.
ImportStore tempStore() {
  final dir = Directory.systemTemp.createTempSync('looks');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return ImportStore(() async => dir);
}

/// A PNG of [w] x [h] drawn by [draw]; see-through where nothing is drawn.
Future<Uint8List> pngOf(
  int w,
  int h,
  void Function(ui.Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// A red dot on nothing: a sticker.
Future<Uint8List> dotPng({ui.Color colour = const ui.Color(0xFFE2574C)}) =>
    pngOf(
      200,
      100,
      (c) => c.drawCircle(
        const ui.Offset(150, 50),
        20,
        ui.Paint()..color = colour,
      ),
    );

/// The start of a sound file and nothing else: enough where Android's check is a fake.
Uint8List waveFile([int n = 1]) => Uint8List.fromList([
  ...'RIFF'.codeUnits,
  ...[36, 0, 0, 0],
  ...'WAVE'.codeUnits,
  n,
]);

class FakeSounds extends SoundPlayer {
  bool good = true;
  final played = <String>[];

  @override
  bool get available => true;
  @override
  Future<bool> check(String path) async => good;
  @override
  Future<void> play(String path) async => played.add(path);
  @override
  Future<void> stop() async {}
}
