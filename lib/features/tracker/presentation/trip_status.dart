import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "12,4", "4,8", "0": one decimal under 10, where it says something.
String _number(double v) =>
    v == 0 ? '0' : s.decimal(v.toStringAsFixed(v < 9.95 ? 1 : 0));

/// "32", "4,8": a speed in km/h without its unit; "–" when unknown.
String kmhNumber(double? ms) => ms == null ? '–' : _number(ms * 3.6);

/// "32 km/h", or "–" when unknown.
String kmh(double? ms) => ms == null ? '–' : '${kmhNumber(ms)} km/h';

/// "0,85 km", "12,4 km", "312 km".
String kmText(double metres) {
  final km = metres / 1000;
  if (km == 0) return '0 km';
  return '${s.decimal(km.toStringAsFixed(km < 9.995
      ? 2
      : km < 99.95
      ? 1
      : 0))} km';
}

/// "4:05", "1:20:07".
String clockText(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final m = two(d.inMinutes % 60);
  final sec = two(d.inSeconds % 60);
  return d.inHours > 0 ? '${d.inHours}:$m:$sec' : '${d.inMinutes % 60}:$sec';
}

/// Whether the trip's numbers are open on the map. Folded to start with: on a small phone the map matters more.
final tripNumbersOpenProvider = NotifierProvider<TripNumbersOpen, bool>(
  TripNumbersOpen.new,
);

class TripNumbersOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

/// While a trip runs: one short line under the top bar, the speed now and how far. A tap opens it to how long, the
/// average and the top speed too; another folds it. Nothing without a trip. Only this phone sees it.
class TripStatus extends ConsumerWidget {
  const TripStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meter = ref.watch(trackerControllerProvider.select((t) => t.meter));
    return meter == null ? const SizedBox.shrink() : _Panel(meter);
  }
}

class _Panel extends ConsumerStatefulWidget {
  const _Panel(this.meter);

  final TripMeter meter;

  @override
  ConsumerState<_Panel> createState() => _PanelState();
}

class _PanelState extends ConsumerState<_Panel> {
  /// Keeps the clock running, and takes the speed to 0 once the fixes stop.
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.meter;
    final now = ref.watch(trackerClockProvider)();
    final speed = m.speedAt(now);
    final open = ref.watch(tripNumbersOpenProvider);
    return Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: Semantics(
        button: true,
        expanded: open,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: ref.read(tripNumbersOpenProvider.notifier).toggle,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              gradient: panelGradient,
              shape: panelShape,
              shadows: panelShadows,
            ),
            child: open ? _full(m, now, speed) : _line(m, speed),
          ),
        ),
      ),
    );
  }

  Widget _line(TripMeter m, double? speed) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          kmh(speed),
          semanticsLabel: '${s.tripSpeed}: ${kmh(speed)}',
          style: _lineStyle(Palette.accent),
        ),
        const SizedBox(width: 10),
        Text(
          kmText(m.metres),
          semanticsLabel: '${s.tripDistance}: ${kmText(m.metres)}',
          style: _lineStyle(Palette.ink),
        ),
        const SizedBox(width: 2),
        Icon(Icons.expand_more_rounded, size: 20, color: Palette.muted),
      ],
    ),
  );

  static TextStyle _lineStyle(Color color) => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w900,
    fontStyle: FontStyle.italic,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  Widget _full(TripMeter m, DateTime now, double? speed) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 12, 6, 10),
    child: IntrinsicHeight(
      child: Row(
        children: [
          Semantics(
            label: '${s.tripSpeed}: ${kmh(speed)}',
            excludeSemantics: true,
            child: _Speed(kmhNumber(speed)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TripNumbers(meter: m, elapsed: m.elapsed(now), columns: 2),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Icon(
              Icons.expand_less_rounded,
              size: 20,
              color: Palette.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The speed now, dark on a slanted gold plate.
class _Speed extends StatelessWidget {
  const _Speed(this.number);

  final String number;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: Palette.gold,
      shape: SlantBorder(
        side: BorderSide(color: Palette.goldEdge, width: 2),
        slant: 8,
      ),
    ),
    child: SizedBox(
      width: 82,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              child: Text(
                number,
                style: TextStyle(
                  fontSize: 32,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  color: Palette.onGold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Text(
              'km/h',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                fontStyle: FontStyle.italic,
                color: Palette.onGold,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// How far, how long, the average on the move and the top speed, [columns] to a row: 2 on the map, 4 in the trips
/// list.
class TripNumbers extends StatelessWidget {
  const TripNumbers({
    required this.meter,
    required this.elapsed,
    required this.columns,
    super.key,
  });

  final TripMeter meter;
  final Duration elapsed;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final cells = [
      _Cell(s.tripDistance, kmText(meter.metres)),
      _Cell(s.tripTime, clockText(elapsed)),
      _Cell(s.tripAverage, kmh(meter.averageMs)),
      _Cell(s.tripTop, kmh(meter.peakMs)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < cells.length; i += columns) ...[
          if (i > 0) const SizedBox(height: 4),
          Row(
            children: [
              for (var j = i; j < i + columns; j++) ...[
                if (j > i) const SizedBox(width: 8),
                Expanded(child: cells[j]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: $value',
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: Palette.muted,
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 15,
              height: 1.25,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
              color: Palette.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}
