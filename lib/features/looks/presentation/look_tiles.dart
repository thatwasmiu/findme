import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart' show slantShadow;
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/trail/data/vector_map.dart' show ownMapLand;
import 'package:flutter/material.dart';

/// Three tiles to a row, whatever the phone's width.
class LookTiles extends StatelessWidget {
  const LookTiles({required this.children, super.key});

  final List<Widget> children;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Room for the last tile's drop on the right.
      final width = ((box.maxWidth - 4 - 2 * _gap) / 3).floorToDouble();
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [for (final c in children) SizedBox(width: width, child: c)],
      );
    },
  );
}

/// One choice: its picture on the map's own land colour, its name under it, a gold rim when it is the one.
class LookTile extends StatelessWidget {
  const LookTile({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shape = SlantBorder(
      side: BorderSide(
        color: selected ? Palette.gold : Palette.edge,
        width: selected ? 3 : 2,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: const SlantBorder(),
                shadows: [slantShadow],
              ),
              child: AspectRatio(
                aspectRatio: 1.08,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: ShapeDecoration(shape: shape),
                  child: ClipPath(
                    clipper: const ShapeBorderClipper(shape: SlantBorder()),
                    child: ColoredBox(color: ownMapLand, child: child),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                color: selected ? Palette.accent : Palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
