import 'package:findme/core/theme/palette.dart';
import 'package:flutter/material.dart';

/// The bundled rounded font (assets/fonts, SIL Open Font License); it has every
/// Vietnamese letter.
const appFont = 'Nunito';

const _outline = BorderSide(color: Palette.line, width: Palette.outlineWidth);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: appFont,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.blue,
      primary: Palette.blueDeep,
      secondary: Palette.blue,
      onSecondary: Colors.white,
      primaryContainer: Palette.blueSoft,
      onPrimaryContainer: Palette.ink,
      surface: Colors.white,
      onSurface: Palette.ink,
      onSurfaceVariant: Palette.muted,
      outline: Palette.line,
      error: Palette.error,
    ),
    scaffoldBackgroundColor: Palette.page,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Palette.ink,
      displayColor: Palette.ink,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Palette.sand,
      hintStyle: TextStyle(color: Palette.muted),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(999)),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(999)),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(999)),
        borderSide: BorderSide(color: Palette.blueDeep, width: 1.5),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Palette.ink,
      selectionColor: Palette.blueSoft,
      selectionHandleColor: Palette.blueDeep,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Palette.page,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: _outline,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Palette.page,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: _outline,
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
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
        foregroundColor: Palette.blueDeep,
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.blue,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Palette.ink,
      contentTextStyle: TextStyle(fontFamily: appFont, color: Palette.page),
      behavior: SnackBarBehavior.floating,
      shape: StadiumBorder(),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Palette.blueDeep,
      linearTrackColor: Palette.blueSoft,
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: Palette.blue,
      inactiveTrackColor: Palette.blueSoft,
      thumbColor: Palette.blueDeep,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.blueDeep : null,
      ),
    ),
    dividerTheme: const DividerThemeData(color: Palette.sand, thickness: 1.5),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.blueDeep : null,
      ),
    ),
  );
}
