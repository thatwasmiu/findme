import 'package:findme/core/theme/palette.dart';
import 'package:flutter/material.dart';

/// The app icon's soft map (mint land, a sky-blue river, white roads) painted
/// behind [child], stretched to fill the screen. The welcome screen sits on it.
class MapBackdrop extends StatelessWidget {
  const MapBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const MapBackdropPainter(), child: child);
}

/// Paints the icon's map, drawn on a 200 × 200 grid and scaled to the size.
class MapBackdropPainter extends CustomPainter {
  const MapBackdropPainter();

  static const _land = Color(0xFFCFE8D3);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 200;
    final sy = size.height / 200;
    final grid = Matrix4.diagonal3Values(sx, sy, 1).storage;
    final land = Path()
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
      ..drawRect(Offset.zero & size, Paint()..color = Palette.mint)
      ..drawPath(land.transform(grid), Paint()..color = _land)
      ..drawPath(river.transform(grid), Paint()..color = Palette.sky)
      ..drawPath(
        roads.transform(grid),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 14,
      );
  }

  @override
  bool shouldRepaint(MapBackdropPainter oldDelegate) => false;
}
