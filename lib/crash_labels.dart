import 'package:findme/core/crash/crash_reports.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the labels on every Sentry report true (guide 21 §13): `tracking` (on / off), `map_style` (built-in /
/// imported: never a style's name, someone typed it) and `offline_map` (yes / no). [map] false: an entry without a
/// screen has no map. Listens as long as [c] lives; does nothing in a build without Sentry.
void watchLabels(
  ProviderContainer c, {
  bool map = true,
  bool on = crashReportsOn,
}) {
  if (!on) return;
  c.listen(
    trackerControllerProvider.select((t) => t.on),
    (_, on) => setLabel('tracking', on ? 'on' : 'off'),
    fireImmediately: true,
  );
  if (!map) return;
  c
    ..listen(mapStyleChoiceProvider, (_, style) {
      if (style.hasValue) {
        setLabel('map_style', style.value == null ? 'built-in' : 'imported');
      }
    }, fireImmediately: true)
    ..listen(savedMapProvider, (_, saved) {
      if (saved.hasValue) {
        setLabel('offline_map', saved.value == null ? 'no' : 'yes');
      }
    }, fireImmediately: true);
}
