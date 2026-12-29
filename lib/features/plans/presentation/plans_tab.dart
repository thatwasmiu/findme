import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/menu_row.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plan_stop_sheet.dart';
import 'package:findme/features/plans/presentation/plans_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kế hoạch: your plans, a row each. A tap opens one: show it on the map, rename, delete, put its stops in order. Stops
/// are added by long-pressing the map.
class PlansTab extends ConsumerStatefulWidget {
  const PlansTab({super.key});

  @override
  ConsumerState<PlansTab> createState() => _PlansTabState();
}

class _PlansTabState extends ConsumerState<PlansTab> {
  PlansController get _ctrl => ref.read(plansControllerProvider.notifier);

  Future<String?> _ask(String title, String initial) {
    var typed = initial;
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: typed,
          onChanged: (v) => typed = v,
          maxLength: planNameMax,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, typed.trim()),
            child: Text(s.save),
          ),
        ],
      ),
    );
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

  Future<void> _create() async {
    final name = await _ask(s.planName, s.newPlanName);
    if (name != null) _ctrl.create(name.isEmpty ? s.newPlanName : name);
  }

  /// Shows the plan and takes the map to the stop.
  void _goTo(Plan p, PlanStop stop) {
    _ctrl.show(p.id);
    ref.read(flyToProvider.notifier).go(stop.lon, stop.lat);
    Navigator.maybePop(context);
  }

  /// Shows the plan with all its stops in view.
  void _overview(Plan p) {
    _ctrl.show(p.id);
    ref.read(fitToProvider.notifier).all([
      for (final stop in p.stops) (stop.lon, stop.lat),
    ]);
    Navigator.maybePop(context);
  }

  /// One plan in a sheet of its own; it closes with the thing to do next, if any.
  Future<void> _open(Plan p) async {
    final then = await openSetting<VoidCallback>(
      context,
      icon: Icons.push_pin_rounded,
      title: p.name,
      child: _PlanDetails(
        id: p.id,
        onRename: () => _rename(p),
        onDelete: () => _delete(p),
        onOverview: _overview,
        onGo: (stop) => _goTo(p, stop),
      ),
    );
    if (mounted) then?.call();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(plansControllerProvider);
    return ListView(
      padding: const EdgeInsets.only(top: 14),
      children: [
        Pill(
          label: s.newPlan,
          icon: Icons.add_rounded,
          style: PillStyle.on,
          onTap: _create,
        ),
        if (st.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Notice(planProblem(st.error!), error: true),
          ),
        const SizedBox(height: 20),
        if (st.plans.isEmpty)
          Notice(s.noPlansYet)
        else
          MenuPanel(
            children: [
              for (final p in st.plans)
                MenuRow(
                  title: p.name,
                  subtitle: _summary(p, waiting: st.waiting(p.id)),
                  value: st.open == p.id ? s.planHide : '',
                  onTap: () => _open(p),
                ),
            ],
          ),
        const SizedBox(height: 12),
        Notice(s.planHowToAdd),
        const SizedBox(height: 16),
      ],
    );
  }
}

String _summary(Plan p, {required bool waiting}) => [
  s.planSummary(p.stops.length, p.days),
  if (waiting) s.planNotSynced,
].join(' · ');

/// A plan's stops by day and what can be done with it, kept up to date while it is open.
class _PlanDetails extends ConsumerWidget {
  const _PlanDetails({
    required this.id,
    required this.onRename,
    required this.onDelete,
    required this.onOverview,
    required this.onGo,
  });

  final String id;
  final void Function(Plan) onOverview;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final void Function(PlanStop) onGo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(plansControllerProvider);
    final ctrl = ref.read(plansControllerProvider.notifier);
    final plan = st.plans.where((p) => p.id == id).firstOrNull;
    if (plan == null) return Notice(s.noPlansYet); // deleted on another device
    final shown = st.open == id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _summary(plan, waiting: st.waiting(id)),
          style: TextStyle(color: Palette.muted),
        ),
        const SizedBox(height: 12),
        if (plan.stops.isEmpty)
          Notice(s.planHowToAdd)
        else
          Pill(
            label: s.planOverview,
            icon: Icons.map_rounded,
            style: PillStyle.on,
            onTap: () => Navigator.pop(context, () => onOverview(plan)),
          ),
        if (st.error != null) ...[
          const SizedBox(height: 12),
          Notice(planProblem(st.error!), error: true),
        ],
        for (final (day, stops) in plan.byDay) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Text(
              s.planDay(day),
              style: TextStyle(
                color: dayGold(day),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SoftCard(
            child: Column(
              children: [
                for (final stop in stops)
                  _StopRow(
                    text:
                        '${plan.numberOf(stop.id)}. ${stop.name}'
                        '${stop.time == null ? '' : ' · ${stop.time}'}',
                    onGo: () => Navigator.pop(context, () => onGo(stop)),
                    onMove: (by) => ctrl.moveStop(id, stop.id, by),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        MenuPanel(
          children: [
            if (shown)
              MenuRow(
                icon: Icons.visibility_off_rounded,
                title: s.planOff,
                arrow: false,
                onTap: () => ctrl.show(null),
              ),
            MenuRow(
              icon: Icons.edit_rounded,
              title: s.rename,
              arrow: false,
              onTap: () => Navigator.pop(context, onRename),
            ),
            MenuRow(
              icon: Icons.delete_outline_rounded,
              title: s.delete,
              danger: true,
              arrow: false,
              onTap: () => Navigator.pop(context, onDelete),
            ),
          ],
        ),
      ],
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.text,
    required this.onGo,
    required this.onMove,
  });

  final String text;
  final VoidCallback onGo;
  final void Function(int) onMove;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: InkWell(
          onTap: onGo,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Text(text),
          ),
        ),
      ),
      IconButton(
        tooltip: s.planMoveEarlier,
        icon: const Icon(Icons.arrow_upward_rounded, size: 18),
        onPressed: () => onMove(-1),
      ),
      IconButton(
        tooltip: s.planMoveLater,
        icon: const Icon(Icons.arrow_downward_rounded, size: 18),
        onPressed: () => onMove(1),
      ),
    ],
  );
}
