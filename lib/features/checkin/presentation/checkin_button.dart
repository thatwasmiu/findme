import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/checkin/data/checkin_point.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ✅ Check in, above 📷 on the map: round like the other map buttons, gold once today counted, with the streak on a
/// slanted gold tab. Hidden when the build has no check-in service.
class CheckinButton extends ConsumerWidget {
  const CheckinButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(checkinRepositoryProvider) == null) {
      return const SizedBox.shrink();
    }
    final st = ref.watch(checkinControllerProvider);
    final done = st.streak?.today ?? false;
    final days = st.streak?.streak ?? 0;
    return Semantics(
      button: true,
      label: done ? s.checkedInToday(days) : s.checkInHere,
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [softShadow],
            ),
            child: Material(
              color: done ? Palette.gold : Palette.tile,
              shape: CircleBorder(
                side: done
                    ? const BorderSide(color: Palette.goldEdge, width: 2)
                    : softOutline,
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: st.busy
                    ? null
                    : () => ref
                          .read(checkinControllerProvider.notifier)
                          .checkIn(),
                child: SizedBox.square(
                  dimension: 56,
                  child: Center(
                    child: st.busy
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Palette.gold,
                            ),
                          )
                        : Icon(
                            Icons.where_to_vote_rounded,
                            color: done ? Palette.onGold : Palette.gold,
                            size: 28,
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (days > 0)
            Positioned(
              right: -8,
              top: -6,
              child: DecoratedBox(
                decoration: const ShapeDecoration(
                  color: Palette.gold,
                  shape: SlantBorder(
                    side: BorderSide(color: Palette.goldEdge, width: 1.5),
                    slant: 4,
                  ),
                  shadows: [softShadow],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 1, 8, 2),
                  child: Text(
                    '🔥$days',
                    style: const TextStyle(
                      color: Palette.onGold,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The text for a check-in that did not go through.
String checkinProblem(Object e) => switch (e) {
  PointFailed(:final problem) => switch (problem) {
    PointProblem.off => s.locationFailed('off'),
    PointProblem.denied => s.locationNeededForCheckin,
    PointProblem.silent => s.locationFailed('silent'),
    PointProblem.otherAccount => s.checkinOtherAccount,
    PointProblem.upload => s.checkinNotSent,
  },
  _ => s.checkinNotSent,
};
