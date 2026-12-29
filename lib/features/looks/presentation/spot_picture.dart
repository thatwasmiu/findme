import 'dart:io';

import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A marker on the map: [own], the app's, or the picture imported for [spot], standing on the bottom of its square of
/// [size] so that it points at the same place.
class SpotPicture extends ConsumerWidget {
  const SpotPicture(
    this.spot, {
    required this.size,
    required this.own,
    super.key,
  });

  final MarkerSpot spot;
  final double size;
  final Widget own;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(looksProvider.select((l) => l.markers[spot]));
    if (picked == null) return own;
    return Image.file(
      File(picked.path),
      width: size,
      height: size,
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => own, // the file is gone or damaged
    );
  }
}

/// The app's own marker of a place you stayed: a paw on a round tile.
class StopDot extends StatelessWidget {
  const StopDot({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Palette.tile,
      shape: BoxShape.circle,
      border: Border.fromBorderSide(softOutline),
      boxShadow: [softShadow],
    ),
    alignment: Alignment.center,
    child: Text('🐾', style: TextStyle(fontSize: size * 0.5)),
  );
}
