import 'package:asistenta_casnica/core/utils/cautare.dart';
import 'package:asistenta_casnica/data/models/problema.dart';

/// Cuvinte uzuale care nu spun nimic despre ce s-a stricat (fără diacritice).
const _uzuale = {
  'acum',
  'acasa',
  'aceasta',
  'acest',
  'acesta',
  'aceste',
  'acolo',
  'ajutor',
  'apoi',
  'atunci',
  'avem',
  'bine',
  'care',
  'casa',
  'ceva',
  'chiar',
  'cineva',
  'cred',
  'deja',
  'despre',
  'dupa',
  'este',
  'face',
  'facut',
  'fara',
  'foarte',
  'functioneaza',
  'ieri',
  'inainte',
  'inca',
  'incercat',
  'intr',
  'intre',
  'merge',
  'mult',
  'multa',
  'nimic',
  'noastra',
  'nostru',
  'pentru',
  'poate',
  'problema',
  'probleme',
  'problemei',
  'putin',
  'sunt',
  'toata',
  'toate',
  'totul',
  'trebuie',
  'unde',
  'vreau',
  'zile',
  'nici',
  'doar',
};

/// Cuvintele care contează dintr-un text: fără diacritice, litere mici,
/// cel puțin 4 litere și nu din lista celor uzuale.
Set<String> cuvinteCheie(String text) =>
    normalizeaza(text)
        .split(RegExp(r'[^a-z0-9]+'))
        .where((c) => c.length >= 4 && !_uzuale.contains(c))
        .toSet();

/// Două cuvinte se potrivesc dacă au un început comun suficient de lung,
/// ca să prindă formele cu articol sau la plural: „robinet”/„robinetul”,
/// „priza”/„prize”. Prefixul cerut: 3–5 litere, după lungimea cuvintelor.
bool cuvinteSePotrivesc(String a, String b) {
  final n = a.length < b.length ? a.length : b.length;
  final necesar = (n - 1).clamp(3, 5);
  if (a.length < necesar || b.length < necesar) return false;
  return a.substring(0, necesar) == b.substring(0, necesar);
}

/// Problemele publicate sau rezolvate cu cuvinte în comun cu [titlu] și
/// [descriere], de la cele mai asemănătoare. Un cuvânt comun din titlu
/// contează dublu. [exclude] e problema care se modifică (să nu apară ea).
List<Problema> problemeSimilare(
  Iterable<Problema> probleme, {
  required String titlu,
  required String descriere,
  String? exclude,
  int limita = 3,
}) {
  final cautate = cuvinteCheie('$titlu $descriere');
  if (cautate.isEmpty) return [];

  final cuScor = <(Problema, int)>[];
  for (final p in probleme) {
    if (!stariCautabile.contains(p.stare) || p.id == exclude) continue;
    final dinTitlu = cuvinteCheie(p.titlu);
    final dinDescriere = cuvinteCheie(p.descriere);
    var scor = 0;
    for (final c in cautate) {
      if (dinTitlu.any((x) => cuvinteSePotrivesc(c, x))) {
        scor += 2;
      } else if (dinDescriere.any((x) => cuvinteSePotrivesc(c, x))) {
        scor += 1;
      }
    }
    if (scor > 0) cuScor.add((p, scor));
  }
  cuScor.sort((a, b) {
    final s = b.$2.compareTo(a.$2);
    if (s != 0) return s;
    return (b.$1.dataPublicarii ?? DateTime(0)).compareTo(
      a.$1.dataPublicarii ?? DateTime(0),
    );
  });
  return cuScor.take(limita).map((e) => e.$1).toList();
}
