import 'package:asistenta_casnica/core/limba/limba.dart';

// Toate valorile pentru puncte și niveluri, într-un singur loc.

/// Autorul unei soluții primește atâtea puncte când un utilizator îi dă
/// pentru prima dată o notă de cel puțin [notaMinimaPentruPuncte].
const puncteEvaluareBuna = 10;
const notaMinimaPentruPuncte = 4;

/// Autorul unei probleme primește atâtea puncte când o marchează rezolvată
/// (o singură dată pe problemă).
const puncteProblemaRezolvata = 5;

/// Nivelurile după puncte. Pragurile sunt aceleași ca în funcția
/// nivel_reputatie din schema.sql (Bronze 0–499, Silver 500–1499, Gold 1500+);
/// dacă se schimbă acolo, se schimbă și aici.
enum Nivel {
  bronze(0),
  silver(500),
  gold(1500);

  /// Punctele de la care începe nivelul.
  final int prag;
  const Nivel(this.prag);

  String get denumire => switch (this) {
    bronze => tx.nivelBronze,
    silver => tx.nivelSilver,
    gold => tx.nivelGold,
  };

  /// Nivelul următor sau null pentru ultimul.
  Nivel? get urmatorul =>
      index + 1 < Nivel.values.length ? Nivel.values[index + 1] : null;
}

Nivel nivelPentru(int puncte) =>
    Nivel.values.lastWhere((n) => puncte >= n.prag, orElse: () => Nivel.bronze);

/// Cât din drumul spre nivelul următor e parcurs: 0.0–1.0 (1.0 la ultimul nivel).
double progresSpreUrmatorul(int puncte) {
  final nivel = nivelPentru(puncte);
  final urm = nivel.urmatorul;
  if (urm == null) return 1;
  return ((puncte - nivel.prag) / (urm.prag - nivel.prag)).clamp(0.0, 1.0);
}
