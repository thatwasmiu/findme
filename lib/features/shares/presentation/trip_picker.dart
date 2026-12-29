import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';

/// With more trips than this, the gallery gets a search box.
const searchFrom = 6;

/// The trips a link shows, picked from a gallery: one card per trip, the
/// running one first, then the newest. Tap a card to pick it or drop it;
/// "Xong" hands the picked ids back. Many trips stay one tap away instead of
/// a long list of checkboxes in the Chia sẻ panel.
class TripPicker extends StatefulWidget {
  const TripPicker({required this.trips, required this.picked, super.key});

  final List<TripView> trips;

  /// The ids picked so far.
  final List<String> picked;

  /// The picked ids, or null when closed without "Xong".
  static Future<List<String>?> open(
    BuildContext context, {
    required List<TripView> trips,
    required List<String> picked,
  }) => showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    routeSettings: Screen.tripPicker.route,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.85,
      child: TripPicker(trips: trips, picked: picked),
    ),
  );

  @override
  State<TripPicker> createState() => _TripPickerState();
}

class _TripPickerState extends State<TripPicker> {
  late final Set<String> _picked = {...widget.picked};
  late final List<TripView> _sorted = sortTrips(widget.trips);
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final t in _sorted)
        if (q.isEmpty || t.name.toLowerCase().contains(q)) t,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        18,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.pickTrips,
                  style: TextStyle(
                    color: Palette.ink,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    fontSize: 20,
                    shadows: [
                      Shadow(
                        color: Palette.wordShadow,
                        offset: const Offset(3, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Pill(
                label: '✕',
                semanticLabel: s.close,
                onTap: () => Navigator.maybePop(context),
              ),
            ],
          ),
          if (widget.trips.length > searchFrom)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                key: const Key('trip-search'),
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: s.searchTrips,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Expanded(child: _grid(shown)),
          const SizedBox(height: 12),
          Row(
            children: [
              if (_picked.isNotEmpty)
                Pill(
                  label: s.unpickAll,
                  style: PillStyle.ghost,
                  onTap: () => setState(_picked.clear),
                ),
              const Spacer(),
              Pill(
                label: _picked.isEmpty
                    ? s.done
                    : '${s.done} · ${_picked.length}',
                icon: Icons.check_rounded,
                style: PillStyle.on,
                onTap: () => Navigator.of(context).pop([
                  for (final t in _sorted)
                    if (_picked.contains(t.id)) t.id,
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _grid(List<TripView> shown) {
    if (shown.isEmpty) {
      return Align(
        alignment: Alignment.topCenter,
        child: Notice(s.noTripsMatch),
      );
    }
    return GridView.builder(
      gridDelegate: _cards,
      itemCount: shown.length,
      itemBuilder: (_, i) {
        final t = shown[i];
        return _TripCard(
          trip: t,
          picked: _picked.contains(t.id),
          onTap: () => setState(() {
            if (!_picked.remove(t.id)) _picked.add(t.id);
          }),
        );
      },
    );
  }
}

/// Two cards a row on a phone, more on a wide screen.
const _cards = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 220,
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  childAspectRatio: 1.3,
);

/// The running trip first, then the newest start first.
List<TripView> sortTrips(List<TripView> trips) {
  final out = [...trips];
  out.sort((a, b) {
    if (a.running != b.running) return a.running ? -1 : 1;
    return b.from.compareTo(a.from);
  });
  return out;
}

/// "Đang đi", "02/12 → 05/12", or "02/12 →" for an open trip.
String tripDays(TripView t) {
  if (t.running) return s.onTrip;
  final from = dm(ymd(t.from.toLocal()));
  final until = t.until;
  return until == null ? '$from →' : '$from → ${dm(ymd(until.toLocal()))}';
}

/// One trip in the gallery: a slanted panel, gold with a tick once picked.
class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.trip,
    required this.picked,
    required this.onTap,
  });

  final TripView trip;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = picked ? Palette.onGold : Palette.ink;
    final Color days;
    if (picked) {
      days = Palette.onGold;
    } else {
      days = trip.running ? Palette.accent : Palette.muted;
    }
    return Semantics(
      button: true,
      selected: picked,
      label: '${trip.name}, ${tripDays(trip)}',
      excludeSemantics: true,
      child: Material(
        color: picked ? Palette.gold : Palette.tile,
        shape: QuadBorder(side: softOutline),
        child: InkWell(
          customBorder: const QuadBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.luggage_rounded, color: ink, size: 22),
                    const Spacer(),
                    Icon(
                      picked
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: ink,
                      size: 22,
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  trip.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tripDays(trip),
                  style: TextStyle(
                    color: days,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
