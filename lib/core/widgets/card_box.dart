import 'package:findme/core/theme/palette.dart';
import 'package:flutter/material.dart';

/// The 2 px dark outline around panels and tiles.
BorderSide get softOutline => BorderSide(color: Palette.edge, width: 2);

/// The hard drop under raised tiles, so they look pressable.
BoxShadow get softShadow =>
    BoxShadow(color: Palette.edge, offset: const Offset(0, 3));

/// The hard drop under slanted buttons: down and to the right.
BoxShadow get slantShadow =>
    BoxShadow(color: Palette.edge, offset: const Offset(3, 4));

/// The soft shadow that lifts a panel off the map.
List<BoxShadow> get panelShadows => [
  BoxShadow(color: Palette.shadow, blurRadius: 16, offset: const Offset(0, 8)),
];

/// Navy, top to bottom, the fill of every panel.
LinearGradient get panelGradient => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Palette.panel, Palette.panelDeep],
);

/// The corners of boards: panels, menus, sheets, dialogs. Only small parts
/// (buttons, tiles, badges) lean; on something this large it looks crooked.
const double boardRadius = 12;

/// The panel's outline: level edges, round corners.
RoundedRectangleBorder get panelShape => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(boardRadius),
  side: softOutline,
);

/// The top of a sheet.
const sheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
);

/// A game panel: navy, level edges with round corners, a soft shadow and a
/// short gold tab on its left edge.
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
    decoration: ShapeDecoration(
      gradient: panelGradient,
      shape: panelShape,
      shadows: panelShadows,
    ),
    child: ClipPath(
      clipper: ShapeBorderClipper(shape: panelShape),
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
            Positioned(
              left: 2,
              top: 14,
              child: ExcludeSemantics(
                child: ColoredBox(
                  color: Palette.gold,
                  child: const SizedBox(width: 4, height: 24),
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
