import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/trail/presentation/date_filter.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/presentation/trips_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The map's top bar (the web's): the name and your last point, four
/// labelled buttons (Chia sẻ, Bạn bè, Chuyến đi, Tài khoản), the date filter
/// and the status line. An icon and a word on each button rather than a bare
/// emoji, so each says what it opens, and one row each, so the bar keeps its
/// shape on a narrow phone instead of wrapping over the map.
class TopBar extends ConsumerWidget {
  const TopBar({
    required this.onShare,
    required this.onFriends,
    required this.onAccount,
    required this.incomingCount,
    super.key,
  });

  final VoidCallback onShare;
  final VoidCallback onFriends;

  /// Opens 👤 Tài khoản: bag & avatar, sign out, delete the account.
  final VoidCallback onAccount;
  final int incomingCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(trailControllerProvider);
    final ctl = ref.read(trailControllerProvider.notifier);
    final now = ref.watch(nowProvider);
    final last = s.track.last;
    final seen = last == null ? '' : ago(last.ts, now: now());
    void flyToLast() {
      final p = last;
      if (p != null) ref.read(flyToProvider.notifier).go(p.lon, p.lat);
    }

    return CardBox(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.place_rounded, size: 22, color: Palette.blue),
              const SizedBox(width: 4),
              const Text(
                'Find Me',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: Palette.ink,
                ),
              ),
              // Your last point: how long ago, and a tap takes the map there.
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: last == null
                      ? null
                      : Pill(
                          label: seen,
                          icon: Icons.my_location_rounded,
                          style: PillStyle.lav,
                          semanticLabel: 'Điểm cuối của bạn, $seen',
                          onTap: flyToLast,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _Action(
                  icon: Icons.share_rounded,
                  label: 'Chia sẻ',
                  semanticLabel: 'Chia sẻ vị trí',
                  primary: true,
                  onTap: onShare,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Action(
                  icon: Icons.people_alt_rounded,
                  label: 'Bạn bè',
                  semanticLabel: incomingCount > 0
                      ? 'Bạn bè, $incomingCount lời mời'
                      : 'Bạn bè',
                  badge: incomingCount,
                  onTap: onFriends,
                ),
              ),
              const SizedBox(width: 6),
              // A folder: the list of trips, apart from the map's 🧳 that starts one.
              Expanded(
                child: _Action(
                  icon: Icons.folder_rounded,
                  label: 'Chuyến đi',
                  semanticLabel: 'Các chuyến đi',
                  onTap: () => TripsSheet.open(context, s.range),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Action(
                  icon: Icons.account_circle_rounded,
                  label: 'Tài khoản',
                  onTap: onAccount,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DateFilter(
            value: s.range,
            onChange: ctl.setRange,
            now: now,
            historyDays: ref.watch(
              friendsControllerProvider.select((f) => f.me?.historyDays),
            ),
          ),
          if (s.loading)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Notice('Đang lần theo dấu chân… 🐾'),
            ),
          if (s.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Notice(s.error!, error: true),
            ),
        ],
      ),
    );
  }
}

/// One of the bar's four buttons: an icon over its name. Chia sẻ, the one
/// most people come for, is the filled blue one.
class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.primary = false,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? semanticLabel;
  final bool primary;

  /// Incoming friend requests, as a red count on the icon.
  final int badge;

  static const _radius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(
      icon,
      size: 22,
      color: primary ? Colors.white : Palette.blueDeep,
    );
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Material(
        color: primary ? Palette.blue : Palette.sand,
        borderRadius: _radius,
        child: InkWell(
          borderRadius: _radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (badge > 0)
                  Badge(
                    label: Text('$badge'),
                    backgroundColor: Palette.rec,
                    textColor: Colors.white,
                    child: glyph,
                  )
                else
                  glyph,
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primary ? Colors.white : Palette.ink,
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
