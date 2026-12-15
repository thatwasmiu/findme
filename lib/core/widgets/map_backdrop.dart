import 'package:flutter/material.dart';

/// A soft map in OpenStreetMap's own colours, as the app's map shows them
/// after its pastel tint (pale land, a park, a river, white roads), painted
/// behind [child] and stretched to fill the screen. The welcome screen sits on
/// it, so it looks like the map that comes after it.
class MapBackdrop extends StatelessWidget {
  const MapBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const MapBackdropPainter(), child: child);
}

/// Paints the map, drawn on a 200 × 200 grid and scaled to the size.
class MapBackdropPainter extends CustomPainter {
  const MapBackdropPainter();

  // OpenStreetMap's land, park, water and road edge, through `pastelMatrix`.
  static const _land = Color(0xFFFFFFF6);
  static const _park = Color(0xFFEBFFE0);
  static const _water = Color(0xFFCADDE2);
  static const _roadEdge = Color(0xFFDCD6CE);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 200;
    final sy = size.height / 200;
    final grid = Matrix4.diagonal3Values(sx, sy, 1).storage;
    final park = Path()
      ..moveTo(0, 30)
      ..cubicTo(40, 40, 60, 10, 110, 0)
      ..lineTo(200, 0)
      ..lineTo(200, 44)
      ..cubicTo(150, 60, 120, 50, 90, 70)
      ..cubicTo(60, 90, 30, 76, 0, 90)
      ..close();
    final river = Path()
      ..moveTo(-10, 150)
      ..cubicTo(40, 130, 70, 170, 120, 150)
      ..cubicTo(160, 134, 180, 150, 210, 140)
      ..lineTo(210, 176)
      ..cubicTo(180, 186, 160, 170, 120, 186)
      ..cubicTo(70, 206, 40, 166, -10, 186)
      ..close();
    final roads = Path()
      ..moveTo(-10, 110)
      ..cubicTo(50, 100, 120, 120, 210, 96)
      ..moveTo(60, -10)
      ..cubicTo(70, 60, 50, 140, 70, 210)
      ..moveTo(150, -10)
      ..cubicTo(140, 50, 170, 80, 160, 130);
    // The roads keep the same width however the grid is stretched.
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = _land)
      ..drawPath(park.transform(grid), Paint()..color = _park)
      ..drawPath(river.transform(grid), Paint()..color = _water)
      ..drawPath(
        roads.transform(grid),
        Paint()
          ..color = _roadEdge
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 16,
      )
      ..drawPath(
        roads.transform(grid),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 13,
      );
  }

  @override
  bool shouldRepaint(MapBackdropPainter oldDelegate) => false;
}
