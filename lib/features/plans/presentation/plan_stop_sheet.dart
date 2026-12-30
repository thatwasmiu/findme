import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plans_controller.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The words for a plan problem the controller reports.
String planProblem(String code) => switch (code) {
  'limit' => s.planLimit,
  'stops' => s.planStopsFull,
  _ => s.cantDoTryAgain,
};

/// A stop of a plan, on the map's card: a new one ([at], moved by tapping the map), or one you tapped ([stopId]).
class PlanStopSheet extends ConsumerStatefulWidget {
  const PlanStopSheet.add({
    required Spot this.at,
    required this.onClose,
    this.stops = const [],
    super.key,
  }) : planId = null,
       stopId = null;

  const PlanStopSheet.edit({
    required String this.planId,
    required String this.stopId,
    required this.onClose,
    super.key,
  }) : at = null,
       stops = const [];

  final Spot? at;
  final String? planId;
  final String? stopId;

  /// Your stops with names: a spot close to one takes its name, no need to ask the server.
  final List<Stop> stops;
  final VoidCallback onClose;

  @override
  ConsumerState<PlanStopSheet> createState() => _PlanStopSheetState();
}

/// The plan a new stop goes into: an existing one, or a new one with this name.
const _newPlan = '';

class _PlanStopSheetState extends ConsumerState<PlanStopSheet> {
  final _name = TextEditingController();
  final _note = TextEditingController();
  final _planName = TextEditingController();
  bool _typed = false; // typing first wins over a late place name
  bool _naming = false;
  String _plan = _newPlan;
  int _day = 1;
  String? _time;

  bool get _adding => widget.at != null;
  PlansController get _ctrl => ref.read(plansControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    final st = ref.read(plansControllerProvider);
    if (_adding) {
      final p = st.openPlan ?? st.plans.firstOrNull;
      _plan = p?.id ?? _newPlan;
      _day = p?.days ?? 1;
      _planName.text = s.newPlanName;
      unawaited(_findName());
    } else {
      final stop = _stop(st);
      _name.text = stop?.name ?? '';
      _note.text = stop?.note ?? '';
      _day = stop?.day ?? 1;
      _time = stop?.time;
    }
  }

  @override
  void didUpdateWidget(PlanStopSheet old) {
    super.didUpdateWidget(old);
    if (_adding && widget.at != old.at && !_typed) unawaited(_findName());
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _planName.dispose();
    super.dispose();
  }

  PlanStop? _stop(PlansState st) => st
      .byId(widget.planId ?? '')
      ?.stops
      .where((x) => x.id == widget.stopId)
      .firstOrNull;

  Future<void> _findName() async {
    final at = widget.at!;
    final near = nameNear(widget.stops, at.lat, at.lon);
    if (near.isNotEmpty) {
      _naming = false; // an earlier spot may still be asking
      _name.text = near;
      return;
    }
    _name.clear(); // the name of the spot before
    setState(() => _naming = true);
    final found = await ref
        .read(pinsRepositoryProvider)
        .placeName(at.lat, at.lon);
    // Moved on meanwhile: the new spot asks for itself.
    if (!mounted || at != widget.at) return;
    setState(() {
      _naming = false;
      if (!_typed) _name.text = found;
    });
  }

  String get _stopName {
    final n = _name.text.trim();
    return n.isEmpty ? s.planStopDefaultName : n;
  }

  Future<void> _pickTime() async {
    final parts = _time?.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: parts == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (picked != null && mounted) {
      setState(() => _time = hhmmOf(picked.hour, picked.minute));
    }
  }

