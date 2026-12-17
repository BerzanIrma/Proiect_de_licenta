import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'culori.dart';

/// Aspectul ales în Profil. Se salvează doar pe telefon, fără cont.
enum ModTema {
  sistem(ThemeMode.system),
  luminos(ThemeMode.light),
  intunecat(ThemeMode.dark);

  final ThemeMode themeMode;
  const ModTema(this.themeMode);

  static ModTema? din(Object? valoare) {
    for (final m in values) {
      if (m.name == valoare) return m;
    }
    return null;
  }
}

/// Ține minte aspectul ales și anunță aplicația când se schimbă.
class ControlerTema extends ChangeNotifier {
  /// Cheia din preferințele locale ale telefonului.
  static const cheie = 'tema_aplicatie';

  ModTema _mod = ModTema.sistem;
  ModTema get mod => _mod;

  /// Citește alegerea salvată; fără una (sau la o eroare) rămâne
  /// „Ca sistemul”. Nu aruncă niciodată: aplicația pornește oricum.
  Future<void> incarca() async {
    try {
      final p = await SharedPreferences.getInstance();
      _mod = ModTema.din(p.getString(cheie)) ?? ModTema.sistem;
    } catch (_) {
      _mod = ModTema.sistem;
    }
    notifyListeners();
  }

  /// Aplică imediat noul aspect și îl salvează; false dacă nu s-a putut
  /// salva (aspectul rămâne totuși aplicat până la repornire).
  Future<bool> schimba(ModTema m) async {
    if (m != _mod) {
      _mod = m;
      notifyListeners();
    }
    try {
      final p = await SharedPreferences.getInstance();
      return await p.setString(cheie, m.name);
    } catch (_) {
      return false;
    }
  }

  /// Paleta potrivită pentru luminozitatea telefonului.
  Paleta paletaPentru(Brightness telefon) => switch (_mod) {
    ModTema.luminos => paletaLuminoasa,
    ModTema.intunecat => paletaIntunecata,
    ModTema.sistem =>
      telefon == Brightness.dark ? paletaIntunecata : paletaLuminoasa,
  };

  /// Pentru teste: înapoi la „Ca sistemul”, fără salvare.
  @visibleForTesting
  void reseteaza() {
    _mod = ModTema.sistem;
    notifyListeners();
  }
}

/// Aspectul aplicației (unul singur, ca limba din `limbaCurenta`).
final temaAplicatie = ControlerTema();

/// Redesenează toate widgeturile de sub [context], păstrându-le starea
/// (ecranul deschis, poziția în liste, textul din câmpuri). Necesar la
/// schimbarea paletei: culorile se citesc la desenare, nu din context.
void reconstruiesteTot(BuildContext context) {
  void marcheaza(Element e) {
    e.markNeedsBuild();
    e.visitChildren(marcheaza);
  }

  (context as Element)
    ..markNeedsBuild()
    ..visitChildren(marcheaza);
}
