import 'package:flutter/painting.dart';

Path _polygon(List<Offset> corners) => Path()..addPolygon(corners, true);

/// A shape made of straight edges, for the slanted look: [pathFor] gives its
/// corners and this class does the rest (outline, insets, scaling).
abstract class PolygonBorder extends OutlinedBorder {
  const PolygonBorder({super.side});

  /// The shape's outline inside [rect].
  Path pathFor(Rect rect);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.strokeInset);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      pathFor(rect.deflate(side.strokeInset));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => pathFor(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    // The outline sits inside the shape, like the 2 px edge on the old tiles.
    canvas.drawPath(pathFor(rect.deflate(side.width / 2)), side.toPaint());
  }
}

/// A parallelogram that leans right: the top edge starts [slant] px further
/// right than the bottom one. Buttons, pills and name plates.
class SlantBorder extends PolygonBorder {
  const SlantBorder({super.side, this.slant = 6});

  final double slant;

  @override
  Path pathFor(Rect rect) => _polygon([
    Offset(rect.left + slant, rect.top),
    Offset(rect.right, rect.top),
    Offset(rect.right - slant, rect.bottom),
    Offset(rect.left, rect.bottom),
  ]);

  @override
  SlantBorder copyWith({BorderSide? side}) =>
      SlantBorder(side: side ?? this.side, slant: slant);

  @override
  SlantBorder scale(double t) =>
      SlantBorder(side: side.scale(t), slant: slant * t);

  @override
  bool operator ==(Object other) =>
      other is SlantBorder && other.side == side && other.slant == slant;

  @override
  int get hashCode => Object.hash(side, slant);
}

/// An uneven four-sided panel: each corner is pulled in by its offset (dx
/// from the side, dy from the top or bottom). The default tips the top edge
/// up to the right and cuts the bottom corners, so no two panels look like a
/// plain card.
class QuadBorder extends PolygonBorder {
  const QuadBorder({
    super.side,
    this.topLeft = const Offset(0, 8),
    this.topRight = Offset.zero,
    this.bottomRight = const Offset(6, 0),
    this.bottomLeft = const Offset(5, 5),
  });

  final Offset topLeft;
  final Offset topRight;
  final Offset bottomRight;
  final Offset bottomLeft;

  @override
  Path pathFor(Rect rect) => _polygon([
    Offset(rect.left + topLeft.dx, rect.top + topLeft.dy),
    Offset(rect.right - topRight.dx, rect.top + topRight.dy),
    Offset(rect.right - bottomRight.dx, rect.bottom - bottomRight.dy),
    Offset(rect.left + bottomLeft.dx, rect.bottom - bottomLeft.dy),
  ]);

  @override
  QuadBorder copyWith({BorderSide? side}) => QuadBorder(
    side: side ?? this.side,
    topLeft: topLeft,
    topRight: topRight,
    bottomRight: bottomRight,
    bottomLeft: bottomLeft,
  );

  @override
  QuadBorder scale(double t) => QuadBorder(
    side: side.scale(t),
    topLeft: topLeft * t,
    topRight: topRight * t,
    bottomRight: bottomRight * t,
    bottomLeft: bottomLeft * t,
  );

  @override
  bool operator ==(Object other) =>
      other is QuadBorder &&
      other.side == side &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomRight == bottomRight &&
      other.bottomLeft == bottomLeft;

  @override
  int get hashCode =>
      Object.hash(side, topLeft, topRight, bottomRight, bottomLeft);
}
