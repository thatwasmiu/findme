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

/// Paints the prints on a canvas. Each print points toward the next one and steps alternately left/right.
/// [color]: one colour for every print (a friend's trail); else coloured by time of day. Prints closer than most of a
/// paw to the last one drawn are left out ([pawsToDraw]).
void paintPaws(
  Canvas canvas,
  List<TrackPoint> points, {
  required Offset Function(TrackPoint) project,
  required Size area,
  required double size,
  Color? color,
}) {
  final paint = Paint();
  // A white outline for the halo, not a blur: on iOS (Impeller) every blurred draw is its own offscreen pass, and
  // with thousands of prints repainted each frame while Furr hops, that made the UI lag.
  final glow = Paint()
    ..color = Colors.white.withValues(alpha: 0.9)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeJoin = StrokeJoin.round;
  final paw = _pawPath(size);
  final drawn = pawsToDraw(
    points,
    project: project,
    area: area,
    minGap: size * 0.8,
  );
  for (var k = 0; k < drawn.length; k++) {
    final i = drawn[k];
    final p = points[i];
    final at = project(p);
    final next = i + 1 < points.length ? points[i + 1] : p;
    final prev = i > 0 ? points[i - 1] : p;
    final angle = next != p
        ? bearing(p, next)
        : (prev != p ? bearing(prev, p) : 0.0);
    final side = k.isOdd ? 1 : -1; // left, right, left, … like real footprints
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..translate(side * size * 0.35, 0);
    paint.color = (color ?? pawColor(p.t)).withValues(alpha: 0.85);
    canvas
      ..drawPath(paw, glow)
      ..drawPath(paw, paint)
      ..restore();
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