  void _add() {
    final at = widget.at!;
    var planId = _plan;
    if (planId == _newPlan) {
      final name = _planName.text.trim();
      final p = _ctrl.create(name.isEmpty ? s.newPlanName : name);
      if (p == null) return; // over the limit: the card says so
      planId = p.id;
    }
    final stop = PlanStop(
      id: newPlanId(),
      lat: at.lat,
      lon: at.lon,
      name: _stopName,
      day: _day,
      time: _time,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    if (_ctrl.addStop(planId, stop)) widget.onClose();
  }

  void _save(PlanStop old) {
    final next = PlanStop(
      id: old.id,
      lat: old.lat,
      lon: old.lon,
      name: _stopName,
      day: _day,
      time: _time,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    _ctrl.updateStop(widget.planId!, next);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(plansControllerProvider);
    final stop = _adding ? null : _stop(st);
    // The stop was deleted elsewhere (the plans list, another phone): nothing to show.
    if (!_adding && stop == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onClose());
      return const SizedBox.shrink();
    }
    final plan = _adding ? st.byId(_plan) : st.byId(widget.planId!);
    final number = stop == null ? 0 : plan!.numberOf(stop.id);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.5,
      ),
      child: CardBox(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _adding
                          ? s.addToPlan
                          : '${plan!.name} · ${s.planStopNumber(number)}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Pill(
                    label: '✕',
                    style: PillStyle.ghost,
                    semanticLabel: s.close,
                    onTap: widget.onClose,
                  ),
                ],
              ),
              if (_adding) ...[
                Text(
                  s.planTapToMove,
                  style: TextStyle(fontSize: 13, color: Palette.muted),
                ),
                DropdownButton<String>(
                  key: const Key('planPick'),
                  isExpanded: true,
                  value: _plan,
                  dropdownColor: Palette.panelDeep,
                  items: [
                    for (final p in st.plans)
                      DropdownMenuItem(value: p.id, child: Text(p.name)),
                    DropdownMenuItem(
                      value: _newPlan,
                      child: Text(s.newPlanOption),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    _plan = v ?? _newPlan;
                    _day = st.byId(_plan)?.days ?? 1;
                  }),
                ),
                if (_plan == _newPlan)
                  TextField(
                    key: const Key('newPlanName'),
                    controller: _planName,
                    maxLength: planNameMax,
                    decoration: InputDecoration(
                      labelText: s.planName,
                      counterText: '',
                    ),
                  ),
              ],
              TextField(
                key: const Key('planStopName'),
                controller: _name,
                maxLength: stopNameMax,
                onChanged: (_) => _typed = true,
                decoration: InputDecoration(
                  hintText: _naming ? s.findingPlaceName : s.planStopNameHint,
                  counterText: '',
                ),
              ),
              Row(
                children: [
                  Pill(
                    label: '−',
                    style: PillStyle.lav,
                    semanticLabel: s.planDayEarlier,
                    onTap: _day > 1 ? () => setState(() => _day--) : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      s.planDay(_day),
                      key: const Key('planDay'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Pill(
                    label: '+',
                    style: PillStyle.lav,
                    semanticLabel: s.planDayLater,
                    onTap: _day < maxPlanDays
                        ? () => setState(() => _day++)
                        : null,
                  ),
                  const Spacer(),
                  Pill(
                    label: _time ?? s.planAddTime,
                    icon: Icons.schedule_rounded,
                    style: PillStyle.lav,
                    onTap: _pickTime,
                  ),
                  if (_time != null)
                    Pill(
                      label: '✕',
                      style: PillStyle.ghost,
                      semanticLabel: s.planClearTime,
                      onTap: () => setState(() => _time = null),
                    ),
                ],
              ),
              TextField(
                key: const Key('planStopNote'),
                controller: _note,
                maxLength: stopNoteMax,
                decoration: InputDecoration(
                  hintText: s.noteHint,
                  counterText: '',
                ),
              ),
              if (_adding)
                Pill(label: s.addToPlan, style: PillStyle.on, onTap: _add)
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill(
                      label: s.save,
                      style: PillStyle.on,
                      onTap: () => _save(stop!),
                    ),
                    Pill(
                      label: s.planMoveEarlier,
                      style: PillStyle.lav,
                      onTap: () => _ctrl.moveStop(widget.planId!, stop!.id, -1),
                    ),
                    Pill(
                      label: s.planMoveLater,
                      style: PillStyle.lav,
                      onTap: () => _ctrl.moveStop(widget.planId!, stop!.id, 1),
                    ),
                    Pill(
                      label: s.planRemoveStop,
                      style: PillStyle.ghost,
                      onTap: () {
                        _ctrl.removeStop(widget.planId!, stop!.id);
                        widget.onClose();
                      },
                    ),
                  ],
                ),
              if (st.error != null) Notice(planProblem(st.error!), error: true),
            ],
          ),
        ),
      ),
    );
  }
}
