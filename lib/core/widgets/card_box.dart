import 'package:findme/core/theme/palette.dart';
import 'package:flutter/material.dart';

/// The ink outline on cards and buttons.
const stickerOutline = BorderSide(
  color: Palette.ink,
  width: Palette.outlineWidth,
);

/// The hard shadow under cards and buttons: straight down, no blur.
const stickerShadow = BoxShadow(color: Palette.shadow, offset: Offset(0, 4));

/// The web's `.card`, drawn like a sticker: white, rounded 22, an ink outline
/// and a hard ink shadow under it.
class CardBox extends StatelessWidget {
  const CardBox({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(10),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Palette.card,
      borderRadius: BorderRadius.all(Radius.circular(22)),
      border: Border.fromBorderSide(stickerOutline),
      boxShadow: [stickerShadow],
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// The web's `.notice` (muted) and `.notice.err` (red) one-liners.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: TextStyle(
        color: error ? Palette.error : Palette.muted,
        fontSize: 13,
      ),
    ),
  );
}
