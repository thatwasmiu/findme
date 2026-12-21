import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:flutter/material.dart';

/// The 2 px dark outline around panels and tiles.
const softOutline = BorderSide(color: Palette.edge, width: 2);

/// The hard drop under raised tiles, so they look pressable.
const softShadow = BoxShadow(color: Palette.edge, offset: Offset(0, 3));

/// The hard drop under slanted buttons: down and to the right.
const slantShadow = BoxShadow(color: Palette.edge, offset: Offset(3, 4));

/// The drop under a panel: a hard edge down and to the right, plus a soft
/// shadow on the map.
const panelShadows = [
  BoxShadow(color: Palette.edge, offset: Offset(4, 5)),
  BoxShadow(color: Palette.shadow, blurRadius: 16, offset: Offset(0, 8)),
];

/// Navy, top to bottom, the fill of every panel.
const panelGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Palette.panel, Palette.panelDeep],
);

/// The panel's outline: four straight edges, none of them quite level.
const panelShape = QuadBorder(side: softOutline);

/// A game panel in the slanted look: navy, an uneven four-sided outline, a
/// hard drop to the lower right and a short gold tab on its left edge.
class CardBox extends StatelessWidget {
  const CardBox({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(10),
    this.tab = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// The short gold tab on the left edge; off where a screen already has its
  /// gold (a gold plate over the panel, a gold button inside it).
  final bool tab;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      gradient: panelGradient,
      shape: panelShape,
      shadows: panelShadows,
    ),
    child: ClipPath(
      clipper: const ShapeBorderClipper(shape: panelShape),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          // Its own see-through Material, so list tiles and ink inside paint
          // above the panel's gradient instead of under it (the phone showed
          // "ListTile background color or ink splashes may be invisible").
          Material(
            type: MaterialType.transparency,
            // Keep the text style around the card (Material would reset it).
            textStyle: DefaultTextStyle.of(context).style,
            child: Padding(padding: padding, child: child),
          ),
          if (tab)
            const Positioned(
              left: 2,
              top: 14,
              child: ExcludeSemantics(
                child: ColoredBox(
                  color: Palette.gold,
                  child: SizedBox(width: 4, height: 24),
                ),
              ),
            ),
        ],
      ),
    ),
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
