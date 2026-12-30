import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/zoom_sized.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

/// The plan shown on the map: one dashed gold line per day (straight, not road directions), and a numbered gold
/// flag at each stop in [Plan.route] order. Tapping a flag opens it ([onStop]).
List<Widget> planLayers(Plan plan, {void Function(PlanStop)? onStop}) {
  final days = plan.byDay;
  return [
    PolylineLayer(
      polylines: [
        for (final (day, stops) in days)
          if (stops.length >= 2)
            Polyline(
              points: [for (final s in stops) LatLng(s.lat, s.lon)],
              strokeWidth: 4,
              color: dayGold(day),
              borderStrokeWidth: 1.5,
              borderColor: Palette.edge,
              pattern: StrokePattern.dashed(segments: const [14, 9]),
            ),
      ],
    ),
    MarkerLayer(
      markers: [
        for (final (i, s) in plan.route.indexed)
          Marker(
            point: LatLng(s.lat, s.lon),
            width: 44,
            height: 50,
            alignment: Alignment.topCenter, // the flag's tip on the spot
            child: PlanFlag(
              number: i + 1,
              color: dayGold(s.day),
              label: s.name,
              onTap: onStop == null ? null : () => onStop(s),
            ),
          ),
      ],
    ),
  ];
}

/// A slanted gold tile with the stop's number over a small tip, in the app's game panel look.
class PlanFlag extends StatelessWidget {
  const PlanFlag({
    required this.number,
    required this.color,
    required this.label,
    super.key,
    this.onTap,
  });

  final int number;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: s.planStopLabel(number, label),
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ZoomSized(
        far: 0.6, // its number must stay readable
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform(
              transform: Matrix4.skewX(-0.18),
              alignment: Alignment.center,
              child: Container(
                width: 34,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: Palette.edge, width: 2),
                  boxShadow: [
                    BoxShadow(color: Palette.edge, offset: const Offset(2, 3)),
                  ],
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    color: Palette.onGold,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            CustomPaint(size: const Size(12, 12), painter: _Tip(color)),
          ],
        ),
      ),
    ),
  );
}

class _Tip extends CustomPainter {
  const _Tip(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(
        path,
        Paint()
          ..color = Palette.edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Tip old) => old.color != color;
}
