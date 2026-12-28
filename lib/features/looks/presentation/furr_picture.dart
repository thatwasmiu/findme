import 'package:findme/features/looks/data/looks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Furr in the outfit picked in 👤. Used everywhere the app shows him.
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
  Widget build(BuildContext context, WidgetRef ref) => Image.asset(
    ref.watch(looksProvider.select((l) => l.outfit.asset)),
    width: width,
    height: height,
    fit: BoxFit.cover,
    alignment: alignment,
    gaplessPlayback: true, // the old outfit stays until the new one is read
  );
}
