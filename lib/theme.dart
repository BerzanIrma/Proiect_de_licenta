import 'package:flutter/material.dart';

const Color cGold = Color(0xFFE9B949);
const Color cGoldDeep = Color(0xFFDDA25E);
const Color cGoldSoft = Color(0xFFF5E3A8);
const Color cCream = Color(0xFFFAF3E6);
const Color cBrown = Color(0xFF4A3728);
const Color cBrownSoft = Color(0xFF9A8672);
const Color cGreenBg = Color(0xFFCFE8C6);
const Color cGreenFg = Color(0xFF3F7A3A);
const Color cWarnBg = Color(0xFFF5D3C4);
const Color cWarnFg = Color(0xFFA2432A);
const Color cOrange = Color(0xFFE08A5C);

ThemeData buildTheme() {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(28),
    borderSide: BorderSide(color: Colors.white.withAlpha(180), width: 1.5),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: cGold,
      brightness: Brightness.light,
      primary: cBrown,
      error: cWarnFg,
    ),
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: ThemeData.light().textTheme.apply(bodyColor: cBrown, displayColor: cBrown),
    appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent, elevation: 0, foregroundColor: cBrown),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: cBrown),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cCream.withAlpha(220),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      hintStyle: const TextStyle(color: cBrownSoft),
      prefixIconColor: cBrownSoft,
      suffixIconColor: cBrownSoft,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: cGold, width: 1.5)),
      errorBorder: border.copyWith(borderSide: const BorderSide(color: cWarnFg, width: 1.2)),
      focusedErrorBorder:
          border.copyWith(borderSide: const BorderSide(color: cWarnFg, width: 1.5)),
      errorStyle: const TextStyle(color: cWarnFg),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: cBrown,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
