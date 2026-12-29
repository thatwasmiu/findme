import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/own_picture.dart';
import 'package:findme/features/looks/data/print_sheet.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:flutter_test/flutter_test.dart';

import 'import_files.dart';

Matcher _refused(ImportProblem p) =>
    throwsA(isA<ImportError>().having((e) => e.problem, 'problem', p));

/// A real, all black PNG of [w] x [h], one bit a pixel: a few KB that unpack to [w] x [h] x 4 bytes.
Uint8List _bigPng(int w, int h) {
  final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    var crc = 0xFFFFFFFF;
    for (final x in body) {
      crc ^= x;
      for (var k = 0; k < 8; k++) {
        crc = crc.isOdd ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
      }
    }
    Uint8List word(int v) =>
        (ByteData(4)..setUint32(0, v)).buffer.asUint8List();
    out
      ..add(word(data.length))
      ..add(body)
      ..add(word(crc ^ 0xFFFFFFFF));
  }

  final size = ByteData(8)
    ..setUint32(0, w)
    ..setUint32(4, h);
  chunk('IHDR', [...size.buffer.asUint8List(), 1, 0, 0, 0, 0]);
  chunk('IDAT', zlib.encode(Uint8List((1 + (w + 7) ~/ 8) * h)));
  chunk('IEND', const []);
  return out.takeBytes();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<int Function(int, int)> alphas(Uint8List png) async {
    final image = await decodePicture(png);
    final px = (await image.toByteData())!;
    final w = image.width;
    int alpha(int x, int y) => px.getUint8((y * w + x) * 4 + 3);
    return alpha;
  }

  test('a sticker loses its empty border and fills the square', () async {
    final png = await squarePicture(await dotPng(), side: 100);
    final image = await decodePicture(png);
    expect((image.width, image.height), (100, 100));
    final alpha = await alphas(png);
    expect(alpha(50, 50), 255);
    expect(alpha(5, 50), greaterThan(200)); // the dot reaches the sides
    expect(alpha(1, 1), 0);
  });

  test('a photo is cut to its middle, with round corners', () async {
    final photo = await pngOf(
      300,
      100,
      (c) => c.drawColor(const ui.Color(0xFF336699), ui.BlendMode.src),
    );
    final alpha = await alphas(await squarePicture(photo, side: 100));
    expect(alpha(50, 1), 255);
    expect(alpha(1, 50), 255);
    expect(alpha(1, 1), 0);
  });

  test('what is saved is the app’s own drawing, not the file', () async {
    // Words hidden after the picture's end do not come along.
    final file = Uint8List.fromList([
      ...await dotPng(),
      ...'https://example.com/track'.codeUnits,
    ]);
    final png = await squarePicture(file, side: 100);
    expect(String.fromCharCodes(png), isNot(contains('example')));
  });

  test(
    'what is no picture, empty, or too much for a phone is refused',
    () async {
      await expectLater(
        squarePicture(Uint8List.fromList('GIF of a cat'.codeUnits), side: 100),
        _refused(ImportProblem.notAPicture),
      );
      await expectLater(
        squarePicture(Uint8List(0), side: 100),
        _refused(ImportProblem.notAPicture),
      );
      await expectLater(
        squarePicture(await pngOf(50, 50, (_) {}), side: 100),
        _refused(ImportProblem.emptyPicture),
      );
      // A few KB that would unpack to hundreds of MB: told from the header, before anything is unpacked.
      for (final (w, h) in [(8000, 8000), (9000, 10)]) {
        await expectLater(
          squarePicture(_bigPng(w, h), side: 100),
          _refused(ImportProblem.hugePicture),
        );
      }
      // A picture cut off in the middle.
      final whole = await dotPng();
      await expectLater(
        squarePicture(
          Uint8List.sublistView(whole, 0, whole.length ~/ 3),
          side: 100,
        ),
        throwsA(isA<ImportError>()),
      );
      await expectLater(
        squarePicture(Uint8List(maxImportBytes + 1), side: 100),
        _refused(ImportProblem.tooBig),
      );
    },
  );

  test('a print is there once for each colour of the day', () async {
    for (final (hour, colour) in [
      (8, dayColours[0]),
      (14, dayColours[1]),
      (19, dayColours[2]),
      (23, dayColours[3]),
    ]) {
      final at = DateTime(2026, 1, 1, hour).millisecondsSinceEpoch ~/ 1000;
      expect(pawColor(at), colour);
    }
    final sheet = await makePrintSheet(await decodePicture(await dotPng()));
    expect(sheet.at.keys, dayColours);
    expect(sheet.image.width, 4 * sheet.image.height);
    expect(await loadPrintSheet('/nowhere'), isNull);
  });

  test('a name is short and holds nothing odd', () {
    expect(importName('Mèo của Lan.png', 'x'), 'Mèo của Lan');
    expect(importName('.png', 'Nhân vật'), 'Nhân vật');
    expect(importName('a\nb\u202egnp.exe', 'x'), 'a b gnp');
    expect(importName('m' * 90, 'x'), hasLength(40));
  });
}
