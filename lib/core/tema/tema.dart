import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'culori.dart';

export 'culori.dart';
export 'controler_tema.dart';

/// Tema Material pentru o paletă. Culorile se iau direct din [p] (nu din
/// paleta curentă), ca tema luminoasă și cea întunecată să fie mereu corecte.
ThemeData buildTheme([Paleta p = paletaLuminoasa]) {
  final intunecata = p.intunecata;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: p.contur),
  );
  final schema = ColorScheme.fromSeed(
    seedColor: p.primar,
    brightness: intunecata ? Brightness.dark : Brightness.light,
    primary: p.primar,
    onPrimary: p.pePrimar,
    surface: p.suprafata,
    onSurface: p.text,
    error: p.risc,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: intunecata ? Brightness.dark : Brightness.light,
    colorScheme: schema,
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: (intunecata ? ThemeData.dark() : ThemeData.light()).textTheme
        .apply(bodyColor: p.text, displayColor: p.text),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: p.text,
      centerTitle: false,
      // Ora și bateria: închise pe crem, deschise pe maro.
      systemOverlayStyle: intunecata ? stilBaraSistem(p) : null,
      titleTextStyle: TextStyle(
        color: p.text,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.primar,
      selectionHandleColor: p.primar,
      selectionColor: intunecata ? p.primar.withAlpha(70) : null,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: intunecata ? p.suprafataRidicata : p.suprafata,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: TextStyle(color: p.textFin),
      labelStyle: intunecata ? TextStyle(color: p.textFin) : null,
      prefixIconColor: p.textFin,
      suffixIconColor: p.textFin,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: p.primar, width: 2),
      ),
      errorBorder: border.copyWith(
        borderSide: BorderSide(color: p.risc, width: 1.2),
      ),
      focusedErrorBorder: border.copyWith(
        borderSide: BorderSide(color: p.risc, width: 2),
      ),
      errorStyle: TextStyle(color: p.risc),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primar,
        foregroundColor: p.pePrimar,
        disabledBackgroundColor: p.primar.withAlpha(110),
        disabledForegroundColor: p.pePrimar,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.primar),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primar,
        side: BorderSide(color: p.primar),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primar),
    dividerTheme: intunecata ? DividerThemeData(color: p.contur) : null,
    dialogTheme: DialogThemeData(
      backgroundColor: p.suprafataRidicata,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.suprafataRidicata,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.suprafataRidicata,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      // Pe tema întunecată: card ridicat cu text crem (nu crem pe crem).
      backgroundColor: intunecata ? p.suprafataRidicata : p.text,
      contentTextStyle: intunecata ? TextStyle(color: p.text) : null,
      actionTextColor: intunecata ? p.primar : p.accentCaldDeschis,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

/// Bara de stare a telefonului (ora, bateria) pentru o paletă.
SystemUiOverlayStyle stilBaraSistem(Paleta p) => p.intunecata
    ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
    : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent);
