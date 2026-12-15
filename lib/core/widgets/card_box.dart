import 'package:findme/core/theme/palette.dart';
import 'package:flutter/material.dart';

/// The 2 px dark outline around panels and tiles.
const softOutline = BorderSide(color: Palette.edge, width: 2);

/// The hard drop under raised tiles, so they look pressable.
const softShadow = BoxShadow(color: Palette.edge, offset: Offset(0, 3));

/// The drop under a panel: a hard edge plus a soft shadow on the map.
const panelShadows = [
  BoxShadow(color: Palette.edge, offset: Offset(0, 4)),
  BoxShadow(color: Palette.shadow, blurRadius: 16, offset: Offset(0, 8)),
];

/// Navy, top to bottom, the fill of every panel.
const panelGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Palette.panel, Palette.panelDeep],
);

/// A game panel: navy, a dark outline, a bright inner edge, and a small gold
/// rivet in each corner.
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
      gradient: panelGradient,
      borderRadius: BorderRadius.all(Radius.circular(18)),
      border: Border.fromBorderSide(softOutline),
      boxShadow: panelShadows,
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        border: Border.fromBorderSide(BorderSide(color: Palette.glow)),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Padding(padding: padding, child: child),
          const Positioned(left: 5, top: 5, child: _Rivet()),
          const Positioned(right: 5, top: 5, child: _Rivet()),
          const Positioned(left: 5, bottom: 5, child: _Rivet()),
          const Positioned(right: 5, bottom: 5, child: _Rivet()),
        ],
      ),
    ),
  );
}

class _Rivet extends StatelessWidget {
  const _Rivet();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFFFE3A3), Palette.goldEdge],
        ),
        boxShadow: [BoxShadow(color: Palette.edge, offset: Offset(0, 1))],
      ),
      child: SizedBox.square(dimension: 5),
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
