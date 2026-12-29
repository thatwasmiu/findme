import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:flutter/material.dart';

/// The pastel tint over map tiles, shared by the app's map and the home-screen widget. Like the web's `.osm-tiles`
/// filter (approximation of saturate(0.6) sepia(0.15) brightness(1.05)).
const pastelMatrix = <double>[
  0.78, 0.26, 0.04, 0, 6, //
  0.12, 0.88, 0.04, 0, 6, //
  0.10, 0.22, 0.70, 0, 6, //
  0, 0, 0, 1, 0, //
];

/// The prints worth drawing, as indexes into [points]: those on [area] (with a margin) and at least [minGap] px from
/// the last one drawn. Zoomed out, a day's prints land on top of each other by the thousand; drawing them all looked
/// the same as drawing one per paw width, but redrew every one of them on each frame of a drag.
List<int> pawsToDraw(
  List<TrackPoint> points, {
  required Offset Function(TrackPoint) project,
  required Size area,
  required double minGap,
}) {
  final keep = <int>[];
  Offset? lastDrawn;
  final gap2 = minGap * minGap;
  for (var i = 0; i < points.length; i++) {
    final at = project(points[i]);
    if (at.dx < -20 ||
        at.dy < -20 ||
        at.dx > area.width + 20 ||
        at.dy > area.height + 20) {
      continue;
    }
    if (lastDrawn != null && (at - lastDrawn).distanceSquared < gap2) {
      continue;
    }
    keep.add(i);
    lastDrawn = at;
  }
  return keep;
}

/// An imported print (looks/data/print_sheet.dart): one image, and where on it the picture is for each colour of the day.
class PrintSheet {
  const PrintSheet(this.image, this.at);

  final ui.Image image;
  final Map<Color, Rect> at;
}

/// Paints a trail on a canvas in [style]. A print points toward the next one, and feet step alternately left/right.
/// [color]: one colour for all of it (a friend's trail); else coloured by time of day. Prints closer than most of a
/// print to the last one drawn are left out ([pawsToDraw]).
///
/// Every style costs about what the paws do or less: one print is one path, drawn twice (halo, then colour).
/// [print]: an imported picture in place of the prints of [style], the whole trail in one call.
void paintTrail(
  Canvas canvas,
  List<TrackPoint> points, {
  required Offset Function(TrackPoint) project,
  required Size area,
  required double size,
  TrailStyle style = TrailStyle.paws,
  Color? color,
  PrintSheet? print,
}) {
  if (print != null) {
    _paintPictures(canvas, points, project, area, size, print);
    return;
  }
  if (style == TrailStyle.line) {
    _paintLine(canvas, points, project, area, size, color);
    return;
  }
  final paint = Paint();
  // A white outline for the halo, not a blur: on iOS (Impeller) every blurred draw is its own offscreen pass, and
  // with thousands of prints repainted each frame while Furr hops, that made the UI lag.
  final glow = _halo(2.5);
  final path = switch (style) {
    TrailStyle.paws || TrailStyle.line => _pawPath(size),
    TrailStyle.shoes => _shoePath(size),
    TrailStyle.arrows => _arrowPath(size),
    TrailStyle.stars => _starPath(size),
    TrailStyle.flowers => _flowerPath(size),
  };
  final feet = style == TrailStyle.paws || style == TrailStyle.shoes;
  // Stars and flowers stand upright, as on a sticker; the others show where you were heading.
  final turns = feet || style == TrailStyle.arrows;
  final drawn = pawsToDraw(
    points,
    project: project,
    area: area,
    minGap: size * (feet ? 0.8 : 1.15),
  );
  for (var k = 0; k < drawn.length; k++) {
    final i = drawn[k];
    final p = points[i];
    final at = project(p);
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    if (turns) {
      // Feet turn with every step; an arrow points at the next arrow, or GPS wobble would spin it.
      final n = feet || k + 1 == drawn.length ? i + 1 : drawn[k + 1];
      final next = n < points.length ? points[n] : p;
      final prev = i > 0 ? points[i - 1] : p;
      canvas.rotate(
        next != p ? bearing(p, next) : (prev != p ? bearing(prev, p) : 0.0),
      );
    }
    if (feet) {
      final side = k.isOdd
          ? 1
          : -1; // left, right, left, … like real footprints
      canvas.translate(side * size * 0.35, 0);
    }
    paint.color = (color ?? pawColor(p.t)).withValues(alpha: 0.85);
    canvas
      ..drawPath(path, glow)
      ..drawPath(path, paint)
      ..restore();
  }
}

/// Pictures stand upright, like stickers: turned with the trail, a face would hang upside down.
void _paintPictures(
  Canvas canvas,
  List<TrackPoint> points,
  Offset Function(TrackPoint) project,
  Size area,
  double size,
  PrintSheet print,
) {
  final drawn = pawsToDraw(
    points,
    project: project,
    area: area,
    minGap: size * 1.5,
  );
  if (drawn.isEmpty) return;
  final cell = print.at.values.first;
  final k = size * 1.9 / cell.width; // larger than a paw: there is more to see
  final where = <RSTransform>[];
  final which = <Rect>[];
  for (final i in drawn) {
    final at = project(points[i]);
    where.add(
      RSTransform(
        k,
        0,
        at.dx - cell.width * k / 2,
        at.dy - cell.height * k / 2,
      ),
    );
    which.add(print.at[pawColor(points[i].t)] ?? cell);
  }
  canvas.drawAtlas(
    print.image,
    where,
    which,
    null,
    null,
    null,
    Paint()..filterQuality = FilterQuality.medium,
  );
}

