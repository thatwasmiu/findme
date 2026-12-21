import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plan_stop_sheet.dart';
import 'package:findme/features/plans/presentation/plans_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kế hoạch: your plans. Show one on the map, rename, delete, put its stops in order; stops are added by
/// long-pressing the map.
class PlansTab extends ConsumerStatefulWidget {
  const PlansTab({super.key});

  @override
  ConsumerState<PlansTab> createState() => _PlansTabState();
}

class _PlansTabState extends ConsumerState<PlansTab> {
  late final _name = TextEditingController(text: s.newPlanName);

  PlansController get _ctrl => ref.read(plansControllerProvider.notifier);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<String?> _ask(String title, String initial) async {
    final c = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          maxLength: planNameMax,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: Text(s.save),
          ),
        ],
      ),
    );
    c.dispose();
    return name;
  }

  Future<void> _rename(Plan p) async {
    final name = await _ask(s.rename, p.name);
    if (name != null && name.isNotEmpty && name != p.name) {
      _ctrl.rename(p.id, name);
    }
  }

  Future<void> _delete(Plan p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text(s.deletePlanConfirm(p.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (ok ?? false) _ctrl.delete(p.id);
  }

  void _create() {
    final name = _name.text.trim();
    if (_ctrl.create(name.isEmpty ? s.newPlanName : name) != null) {
      _name.text = s.newPlanName;
    }
  }

  /// Shows the plan and takes the map to the stop.
  void _goTo(Plan p, PlanStop stop) {
    _ctrl.show(p.id);
    ref.read(flyToProvider.notifier).go(stop.lon, stop.lat);
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(plansControllerProvider);
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        for (final p in st.plans)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _PlanCard(
              plan: p,
              shown: st.open == p.id,
              waiting: st.waiting(p.id),
              onShow: () => _ctrl.show(st.open == p.id ? null : p.id),
              onRename: () => _rename(p),
              onDelete: () => _delete(p),
              onMove: (stop, by) => _ctrl.moveStop(p.id, stop.id, by),
              onGo: (stop) => _goTo(p, stop),
            ),
          ),
        if (st.plans.isEmpty) Notice(s.noPlansYet),
        Notice(s.planHowToAdd),
        const SizedBox(height: 8),
        TextField(
          key: const Key('planName'),
          controller: _name,
          maxLength: planNameMax,
          decoration: InputDecoration(labelText: s.planName),
        ),
        Pill(label: s.newPlan, style: PillStyle.on, onTap: _create),
        if (st.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Notice(planProblem(st.error!), error: true),
          ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.shown,
    required this.waiting,
    required this.onShow,
    required this.onRename,
    required this.onDelete,
    required this.onMove,
    required this.onGo,
  });

  final Plan plan;
  final bool shown;
  final bool waiting;
  final VoidCallback onShow;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final void Function(PlanStop, int) onMove;
  final void Function(PlanStop) onGo;

  @override
  Widget build(BuildContext context) => CardBox(
    tab: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(plan.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(
          [
            s.planSummary(plan.stops.length, plan.days),
            if (waiting) s.planNotSynced,
          ].join(' · '),
          style: const TextStyle(color: Palette.muted),
        ),
        for (final (day, stops) in plan.byDay) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              s.planDay(day),
              style: TextStyle(
                color: dayGold(day),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (final stop in stops)
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => onGo(stop),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '${plan.numberOf(stop.id)}. ${stop.name}'
                        '${stop.time == null ? '' : ' · ${stop.time}'}',
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: s.planMoveEarlier,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                  onPressed: () => onMove(stop, -1),
                ),
                IconButton(
                  tooltip: s.planMoveLater,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                  onPressed: () => onMove(stop, 1),
                ),
              ],
            ),
        ],
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Pill(
                label: shown ? s.planHide : s.planShow,
                icon: Icons.map_rounded,
                compact: true,
                style: PillStyle.lav,
                selected: shown,
                onTap: onShow,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Pill(
                label: s.rename,
                icon: Icons.edit_rounded,
                compact: true,
                style: PillStyle.lav,
                onTap: onRename,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Pill(
                label: s.delete,
                icon: Icons.delete_outline_rounded,
                compact: true,
                style: PillStyle.danger,
                onTap: onDelete,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
