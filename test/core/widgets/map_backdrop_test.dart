import 'package:findme/core/widgets/map_backdrop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('paints the map behind its child', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: MapBackdrop(child: Text('trên bản đồ'))),
    );
    expect(find.text('trên bản đồ'), findsOneWidget);
    final paint = t.widget<CustomPaint>(
      find.descendant(
        of: find.byType(MapBackdrop),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(paint.painter, isA<MapBackdropPainter>());
  });

  test('the map never needs repainting', () {
    const p = MapBackdropPainter();
    expect(p.shouldRepaint(p), isFalse);
  });
}
