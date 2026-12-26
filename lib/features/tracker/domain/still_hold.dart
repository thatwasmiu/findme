import 'package:findme/features/tracker/domain/fix.dart';

/// Rougher than this is a Wi-Fi or cell guess, not GPS (phones report GPS at 3-20 m). The server's trail uses the
/// same line (travel-heatmap `ROUGH_M` in `lambdas/src/trail.ts`).
const roughM = 25.0;

/// How long the phone has to have lain still before a rough fix is taken back to the last GPS spot: long enough that
/// a stop at a red light, or a smooth stretch of road, is not taken for sitting down.
const stillAtLeast = Duration(minutes: 1);

/// As fast as this (m/s, 7 km/h) by the GPS's own measure is a ride, however smooth: the phone only looks still.
const ridingMs = 2.0;

/// Indoors, or with battery saver on (GPS off while the screen is off), the phone answers with Wi-Fi guesses that can
/// land a street away while it lies on the table, and a GPS near tall buildings wanders too, however good it rates
/// itself (4 m while 100 m off, on a real phone). If
/// the motion sensor says the phone has not moved since the last GPS fix [good] ([stillSince] at or before it, and for
/// at least [stillAtLeast]), [f] says nothing new: it becomes [good]'s spot and accuracy at [f]'s time, so the trail,
/// the live position and the widget stay put. As it came: [stillSince] null (no sensor, no recent readings), or a ride
/// ([ridingMs]).
Fix holdWhenStill(Fix f, {required Fix? good, required DateTime? stillSince}) {
  if (good == null || stillSince == null) return f;
  if ((f.speed ?? 0) >= ridingMs) return f;
  // Moved after the GPS fix: that spot may no longer be where we are.
  if (stillSince.isAfter(good.at)) return f;
  if (f.at.difference(stillSince) < stillAtLeast) return f;
  return f.heldAt(good);
}
