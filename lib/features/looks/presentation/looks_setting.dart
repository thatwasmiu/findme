import 'dart:math' as math;

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/presentation/look_tiles.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String outfitName(FurrOutfit o) => switch (o) {
  FurrOutfit.plain => s.outfitPlain,
  FurrOutfit.nonLa => s.outfitNonLa,
  FurrOutfit.raincoat => s.outfitRaincoat,
  FurrOutfit.rider => s.outfitRider,
  FurrOutfit.king => s.outfitKing,
  FurrOutfit.tet => s.outfitTet,
};

String trailStyleName(TrailStyle t) => switch (t) {
  TrailStyle.paws => s.trailPaws,
  TrailStyle.shoes => s.trailShoes,
  TrailStyle.arrows => s.trailArrows,
  TrailStyle.stars => s.trailStars,
  TrailStyle.flowers => s.trailFlowers,
  TrailStyle.line => s.trailLine,
};

/// In 👤, under the row Trang phục của Furr: what he wears, on this phone.
class OutfitSetting extends ConsumerWidget {
  const OutfitSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(looksProvider.select((l) => l.outfit));
    // Your picture stands where Furr would on the map: say so, or picking an outfit looks broken.
    final photo = ref.watch(
      friendsControllerProvider.select((s) => s.me?.avatar != null),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(photo ? s.outfitPhotoNote : s.outfitNote),
        const SizedBox(height: 10),
        LookTiles(
          children: [
            for (final o in FurrOutfit.values)
              LookTile(
                label: outfitName(o),
                selected: o == picked,
                onTap: () => ref.read(looksProvider.notifier).wear(o),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Image.asset(o.asset, fit: BoxFit.contain),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// In 👤, under the row Kiểu đường đi: how your own trail is drawn, on this phone.
class TrailStyleSetting extends ConsumerWidget {
  const TrailStyleSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(looksProvider.select((l) => l.trail));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(s.trailStyleNote),
        const SizedBox(height: 10),
        LookTiles(
          children: [
            for (final t in TrailStyle.values)
              LookTile(
                label: trailStyleName(t),
                selected: t == picked,
                onTap: () => ref.read(looksProvider.notifier).draw(t),
                child: CustomPaint(
                  painter: _SamplePainter(t),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A short walk up the tile, through the four colours of the day, painted by the map's own code.
class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.style);

  final TrailStyle style;

  /// Degrees per step of the drawing: centimetres on the ground, so nothing here counts as a hole in the trail.
  static const _unit = 1e-7;

  static final List<TrackPoint> _walk = [
    for (var i = 0; i <= 40; i++)
      TrackPoint(
        // An S, from the bottom left to the top right.
        (50 + 26 * math.sin((i / 40 - 0.5) * 1.5 * math.pi)) * _unit,
        (12 + 76 * i / 40) * _unit,
        DateTime(
              2026,
              1,
              1,
              const [8, 14, 19, 22][i * 4 ~/ 41],
            ).millisecondsSinceEpoch ~/
            1000,
      ),
  ];

  @override
  void paint(Canvas canvas, Size size) => paintTrail(
    canvas,
    _walk,
    project: (p) => Offset(
      p.lon / _unit * size.width / 100,
      size.height * (1 - p.lat / _unit / 100),
    ),
    area: size,
    size: 12,
    style: style,
  );

  @override
  bool shouldRepaint(_SamplePainter old) => old.style != style;
}
