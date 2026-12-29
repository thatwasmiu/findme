import 'dart:io';

import 'package:findme/features/looks/data/looks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Who is picked in 👤: Furr in his outfit, another of the app's characters, or an imported one. Used everywhere the app
/// shows Furr, save for the welcome screen.
class FurrPicture extends ConsumerWidget {
  const FurrPicture({
    super.key,
    this.width,
    this.height,
    this.alignment = Alignment.center,
  });

  final double? width;
  final double? height;
  final Alignment alignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (own, asset) = ref.watch(
      looksProvider.select((l) => (l.ownCharacter, l.asset)),
    );
    final furr = Image.asset(
      asset,
      width: width,
      height: height,
      fit: BoxFit.cover,
      alignment: alignment,
      gaplessPlayback: true, // the old one stays until the new one is read
    );
    if (own == null) return furr;
    return Image.file(
      File(own.path),
      width: width,
      height: height,
      fit: BoxFit.cover,
      alignment: alignment,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => furr, // the file is gone or damaged
    );
  }
}
