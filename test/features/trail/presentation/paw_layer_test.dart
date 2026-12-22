import 'package:findme/core/storage/prefs.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/paw_layer.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('smaller paws when zoomed out', () {
    expect([18, 17, 16, 15, 14, 13, 12].map(pawSize).toList(), [
      14,
      14,
      11,
      11,
      8,
      8,
      6,
    ]);
  });

  test('samePoints: same length, first time, last time and place', () {
    const a = [TrackPoint(1, 1, 10), TrackPoint(2, 2, 20)];
    expect(
      samePoints(a, const [TrackPoint(1, 1, 10), TrackPoint(2, 2, 20)]),
      isTrue,
    );
    expect(
      samePoints(a, const [TrackPoint(1, 1, 10), TrackPoint(2, 3, 20)]),
      isFalse,
    );
    expect(
      samePoints(a, const [TrackPoint(1, 1, 10), TrackPoint(2, 2, 21)]),
      isFalse,
    );
    expect(samePoints(a, const [TrackPoint(1, 1, 10)]), isFalse);
    expect(samePoints(const [], const []), isTrue);
  });

  test('nearestPrint: the closest within 14 px, else null', () {
    const pts = [
      TrackPoint(0, 0, 1),
      TrackPoint(10, 0, 2),
      TrackPoint(30, 0, 3),
    ];
    Offset project(TrackPoint p) => Offset(p.lon, p.lat);
    expect(nearestPrint(pts, const Offset(12, 0), project), pts[1]);
    expect(nearestPrint(pts, const Offset(20, 20), project), isNull);
  });

  test('start point is stored with 4 decimals', () {
    expect(round4(105.12345), 105.1235);
    expect(round4(21.98766), 21.9877);
  });

  group('pawsToDraw', () {
    // x = lon px, y = lat px: a straight easy projection for the tests.
    Offset px(TrackPoint p) => Offset(p.lon, p.lat);
    const area = Size(100, 100);

    test('prints far apart: every one is drawn', () {
      final pts = [for (var i = 0; i < 5; i++) TrackPoint(i * 20.0, 50, i)];
      expect(pawsToDraw(pts, project: px, area: area, minGap: 8), [
        0,
        1,
        2,
        3,
        4,
      ]);
    });

    test('prints on top of each other: one per gap', () {
      // 100 prints 1 px apart, an 8 px gap: about one in eight is drawn.
      final pts = [for (var i = 0; i < 100; i++) TrackPoint(i * 1.0, 50, i)];
      final drawn = pawsToDraw(pts, project: px, area: area, minGap: 8);
      expect(drawn.first, 0);
      expect(drawn.length, 13);
      for (var k = 1; k < drawn.length; k++) {
        expect(drawn[k] - drawn[k - 1], 8);
      }
    });

    test('prints off the screen are left out', () {
      const pts = [
        TrackPoint(-50, 50, 0),
        TrackPoint(50, 50, 1),
        TrackPoint(50, 500, 2),
      ];
      expect(pawsToDraw(pts, project: px, area: area, minGap: 8), [1]);
    });

    test('coming back to a spot later draws it again', () {
      const pts = [
        TrackPoint(10, 10, 0),
        TrackPoint(60, 10, 1),
        TrackPoint(10, 11, 2), // near the first, but not the last drawn
      ];
      expect(pawsToDraw(pts, project: px, area: area, minGap: 8), [0, 1, 2]);
    });
  });
}
