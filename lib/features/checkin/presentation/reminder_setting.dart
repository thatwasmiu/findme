import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// In 👤: the streak, and the evening reminder (Tắt / 19:00 / 20:00 / 21:00 / 22:00), saved on the check-in service.
class ReminderSetting extends ConsumerStatefulWidget {
  const ReminderSetting({super.key});

  static const hours = [19, 20, 21, 22];

  @override
  ConsumerState<ReminderSetting> createState() => _ReminderSettingState();
}

class _ReminderSettingState extends ConsumerState<ReminderSetting> {
  bool _failed = false;

  Future<void> _set(int? hour) async {
    setState(() => _failed = false);
    try {
      await ref.read(checkinControllerProvider.notifier).setReminder(hour);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(checkinRepositoryProvider) == null) {
      return const SizedBox.shrink();
    }
    final st = ref.watch(checkinControllerProvider).streak;
    final hour = st?.remindHour;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.checkinTitle,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (st != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(s.streakSummary(st.streak, st.best, st.total)),
          ),
        const SizedBox(height: 6),
        Text(s.reminderLabel),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(
              label: s.reminderOff,
              selected: st != null && hour == null,
              onTap: st == null ? null : () => _set(null),
            ),
            for (final h in ReminderSetting.hours)
              Pill(
                label: '$h:00',
                selected: st != null && hour == h,
                onTap: st == null ? null : () => _set(h),
              ),
          ],
        ),
        if (_failed)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Notice(s.reminderNotSaved, error: true),
          ),
      ],
    );
  }
}
