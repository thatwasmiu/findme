import 'dart:ui';

/// The app's colours, taken from Furr and the "Say cheese" app icon: his brown
/// outline, the pink camera, the mint map with sky-blue water and a sunny
/// sparkle, on warm cream paper.
abstract final class Palette {
  /// Furr's camera pink: filled buttons and selected states. Put [ink] text on
  /// it; white on it is too faint to read.
  static const pink = Color(0xFFF48FB1);

  /// A blush tint for soft backgrounds (photo frames, pin bubbles).
  static const pinkSoft = Color(0xFFFFE3EC);

  /// Pink for text and icons on white or cream (4.6:1 or better).
  static const pinkDeep = Color(0xFFC93A6E);

  /// The map's mint: text fields, secondary buttons, the sheet handle.
  static const mint = Color(0xFFE4F3E6);

  /// The map's water blue, an accent.
  static const sky = Color(0xFFBFE0F2);

  /// The sparkle yellow: count bubbles and small highlights.
  static const sun = Color(0xFFFFD66B);

  /// Furr's outline brown: text, borders and the sticker shadow.
  static const ink = Color(0xFF4A3530);

  /// Secondary text (4.9:1 on cream).
  static const muted = Color(0xFF806762);

  static const card = Color(0xF5FFFFFF); // white at 96%
  static const page = Color(0xFFFFF8EE);
  static const error = Color(0xFFBE123C);

  /// The sticker shadow under cards and buttons: ink at 22%, drawn with no
  /// blur so it reads like a sticker's edge.
  static const shadow = Color(0x384A3530);

  /// The outline on cards, sheets and buttons.
  static const outlineWidth = 2.0;
}
