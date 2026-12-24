import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:flutter/material.dart';

/// The days on the map: one sunken track with a segment for each preset, plus 📅 for a picked range (the web's
/// DateFilter.tsx), which then shows its dates. At most 31 days: the server refuses more.
class DateFilter extends StatefulWidget {
  const DateFilter({
    required this.value,
    required this.onChange,
    super.key,
    this.now,
    this.historyDays,
  });

  /// The plan's history limit (GET /me): older days cannot be picked.
  final int? historyDays;
  final DateRange value;
  final ValueChanged<DateRange> onChange;
  final DateTime Function()? now;

  @override
  State<DateFilter> createState() => _DateFilterState();
}

class _DateFilterState extends State<DateFilter> {
  /// The preset shown, or null for picked dates. Read off the range, so the bar still says the right days when it
  /// comes back after a replay.
  late Preset? _active = _presetOf(widget.value);

  Preset? _presetOf(DateRange r) {
    final from = DateTime.parse(r.from);
    final to = DateTime.parse(r.to).toLocal();
    for (final p in Preset.values) {
      final want = presetRange(p, _now());
      if (from.isAtSameMomentAs(DateTime.parse(want.from)) &&
          DateUtils.isSameDay(to, DateTime.parse(want.to).toLocal())) {
        return p;
      }
    }
    return null;
  }

  /// The picked dates: "24/12", or "20/12 – 24/12".
  String _dates() {
    final from = dm(ymd(DateTime.parse(widget.value.from)));
    final to = dm(ymd(DateTime.parse(widget.value.to)));
    return from == to ? from : '$from – $to';
  }

  DateTime _now() => (widget.now ?? DateTime.now)();

  Future<void> _pick() async {
    final from = DateTime.parse(widget.value.from).toLocal();
    final to = DateTime.parse(widget.value.to).toLocal();
    final first = oldestDay(widget.historyDays, _now()) ?? DateTime(2020);
    DateTime atLeast(DateTime d) => d.isBefore(first) ? first : d;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: _now(),
      initialDateRange: DateTimeRange(
        start: atLeast(DateUtils.dateOnly(from)),
        end: atLeast(DateUtils.dateOnly(to.isAfter(_now()) ? _now() : to)),
      ),
      helpText: s.pickDates,
      saveText: s.done,
    );
    if (picked == null) return;
    setState(() => _active = null);
    widget.onChange(customRange(ymd(picked.start), ymd(picked.end)));
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      color: Palette.field,
      shape: SlantBorder(side: softOutline),
    ),
    child: Row(
      children: [
        for (final p in Preset.values)
          Expanded(
            flex: p == Preset.yesterday ? 9 : 8,
            child: _Segment(
              label: p.label,
              selected: _active == p,
              onTap: () {
                setState(() => _active = p);
                widget.onChange(presetRange(p, _now()));
              },
            ),
          ),
        Expanded(
          flex: _active == null ? 13 : 5,
          child: _Segment(
            label: _active == null ? _dates() : '',
            icon: Icons.calendar_month_rounded,
            selected: _active == null,
            semanticLabel: _active == null
                ? '${s.pickDates}, ${_dates()}'
                : s.pickDates,
            onTap: _pick,
          ),
        ),
      ],
    ),
  );
}

/// One choice in the track: bare words, and a raised tile with a gold rim on the chosen one.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.semanticLabel,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Palette.accent : Palette.ink;
    final shape = SlantBorder(
      side: selected
          ? const BorderSide(color: Palette.gold, width: 2)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Material(
        color: selected ? Palette.tile : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null)
                      Icon(icon, size: 20, color: Palette.accent),
                    if (icon != null && label.isNotEmpty)
                      const SizedBox(width: 5),
                    if (label.isNotEmpty)
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w900
                              : FontWeight.w700,
                          color: fg,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
