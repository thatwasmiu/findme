import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/looks/presentation/furr_picture.dart';
import 'package:findme/features/trail/presentation/date_filter.dart';
import 'package:findme/features/trail/presentation/furr_spot.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/presentation/trips_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The map's menu: Ferr and when you were last seen, the gold Chia sẻ, three
/// tiles that open a page (Bạn bè, Chuyến đi, Tài khoản) and, apart from them
/// in a sunken track, the days shown on the map. Buttons that open something
/// and the choice of days look different on purpose, and every word keeps its
/// whole tile, so nothing is cut on a narrow phone or with large text.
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

    // Larger text grows the words up to a fifth; past that they would only be
    // squeezed back into their tiles.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: CardBox(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // Ferr, the name and how long ago: a tap takes the map there.
                Expanded(
                  child: _Brand(
                    seen: seen,
                    semanticLabel: last == null
                        ? null
                        : spot?.now ?? false
                        ? s.yourLocationSeen(seen)
                        : s.yourLastPointSeen(seen),
                    onTap: last == null ? null : flyToLast,
                  ),
                ),
                const SizedBox(width: 8),
                _Action(
                  icon: Icons.share_rounded,
                  label: s.share,
                  semanticLabel: s.shareLocation,
                  primary: true,
                  onTap: onShare,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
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
                const SizedBox(width: 7),
                // A route: the list of trips, apart from the map's 🧳 that starts one.
                Expanded(
                  child: _Action(
                    icon: Icons.route_rounded,
                    label: s.trip,
                    semanticLabel: s.trips,
                    onTap: () => TripsSheet.open(context, st.range),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _Action(
                    icon: Icons.account_circle_rounded,
                    label: s.account,
                    onTap: onAccount,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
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
      ),
    );
  }
}

/// Ferr's face, the name and, under it, when you were last seen.
class _Brand extends StatelessWidget {
  const _Brand({required this.seen, this.semanticLabel, this.onTap});

  /// "12 phút trước"; empty while there is no spot.
  final String seen;
  final String? semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: semanticLabel,
    excludeSemantics: semanticLabel != null,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Row(
          children: [
            const SizedBox(width: 4),
            const _Badge(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Find Me',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        fontSize: 19,
                        height: 1.2,
                        color: Palette.ink,
                        shadows: [
                          Shadow(
                            color: Palette.wordShadow,
                            offset: const Offset(2, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (seen.isNotEmpty)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.my_location_rounded,
                            size: 14,
                            color: Palette.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            seen,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One of the menu's buttons on a slanted tile, 46 px tall: the icon beside
/// its name, or over it on a taller tile when the phone's text is large. Chia sẻ, the one most
/// people come for, is the gold one.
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
    final rim = primary ? Palette.goldEdge : Palette.edge;
    Widget glyph = Icon(
      icon,
      size: primary ? 22 : 20,
      color: primary ? Palette.onGold : Palette.accent,
    );
    if (badge > 0) {
      glyph = Badge(
        label: Text('$badge'),
        backgroundColor: Palette.rec,
        textColor: Colors.white,
        child: glyph,
      );
    }
    final words = Text(
      label,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontSize: primary ? 16 : 13.5,
        fontWeight: FontWeight.w800,
        color: primary ? Palette.onGold : Palette.ink,
      ),
    );
    final stacked =
        !primary && MediaQuery.textScalerOf(context).scale(10) > 11.5;
    final shape = SlantBorder(side: BorderSide(color: rim, width: 2));
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: DecoratedBox(
        // The hard drop under the tile, so it looks pressable.
        decoration: ShapeDecoration(
          shape: const SlantBorder(),
          shadows: [BoxShadow(color: rim, offset: const Offset(3, 4))],
        ),
        child: Material(
          color: primary ? Palette.gold : Palette.tile,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints.tightFor(height: stacked ? 60 : 46),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: primary ? 18 : 9,
                  vertical: stacked ? 7 : 4,
                ),
                child: Center(
                  widthFactor: 1,
                  // The last resort on the narrowest phones: smaller, never cut.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Flex(
                      direction: stacked ? Axis.vertical : Axis.horizontal,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        glyph,
                        SizedBox(
                          width: primary ? 8 : (badge > 0 ? 8 : 5),
                          height: 1,
                        ),
                        words,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ferr's face in a gold frame, tipped a little, the panel's badge beside the
/// name (like a player portrait in a game).
class _Badge extends StatelessWidget {
  const _Badge();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: -0.1,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.all(Radius.circular(2)),
          border: Border.fromBorderSide(
            BorderSide(color: Palette.gold, width: 2),
          ),
          boxShadow: [
            BoxShadow(color: Palette.edge, spreadRadius: 2),
            BoxShadow(
              color: Palette.edge,
              offset: const Offset(3, 4),
              spreadRadius: 2,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: const FurrPicture(alignment: Alignment(0, -0.4)),
      ),
    ),
  );
}
