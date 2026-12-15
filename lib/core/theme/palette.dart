import 'dart:ui';

/// The app's colours: a game panel over the OpenStreetMap tiles. Deep navy
/// panels with a dark outline and a bright inner edge, raised navy tiles for
/// buttons, gold for the main action, light text, and Furr's pink kept only on
/// Furr himself. The map stays in its own light colours, so the panels stand
/// out over it (the navy is 11:1 against the tinted land).
abstract final class Palette {
  /// The panel's top colour: cards, the top bar, chips over the map.
  static const panel = Color(0xFF1E3A6E);

  /// The panel's bottom colour and the page behind sheets and dialogs.
  static const panelDeep = Color(0xFF15294D);

  /// A raised tile: plain buttons and pills on a panel, with [ink] on it
  /// (7.1:1).
  static const tile = Color(0xFF2C5196);

  /// The sunken well of text fields, under the panel.
  static const field = Color(0xFF0F2142);

  /// The dark outline around panels and tiles, and the hard drop under them.
  static const edge = Color(0xFF0B1730);

  /// The bright inner edge just inside a panel's outline.
  static const glow = Color(0xFF3B5C99);

  /// Gold: the main action, selected states, switches, with [onGold] on it
  /// (8.1:1).
  static const gold = Color(0xFFF5B83D);

  /// The darker gold rim and drop under a gold button.
  static const goldEdge = Color(0xFFA8740F);

  /// Text and icons on gold.
  static const onGold = Color(0xFF3A2600);

  /// Light gold for accent icons and links on a panel (7.8:1 on [panel]).
  static const accent = Color(0xFFFFD27A);

  /// Furr's camera pink: only on Furr and the rings around faces, never on
  /// buttons, where it would look like the map's pink motorways.
  static const pink = Color(0xFFF48FB1);

  /// Text on panels (13.3:1 on [panelDeep]).
  static const ink = Color(0xFFF3F6FC);

  /// Secondary text (8.1:1 on [panelDeep]).
  static const muted = Color(0xFFAFC3E6);

  /// The map's own near-white land, for what is drawn under the tiles.
  static const land = Color(0xFFFFFFF6);

  /// A light red for problems, readable on a panel (6.3:1).
  static const error = Color(0xFFFF8A80);

  /// The record red: its fill while recording, with white on it (4.8:1).
  static const rec = Color(0xFFD92D20);

  /// The record dot on a navy tile, brighter than [rec] so it shows.
  static const recDot = Color(0xFFFF7A6E);

  /// The green dot while live sharing runs.
  static const live = Color(0xFF7CE0A0);

  /// The soft shadow that lifts panels off the map: the outline at 35%.
  static const shadow = Color(0x590B1730);
}
