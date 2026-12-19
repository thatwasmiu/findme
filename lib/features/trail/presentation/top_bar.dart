import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/trail/presentation/date_filter.dart';
import 'package:findme/features/trail/presentation/furr_spot.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/presentation/trips_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The map's top bar (the web's): the name and where Furr stands, four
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
    final st = ref.watch(trailControllerProvider);
    final ctl = ref.read(trailControllerProvider.notifier);
    final now = ref.watch(nowProvider);
    // The phone's position, else your last saved point.
    final spot = ref.watch(furrSpotProvider);
    final last = spot?.point;
    final seen = last == null ? '' : ago(last.ts, now: now());
    void flyToLast() {
      final p = last;
      if (p != null) ref.read(flyToProvider.notifier).go(p.lon, p.lat);
    }

    return CardBox(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const _Badge(),
              const SizedBox(width: 10),
              const Text(
                'Find Me',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  fontSize: 19,
                  color: Palette.ink,
                  shadows: [Shadow(color: Palette.edge, offset: Offset(3, 3))],
                ),
              ),
              // Where Furr stands: how long ago, and a tap takes the map there.
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: last == null
                      ? null
                      : Pill(
                          label: seen,
                          icon: Icons.my_location_rounded,
                          style: PillStyle.lav,
                          semanticLabel: spot?.now ?? false
                              ? s.yourLocationSeen(seen)
                              : s.yourLastPointSeen(seen),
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
                  label: s.share,
                  semanticLabel: s.shareLocation,
                  primary: true,
                  onTap: onShare,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Action(
                  icon: Icons.people_alt_rounded,
                  label: s.friends,
                  semanticLabel: incomingCount > 0
                      ? s.friendsWithRequests(incomingCount)
                      : s.friends,
                  badge: incomingCount,
                  onTap: onFriends,
                ),
              ),
              const SizedBox(width: 6),
              // A folder: the list of trips, apart from the map's 🧳 that starts one.
              Expanded(
                child: _Action(
                  icon: Icons.folder_rounded,
                  label: s.trip,
                  semanticLabel: s.trips,
                  onTap: () => TripsSheet.open(context, st.range),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Action(
                  icon: Icons.account_circle_rounded,
                  label: s.account,
                  onTap: onAccount,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DateFilter(
            value: st.range,
            onChange: ctl.setRange,
            now: now,
            historyDays: ref.watch(
              friendsControllerProvider.select((f) => f.me?.historyDays),
            ),
          ),
          if (st.loading)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Notice(s.followingPawPrints),
            ),
          if (st.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Notice(st.error!, error: true),
            ),
        ],
      ),
    );
  }
}

/// One of the bar's four buttons: an icon over its name, on a slanted tile.
/// Chia sẻ, the one most people come for, is the gold one.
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

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Palette.onGold : Palette.ink;
    final rim = primary ? Palette.goldEdge : Palette.edge;
    final glyph = Icon(
      icon,
      size: 22,
      color: primary ? Palette.onGold : Colors.white,
    );
    final shape = SlantBorder(side: BorderSide(color: rim, width: 2), slant: 8);
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: DecoratedBox(
        // The hard drop under the tile, so it looks pressable.
        decoration: ShapeDecoration(
          shape: const SlantBorder(slant: 8),
          shadows: [BoxShadow(color: rim, offset: const Offset(3, 4))],
        ),
        child: Material(
          color: primary ? Palette.gold : Palette.tile,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 7, 4, 6),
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
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Furr's face in a gold frame, tipped a little, the panel's badge beside the
/// name (like a player portrait in a game).
class _Badge extends StatelessWidget {
  const _Badge();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: -0.1,
      child: Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.all(Radius.circular(2)),
          border: Border.fromBorderSide(
            BorderSide(color: Palette.gold, width: 2),
          ),
          boxShadow: [
            BoxShadow(color: Palette.edge, spreadRadius: 2),
            BoxShadow(
              color: Palette.edge,
              offset: Offset(3, 4),
              spreadRadius: 2,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/images/furr_tiger.webp',
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.4),
        ),
      ),
    ),
  );
}
