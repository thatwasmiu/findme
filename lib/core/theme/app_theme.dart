import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:flutter/material.dart';

/// The bundled rounded font (assets/fonts, SIL Open Font License); it has every
/// Vietnamese letter.
const appFont = 'Nunito';

BorderSide get _outline => BorderSide(color: Palette.edge, width: 2);

ThemeData buildTheme() {
  final brightness = Palette.now.dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: appFont,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.panel,
      brightness: brightness,
      primary: Palette.accent,
      onPrimary: Palette.onGold,
      secondary: Palette.gold,
      onSecondary: Palette.onGold,
      primaryContainer: Palette.tile,
      onPrimaryContainer: Palette.ink,
      surface: Palette.panelDeep,
      onSurface: Palette.ink,
      onSurfaceVariant: Palette.muted,
      outline: Palette.edge,
      error: Palette.error,
    ),
    scaffoldBackgroundColor: Palette.panelDeep,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Palette.ink,
      displayColor: Palette.ink,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.field,
      hintStyle: TextStyle(color: Palette.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(3)),
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(3)),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(3)),
        borderSide: BorderSide(color: Palette.gold, width: 1.5),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: Palette.ink,
      selectionColor: Palette.tile,
      selectionHandleColor: Palette.gold,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Palette.panelDeep,
      surfaceTintColor: Colors.transparent,
      // The top edge tips up to the right, like the panels.
      shape: QuadBorder(
        side: _outline,
        topLeft: const Offset(0, 10),
        bottomRight: Offset.zero,
        bottomLeft: Offset.zero,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.panelDeep,
      surfaceTintColor: Colors.transparent,
      shape: QuadBorder(side: _outline),
      titleTextStyle: TextStyle(
        fontFamily: appFont,
        color: Palette.ink,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: TextStyle(
        fontFamily: appFont,
        color: Palette.ink,
        fontSize: 15,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.accent,
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.gold,
        foregroundColor: Palette.onGold,
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Palette.ink,
      contentTextStyle: TextStyle(
        fontFamily: appFont,
        color: Palette.panelDeep,
      ),
      behavior: SnackBarBehavior.floating,
      shape: const SlantBorder(slant: 8),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Palette.accent,
      linearTrackColor: Palette.tile,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: Palette.gold,
      inactiveTrackColor: Palette.tile,
      thumbColor: Palette.accent,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.onGold : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.gold : null,
      ),
    ),
    dividerTheme: DividerThemeData(color: Palette.edge, thickness: 2),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.gold : null,
      ),
      checkColor: WidgetStatePropertyAll(Palette.onGold),
    ),
  );
}
