import 'dart:ui' as ui;

import 'package:findme/features/looks/data/print_sheet.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a trail asks the canvas to draw.
class Tape extends Fake implements Canvas {
  final paths = <(Path, Color, PaintingStyle)>[];
  final circles = <(Offset, Color)>[];
  final atlases = <(List<RSTransform>, List<Rect>)>[];
  @override
  void drawAtlas(
    ui.Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => atlases.add((transforms, rects));
  @override
  void save() {}
  @override
  void restore() {}
  @override
  void translate(double dx, double dy) {}
  @override
  void rotate(double radians) {}
  @override
  void drawPath(Path path, Paint paint) =>
      paths.add((path, paint.color, paint.style));
  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      circles.add((c, paint.color));
}

void main() {
  // A step of 1 is one pixel and 1.1 m.
  const deg = 1e-5;
  final morning = DateTime(2026, 1, 1, 8).millisecondsSinceEpoch ~/ 1000;
  TrackPoint at(double x, double y, int sec) =>
      TrackPoint(x * deg, y * deg, morning + sec);

  Tape paint(
    List<TrackPoint> pts,
    TrailStyle style, {
    Color? color,
    PrintSheet? print,
  }) {
    final tape = Tape();
    paintTrail(
      tape,
      pts,
      project: (p) => Offset(p.lon / deg, p.lat / deg),
      area: const Size(400, 400),
      size: 10,
      style: style,
      color: color,
      print: print,
    );
    return tape;
  }

  List<TrackPoint> walk(int n, {double step = 5, int start = 0}) => [
    for (var i = 0; i < n; i++) at(10 + i * step, 50, start + i * 5),
  ];

  test(
    'an imported print: the whole trail in one call, in the day’s colours',
    () async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawCircle(const Offset(36, 36), 30, Paint());
      final sheet = await makePrintSheet(
        await recorder.endRecording().toImage(72, 72),
      );
      final day = walk(20, step: 20);
      final night = [
        for (final p in walk(20, step: 20))
          TrackPoint(p.lon, p.lat, p.t + 14 * 3600),
      ];
      final tape = paint([...day, ...night], TrailStyle.paws, print: sheet);
      expect(tape.paths, isEmpty);
      final (where, which) = tape.atlases.single;
      expect(where, hasLength(which.length));
      expect(which.toSet(), {sheet.at[dayColours[0]], sheet.at[dayColours[3]]});
      // Its middle is on the spot.
      final at = where.first;
      expect(at.tx + sheet.image.height * at.scos / 2, closeTo(10, 0.01));
      // Off the screen: nothing at all.
      expect(
        paint(
          [TrackPoint(9000 * deg, 50 * deg, morning)],
          TrailStyle.paws,
          print: sheet,
        ).atlases,
        isEmpty,
      );
    },
  );

  test('no style asks for more drawing than the paws', () {
    final pts = walk(70);
    final paws = paint(pts, TrailStyle.paws).paths.length;
    for (final style in TrailStyle.values) {
      final tape = paint(pts, style);
      expect(tape.paths, isNotEmpty, reason: style.name);
      expect(tape.paths.length, lessThanOrEqualTo(paws), reason: style.name);
    }
  });

  test('every style keeps the colours of the day, and a friend colour', () {
    const evening = 11 * 3600;
    final pts = [...walk(10), ...walk(10, start: evening)];
    for (final style in TrailStyle.values) {
      Set<int> fills(Tape t) => {
        for (final (_, c, _) in t.paths)
          if (c.toARGB32() & 0xFFFFFF != 0xFFFFFF) c.toARGB32() & 0xFFFFFF,
      };
      expect(fills(paint(pts, style)), {
        pawColor(morning).toARGB32() & 0xFFFFFF,
        pawColor(morning + evening).toARGB32() & 0xFFFFFF,
      }, reason: style.name);
      expect(fills(paint(pts, style, color: const Color(0xFF112233))), {
        0x112233,
      }, reason: style.name);
    }
  });

  group('line', () {
    Rect bounds(Tape t) => t.paths.first.$1.getBounds();
    int pieces(Tape t) => t.paths.first.$1.computeMetrics().length;

    test('one stroke under one stroke per colour, however long', () {
      expect(paint(walk(2000, step: 0.1), TrailStyle.line).paths.length, 2);
    });

    test('runs from the first point to the last', () {
      final t = paint(walk(12, step: 7), TrailStyle.line);
      expect(bounds(t).left, closeTo(10, 0.01));
      expect(bounds(t).right, closeTo(10 + 11 * 7, 0.01));
      expect(pieces(t), 1);
    });

    test('an hour with nothing recorded, somewhere else after: a hole', () {
      final t = paint([
        ...walk(5),
        for (var i = 0; i < 5; i++) at(300 + i * 5, 50, 3600 + i * 5),
      ], TrailStyle.line);
      expect(pieces(t), 2);
    });

    test('an hour in one place is no hole', () {
      final t = paint([
        ...walk(5),
        ...walk(5, start: 3600).map((p) => at(p.lon / deg + 25, 50, p.t)),
      ], TrailStyle.line);
      expect(pieces(t), 1);
    });

    test('a place with no line to it is a dot', () {
      final t = paint([at(50, 50, 0), at(350, 350, 7200)], TrailStyle.line);
      expect(t.circles.map((c) => c.$1).toSet(), {
        const Offset(50, 50),
        const Offset(350, 350),
      });
      expect(paint([at(50, 50, 0)], TrailStyle.line).circles, hasLength(2));
      expect(paint(const [], TrailStyle.line).circles, isEmpty);
    });

    test('only what crosses the screen is drawn', () {
      final t = paint([
        at(-500, 100, 0),
        at(-450, 100, 5),
        at(200, 100, 10), // comes in
        at(900, 100, 15), // goes out
        at(950, 100, 20),
      ], TrailStyle.line);
      expect(bounds(t).left, closeTo(-450, 0.01));
      expect(bounds(t).right, closeTo(900, 0.01));
    });
  });
}
