import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// How big a photo bubble or a plan's flag is at [zoom]: whole from street level (15) in, evenly down to [far] at 11
/// and further out.
double markerScale(double zoom, double far) =>
    (far + (1 - far) * (zoom - 11) / 4).clamp(far, 1);

/// Draws a map marker's [child] smaller as the map zooms out. Only the drawing: the marker keeps its place and, with
/// an opaque [GestureDetector] around this, its full size for fingers. [alignment]: the part that stays on the spot.
class ZoomSized extends StatelessWidget {
  const ZoomSized({
    required this.far,
    required this.child,
    super.key,
    this.alignment = Alignment.center,
  });

  /// The size far out, of 1.
  final double far;
  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scale: markerScale(MapCamera.of(context).zoom, far),
    alignment: alignment,
    child: child,
  );
}