Paint _halo(double width) => Paint()
  ..color = Colors.white.withValues(alpha: 0.9)
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Between two points this long apart in time and in place the phone recorded nothing (the app was off): [TrailStyle.line]
/// leaves a hole there instead of a straight line through houses.
const lineHoleSec = 600;
const lineHoleM = 200;

bool _hole(TrackPoint a, TrackPoint b) =>
    b.t - a.t > lineHoleSec &&
    distanceM((lat: a.lat, lon: a.lon), (lat: b.lat, lon: b.lon)) > lineHoleM;

/// One white stroke under one stroke per colour (four at most), however long the trail is.
void _paintLine(
  Canvas canvas,
  List<TrackPoint> points,
  Offset Function(TrackPoint) project,
  Size area,
  double size,
  Color? color,
) {
  final gap2 = size * size * 0.25;
  final screen = (Offset.zero & area).inflate(20);
  final under = Path();
  final runs = <Color, Path>{};
  final dots = <(Offset, Color)>[]; // places with no line to or from them
  Offset? from; // the last spot kept
  Color? pen; // the colour whose path ends at [from]; null = none does
  var alone = true;

  Color colorOf(TrackPoint p) => color ?? pawColor(p.t);
  void close(TrackPoint p) {
    if (alone && from != null && screen.contains(from)) {
      dots.add((from, colorOf(p)));
    }
  }

  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final at = project(p);
    final last = i == points.length - 1;
    if (from == null || _hole(points[i - 1], p)) {
      if (i > 0) close(points[i - 1]);
      from = at;
      pen = null;
      alone = true;
      if (last) close(p);
      continue;
    }
    final step = (at - from).distanceSquared;
    // The end of a stretch is always reached, else the line stops short of Furr.
    final end = last || _hole(p, points[i + 1]);
    if (step >= gap2 || (end && !alone && step > 0)) {
      if (Rect.fromPoints(from, at).inflate(1).overlaps(screen)) {
        final c = colorOf(p);
        final run = runs.putIfAbsent(c, Path.new);
        if (pen == null) under.moveTo(from.dx, from.dy);
        if (pen != c) run.moveTo(from.dx, from.dy);
        under.lineTo(at.dx, at.dy);
        run.lineTo(at.dx, at.dy);
        pen = c;
      } else {
        pen = null;
      }
      alone = false;
      from = at;
    }
    if (last) close(p);
  }

  final width = size * 0.42;
  final glow = _halo(width + 2.5);
  canvas.drawPath(under, glow);
  final spot = Paint();
  for (final (at, _) in dots) {
    canvas.drawCircle(at, width * 0.8 + 1.25, spot..color = glow.color);
  }
  // Not see-through like the prints: where two colours meet, their round ends would show darker.
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  for (final MapEntry(:key, :value) in runs.entries) {
    canvas.drawPath(value, stroke..color = key);
  }
  for (final (at, c) in dots) {
    canvas.drawCircle(at, width * 0.8, spot..color = c);
  }
}

/// One cat paw at (0,0), toes pointing up, about [s] px tall.
Path _pawPath(double s) {
  final path = Path()
    ..addOval(
      Rect.fromCenter(
        center: Offset(0, s * 0.18),
        width: s * 0.6,
        height: s * 0.48,
      ),
    ); // main pad
  for (final (x, y, r) in const [
    (-0.3, -0.12, 0.11),
    (-0.11, -0.3, 0.12),
    (0.11, -0.3, 0.12),
    (0.3, -0.12, 0.11),
  ]) {
    path.addOval(
      Rect.fromCircle(center: Offset(x * s, y * s), radius: r * s),
    ); // toe beans
  }
  return path;
}

/// One shoe print at (0,0), toe pointing up: a sole and a heel.
Path _shoePath(double s) => Path()
  ..addPath(
    Path()
      ..moveTo(0, -s * 0.52)
      ..cubicTo(s * 0.3, -s * 0.52, s * 0.3, -s * 0.12, s * 0.17, s * 0.1)
      ..lineTo(-s * 0.17, s * 0.1)
      ..cubicTo(-s * 0.3, -s * 0.12, -s * 0.3, -s * 0.52, 0, -s * 0.52)
      ..close(),
    Offset.zero,
  )
  ..addRRect(
    RRect.fromRectAndCorners(
      Rect.fromLTWH(-s * 0.17, s * 0.22, s * 0.34, s * 0.28),
      bottomLeft: Radius.circular(s * 0.17),
      bottomRight: Radius.circular(s * 0.17),
    ),
  );

/// One arrowhead at (0,0), pointing up.
Path _arrowPath(double s) => Path()
  ..addPolygon([
    Offset(0, -s * 0.5),
    Offset(s * 0.46, s * 0.42),
    Offset(0, s * 0.18),
    Offset(-s * 0.46, s * 0.42),
  ], true);

/// One five-pointed star at (0,0).
Path _starPath(double s) => Path()
  ..addPolygon([
    for (var i = 0; i < 10; i++)
      Offset.fromDirection(
        (i / 5 - 0.5) * math.pi,
        s * (i.isEven ? 0.58 : 0.27),
      ),
  ], true);

/// One five-petal flower at (0,0); its middle is the map, or the white halo when it is small.
Path _flowerPath(double s) {
  final path = Path();
  for (var i = 0; i < 5; i++) {
    path.addOval(
      Rect.fromCircle(
        center: Offset.fromDirection((i / 2.5 - 0.5) * math.pi, s * 0.31),
        radius: s * 0.21,
      ),
    );
  }
  return path;
}
