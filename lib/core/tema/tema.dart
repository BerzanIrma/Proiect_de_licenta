import 'package:flutter/material.dart';

import 'culori.dart';

export 'culori.dart';

ThemeData buildTheme() {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: const BorderSide(color: cContur),
  );
  final schema = ColorScheme.fromSeed(
    seedColor: cPrimar,
    brightness: Brightness.light,
    primary: cPrimar,
    onPrimary: Colors.white,
    surface: cSuprafata,
    onSurface: cText,
    error: cRisc,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: ThemeData.light().textTheme.apply(
      bodyColor: cText,
      displayColor: cText,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: cText,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: cText,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: cPrimar,
      selectionHandleColor: cPrimar,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cSuprafata,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: const TextStyle(color: cTextFin),
      prefixIconColor: cTextFin,
      suffixIconColor: cTextFin,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: cPrimar, width: 2),
      ),
      errorBorder: border.copyWith(
        borderSide: const BorderSide(color: cRisc, width: 1.2),
      ),
      focusedErrorBorder: border.copyWith(
        borderSide: const BorderSide(color: cRisc, width: 2),
      ),
      errorStyle: const TextStyle(color: cRisc),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: cPrimar,
        foregroundColor: Colors.white,
        disabledBackgroundColor: cPrimar.withAlpha(110),
        disabledForegroundColor: Colors.white,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: cPrimar),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: cPrimar,
        side: const BorderSide(color: cPrimar),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: cPrimar),
    dialogTheme: DialogThemeData(
      backgroundColor: cSuprafata,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: cSuprafata,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: cSuprafata,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: cText,
      actionTextColor: cAccentCaldDeschis,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
