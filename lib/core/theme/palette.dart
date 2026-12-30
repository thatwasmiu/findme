import 'dart:ui';

import 'package:findme/core/theme/colours.dart';

/// The app's colours: a game panel over the OpenStreetMap tiles. Deep navy
/// panels with a dark outline and a bright inner edge, raised navy tiles for
/// buttons, gold for the main action, light text, and Ferr's pink kept only on
/// Ferr himself. The map stays in its own light colours, so the panels stand
/// out over it (the navy is 11:1 against the tinted land).
///
/// The colours below are the app's own; a colour file (👤 Màu ứng dụng) swaps
/// [now]. ponytail: a global, like the texts' `s`: nothing listens to it, so
/// FindMeApp marks everything on the screen to be drawn again after a change.
abstract final class Palette {
  /// The colours in use. Only `coloursProvider` and `loadColours` set it.
  static AppColours now = AppColours.navy;

  /// The panel's top colour: cards, the top bar, chips over the map.
  static Color get panel => now.panel;

  /// The panel's bottom colour and the page behind sheets and dialogs.
  static Color get panelDeep => now.panelDeep;

  /// A raised tile: plain buttons and pills on a panel, with [ink] on it
  /// (7.1:1).
  static Color get tile => now.tile;

  /// The sunken well of text fields, under the panel.
  static Color get field => now.field;

  /// The dark outline around panels and tiles, and the hard drop under them.
  static Color get edge => now.edge;

  /// The bright inner edge just inside a panel's outline.
  static Color get glow => now.glow;

  /// Gold: the main action, selected states, switches, with [onGold] on it
  /// (8.1:1).
  static Color get gold => now.gold;

  /// The darker gold rim and drop under a gold button.
  static Color get goldEdge => now.goldEdge;

  /// Text and icons on gold.
  static Color get onGold => now.onGold;

  /// Light gold for accent icons and links on a panel (7.8:1 on [panel]).
  static Color get accent => now.accent;

  /// Ferr's camera pink: only on Ferr and the rings around faces, never on
  /// buttons, where it would look like the map's pink motorways.
  static const pink = Color(0xFFF48FB1);

  /// Text on panels (13.3:1 on [panelDeep]).
  static Color get ink => now.ink;

  /// Secondary text (8.1:1 on [panelDeep]).
  static Color get muted => now.muted;

  /// The map's own near-white land, for what is drawn under the tiles.
  static const land = Color(0xFFFFFFF6);

  /// A light red for problems, readable on a panel (6.3:1).
  static Color get error => now.error;

  /// The record red: its fill while recording, with white on it (4.8:1).
  static const rec = Color(0xFFD92D20);

  /// The record dot on a navy tile, brighter than [rec] so it shows.
  static Color get recDot => now.recDot;

  /// The green dot while live sharing runs.
  static Color get live => now.live;

  /// The soft shadow that lifts panels off the map: the outline at 35%.
  static Color get shadow => now.edge.withAlpha(0x59);

  /// The hard drop under titles: none on light panels, where the words are dark
  /// themselves and a dark drop would blur them.
  static Color get wordShadow => now.dark ? now.edge : now.edge.withAlpha(0);
}
