import 'dart:ui' show Tristate;

import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/presentation/date_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 24, 15);

void main() {
  late DateRange value;

  Future<void> pump(WidgetTester t, DateRange first) {
    value = first;
    return t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 272, // the track on a 320 px phone
              child: StatefulBuilder(
                builder: (_, set) => DateFilter(
                  value: value,
                  onChange: (r) => set(() => value = r),
                  now: () => _now,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool selected(WidgetTester t, String label) =>
      t.getSemantics(find.bySemanticsLabel(label)).flagsCollection.isSelected ==
      Tristate.isTrue;

  testWidgets('coming back (after a replay) it still marks the days shown', (
    t,
  ) async {
    await pump(t, presetRange(Preset.yesterday, _now));
    expect(selected(t, 'Hôm qua'), isTrue);
    expect(selected(t, 'Hôm nay'), isFalse);
  });

  testWidgets('a tap picks a preset', (t) async {
    await pump(t, presetRange(Preset.today, _now));
    expect(selected(t, 'Hôm nay'), isTrue);
    await t.tap(find.text('7 ngày'));
    await t.pump();
    expect(value, presetRange(Preset.d7, _now));
    expect(selected(t, '7 ngày'), isTrue);
  });

  testWidgets('picked dates are written on the calendar', (t) async {
    await pump(t, customRange('2026-12-12', '2026-12-15'));
    expect(find.text('12/12 – 15/12'), findsOneWidget);
    expect(selected(t, 'Chọn ngày, 12/12 – 15/12'), isTrue);
    expect(selected(t, 'Hôm nay'), isFalse);
  });

  testWidgets("today picked on the calendar is that date, not 'Hôm nay', which "
      'moves on at midnight', (t) async {
    await pump(t, customRange('2026-12-24', '2026-12-24'));
    expect(selected(t, 'Hôm nay'), isFalse);
    expect(find.text('24/12'), findsOneWidget);
  });

  testWidgets('one picked day shows once', (t) async {
    await pump(t, customRange('2026-12-12', '2026-12-12'));
    expect(find.text('12/12'), findsOneWidget);
  });
}
