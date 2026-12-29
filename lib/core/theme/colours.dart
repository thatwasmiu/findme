import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Every colour of the app's panels, buttons and words that a colour file can change (👤 Màu ứng dụng). What each one is
/// for: palette.dart, which hands out the ones in use.
@immutable
class AppColours {
  const AppColours({
    required this.panel,
    required this.panelDeep,
    required this.tile,
    required this.field,
    required this.edge,
    required this.glow,
    required this.gold,
    required this.goldEdge,
    required this.onGold,
    required this.accent,
    required this.ink,
    required this.muted,
    required this.error,
    required this.recDot,
    required this.live,
  });

  /// A whole set from the few colours in [given] (names as in [names]; `panel` and `gold` are needed). The rest are
  /// worked out from those two and moved until they can be read; a colour that is given is never changed, so
  /// [unreadable] can still find fault with it.
  factory AppColours.from(Map<String, Color> given) {
    final panel = given['panel']!;
    final gold = given['gold']!;
    final dark = isDark(panel);
    Color pick(String name, Color Function() worked) => given[name] ?? worked();
    final panelDeep = pick(
      'panelDeep',
      () => _mix(panel, _black, dark ? 0.3 : 0.08),
    );
    final tile = pick('tile', () => _mix(panel, _white, dark ? 0.15 : 0.55));
    final field = pick(
      'field',
      () => dark ? _mix(panel, _black, 0.42) : _mix(panel, _white, 0.7),
    );
    final end = dark ? _white : _black;
    final ink = pick('ink', () => _mix(end, panel, 0.06));
    return AppColours(
      panel: panel,
      panelDeep: panelDeep,
      tile: tile,
      field: field,
      edge: pick('edge', () => _mix(panel, _black, dark ? 0.58 : 0.62)),
      glow: pick(
        'glow',
        () => dark ? _mix(panel, _white, 0.2) : _mix(panel, _black, 0.15),
      ),
      gold: gold,
      goldEdge: pick('goldEdge', () => _mix(gold, _black, 0.35)),
      onGold: pick('onGold', () {
        final deep = _towards(_mix(gold, _black, 0.8), _black, [gold]);
        return contrast(deep, gold) >= contrast(_white, gold) ? deep : _white;
      }),
      accent: pick(
        'accent',
        () => _towards(_mix(gold, end, 0.3), end, [panel, panelDeep, tile]),
      ),
      ink: ink,
      muted: pick(
        'muted',
        () => _towards(_mix(ink, panel, 0.28), ink, [panel, panelDeep, field]),
      ),
      error: pick(
        'error',
        () => _towards(dark ? _lightRed : _deepRed, end, [panel, panelDeep]),
      ),
      recDot: contrast(_recDot, tile) >= 3 ? _recDot : _deepRed,
      live: dark ? _lightGreen : const Color(0xFF1E7F46),
    );
  }

  /// Navy and gold: the app's own.
  static const navy = AppColours(
    panel: Color(0xFF1E3A6E),
    panelDeep: Color(0xFF15294D),
    tile: Color(0xFF2C5196),
    field: Color(0xFF0F2142),
    edge: Color(0xFF0B1730),
    glow: Color(0xFF3B5C99),
    gold: Color(0xFFF5B83D),
    goldEdge: Color(0xFFA8740F),
    onGold: Color(0xFF3A2600),
    accent: Color(0xFFFFD27A),
    ink: Color(0xFFF3F6FC),
    muted: Color(0xFFAFC3E6),
    error: _lightRed,
    recDot: _recDot,
    live: _lightGreen,
  );

  /// The names a colour file may use.
  static const names = <String>{
    ...['panel', 'panelDeep', 'tile', 'field', 'edge', 'glow'],
    ...['gold', 'goldEdge', 'onGold', 'accent', 'ink', 'muted', 'error'],
  };

  final Color panel;
  final Color panelDeep;
  final Color tile;
  final Color field;
  final Color edge;
  final Color glow;
  final Color gold;
  final Color goldEdge;
  final Color onGold;
  final Color accent;
  final Color ink;
  final Color muted;
  final Color error;
  final Color recDot;
  final Color live;

  bool get dark => isDark(panel);

  /// The words that can't be read on what is behind them, worst first; empty = these colours can be used.
  List<Unreadable> unreadable() {
    final out = <Unreadable>[
      for (final (words, colour, behind) in [
        (Words.text, ink, [panel, panelDeep, tile, field]),
        (Words.small, muted, [panel, panelDeep]),
        (Words.picked, accent, [panel, panelDeep, tile]),
        (Words.button, onGold, [gold]),
        (Words.problem, error, [panel, panelDeep]),
      ])
        (
          words: words,
          contrast: behind.map((b) => contrast(colour, b)).reduce(math.min),
        ),
    ]..removeWhere((x) => x.contrast >= readable);
    return out..sort((a, b) => a.contrast.compareTo(b.contrast));
  }

  List<Color> get _all => [
    ...[panel, panelDeep, tile, field, edge, glow, gold, goldEdge, onGold],
    ...[accent, ink, muted, error, recDot, live],
  ];

  @override
  bool operator ==(Object other) =>
      other is AppColours && listEquals(other._all, _all);

  @override
  int get hashCode => Object.hashAll(_all);
}

/// Which words a colour is for, to name them when they can't be read.
enum Words { text, small, picked, button, problem }

typedef Unreadable = ({Words words, double contrast});

/// The least contrast for words, WCAG 2 AA.
const double readable = 4.5;

/// WCAG 2's contrast between two solid colours, 1 (the same) to 21 (black on white).
double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// White reads better on it than black.
bool isDark(Color c) => contrast(_white, c) >= contrast(_black, c);

const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);
const _lightRed = Color(0xFFFF8A80);
const _deepRed = Color(0xFFB3261E);
const _recDot = Color(0xFFFF7A6E);
const _lightGreen = Color(0xFF7CE0A0);

Color _mix(Color a, Color b, double t) =>
    Color(0xFF000000 | Color.lerp(a, b, t)!.toARGB32());

/// [from], moved towards [to] until it can be read on all of [behind] (or it is [to]).
Color _towards(Color from, Color to, List<Color> behind) {
  for (var i = 0; i < 10; i++) {
    final c = _mix(from, to, i / 10);
    if (behind.every((b) => contrast(c, b) >= readable + 0.2)) return c;
  }
  return to;
}
