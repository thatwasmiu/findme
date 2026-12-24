import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:flutter/material.dart';

/// The web's `.pill` variants: plain (a raised navy tile), `on` (gold, for the
/// one button that acts), `lav` (the soft one, flat panel navy), `ghost`
/// (transparent, no edge) and `danger` (dark, with a red rim and red words, for
/// Thu hồi and Xoá). Any of them [Pill.selected] shows as a gold rim and gold
/// words on a navy tile, not a solid gold fill, so a row of choices doesn't
/// compete with the gold button that acts.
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
    this.compact = false,
  });

  final String label;
  final VoidCallback? onTap;
  final PillStyle style;

  /// The chosen one of a row of choices (or a toggle that is on): a gold
  /// rim and gold words, like the web's `.pill.lav.on`.
  final bool selected;
  final String? semanticLabel;

  /// A small count bubble (incoming friend requests).
  final int? badge;

  /// A Material icon before the label, in the label's colour; with an empty
  /// label the pill is the icon alone.
  final IconData? icon;

  /// The icon over a small one-line label, for a row of actions that has to
  /// fit side by side on a narrow phone (a shared link's Copy, Send, Edit,
  /// Revoke). The label shrinks rather than wraps.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final on = style == PillStyle.on;
    final picked = selected && !on; // the quiet selected: a gold rim
    final ghost = style == PillStyle.ghost && !picked;
    final bg = on
        ? Palette.gold
        : picked
        ? Palette.tile
        : switch (style) {
            PillStyle.lav => Palette.panel,
            PillStyle.ghost => Colors.transparent,
            PillStyle.danger => Palette.panelDeep,
            _ => Palette.tile,
          };
    final danger = style == PillStyle.danger && !picked;
    final drop = on ? Palette.goldEdge : Palette.edge;
    final rim = danger
        ? Palette.rec
        : picked
        ? Palette.gold
        : drop;
    var fg = Palette.ink;
    if (on) fg = Palette.onGold;
    if (picked) fg = Palette.accent;
    if (danger) fg = Palette.error;
    final words = Text(
      label,
      textAlign: TextAlign.center,
      maxLines: compact ? 1 : null,
      softWrap: !compact,
      style: TextStyle(
        color: fg,
        fontWeight: on || picked ? FontWeight.w900 : FontWeight.w800,
        fontStyle: FontStyle.italic,
        fontSize: compact ? 12 : null,
      ),
    );
    final glyph = icon == null
        ? null
        : Icon(
            icon,
            size: compact ? 20 : 18,
            color: on || danger || picked ? fg : Palette.accent,
          );
    final Widget text;
    if (glyph == null) {
      text = words;
    } else if (compact) {
      text = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          glyph,
          if (label.isNotEmpty) ...[
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: words),
          ],
        ],
      );
    } else {
      text = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          glyph,
          if (label.isNotEmpty) ...[
            const SizedBox(width: 6),
            // Large phone text wraps instead of running off the tile.
            Flexible(child: words),
          ],
        ],
      );
    }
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
            padding: compact
                ? const EdgeInsets.fromLTRB(4, 6, 4, 5)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
