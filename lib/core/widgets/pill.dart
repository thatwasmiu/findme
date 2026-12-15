import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:flutter/material.dart';

/// The web's `.pill` variants: plain (a raised navy tile), `on` (gold), `lav`
/// (the soft one, flat panel navy), `ghost` (transparent, no edge) and
/// `danger` (dark, with a red rim and red words, for Thu hồi and Xoá).
enum PillStyle { plain, on, lav, ghost, danger }

/// The button used everywhere (`.pill` in the web's CSS), in the slanted
/// look: a parallelogram tile with a dark outline, bold italic words and a
/// hard drop to the lower right, gold with a darker rim when on, and bare for
/// `ghost`.
class Pill extends StatelessWidget {
  const Pill({
    required this.label,
    super.key,
    this.onTap,
    this.style = PillStyle.plain,
    this.selected = false,
    this.semanticLabel,
    this.badge,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final PillStyle style;

  /// Selected beats the soft grey, like `.pill.lav.on`.
  final bool selected;
  final String? semanticLabel;

  /// A small count bubble (incoming friend requests).
  final int? badge;

  /// A Material icon before the label, in the label's colour; with an empty
  /// label the pill is the icon alone.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final on = style == PillStyle.on || selected;
    final ghost = style == PillStyle.ghost && !on;
    final bg = on
        ? Palette.gold
        : switch (style) {
            PillStyle.lav => Palette.panel,
            PillStyle.ghost => Colors.transparent,
            PillStyle.danger => Palette.panelDeep,
            _ => Palette.tile,
          };
    final danger = style == PillStyle.danger && !on;
    final drop = on ? Palette.goldEdge : Palette.edge;
    final rim = danger ? Palette.rec : drop;
    var fg = Palette.ink;
    if (on) fg = Palette.onGold;
    if (danger) fg = Palette.error;
    final words = Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: fg,
        fontWeight: on ? FontWeight.w900 : FontWeight.w800,
        fontStyle: FontStyle.italic,
      ),
    );
    final glyph = icon == null
        ? null
        : Icon(icon, size: 18, color: on || danger ? fg : Palette.accent);
    final text = glyph == null
        ? words
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph,
              if (label.isNotEmpty) ...[const SizedBox(width: 6), words],
            ],
          );
    final shape = SlantBorder(
      side: ghost ? BorderSide.none : BorderSide(color: rim, width: 2),
    );
    final button = Material(
      color: bg,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 40,
            minWidth: 40,
          ), // comfortable tap target
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            // No badge: the bare text, so a long label wraps instead of overflowing a Row.
            child: badge == null || badge! <= 0
                ? Center(widthFactor: 1, heightFactor: 1, child: text)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      text,
                      if (badge != null && badge! > 0) ...[
                        const SizedBox(width: 4),
                        CircleAvatar(
                          radius: 9,
                          backgroundColor: Palette.rec,
                          child: Text(
                            '$badge',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: ghost
            ? button
            : DecoratedBox(
                // The hard drop under the tile, so it looks pressable.
                decoration: ShapeDecoration(
                  shape: const SlantBorder(),
                  shadows: [BoxShadow(color: drop, offset: const Offset(3, 4))],
                ),
                child: button,
              ),
      ),
    );
  }
}
