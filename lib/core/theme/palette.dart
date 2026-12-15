import 'dart:ui';

/// The app's colours: calm paper-map colours that sit well on the
/// OpenStreetMap tiles. One deep blue for what you press, warm greys for the
/// rest, and Furr's pink kept only on Furr himself.
abstract final class Palette {
  /// Deep navy blue, like ink on a paper map: filled buttons and selected
  /// states, with white text on it (11.1:1). The map has no colour close to
  /// it, so it stands out over the tiles, even over water (7.9:1).
  static const blue = Color(0xFF1E3A6E);

  /// A light blue tint for soft backgrounds (photo frames, stop bubbles).
  static const blueSoft = Color(0xFFE3E9F3);

  /// Darker blue for text and icons on white (14.4:1).
  static const blueDeep = Color(0xFF15294D);

  /// Furr's camera pink: only on Furr and the rings around faces, never on
  /// buttons, where it would look like the map's pink motorways.
  static const pink = Color(0xFFF48FB1);

  /// A warm stone grey: text fields, soft pills, dividers.
  static const sand = Color(0xFFF1EEEA);

  /// Text.
  static const ink = Color(0xFF2E2A28);

  /// Secondary text (5.5:1 on [page]).
  static const muted = Color(0xFF6B645E);

  /// The thin edge on cards, pills and sheets, so white panels stay apart
  /// from the near-white map.
  static const line = Color(0xFFE2DCD4);

  static const card = Color(0xF7FFFFFF); // white at 97%
  static const page = Color(0xFFFAF8F5);
  static const error = Color(0xFFB42318);

  /// The record red: the dot on the record button, and its fill while
  /// recording, with white on it (4.8:1).
  static const rec = Color(0xFFD92D20);

  /// The soft shadow under cards and buttons: ink at 15%.
  static const shadow = Color(0x262E2A28);
}
