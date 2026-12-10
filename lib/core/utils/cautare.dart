import 'package:asistenta_casnica/data/models/problema.dart';

const _faraDiacritice = {
  'ă': 'a',
  'â': 'a',
  'î': 'i',
  'ș': 's',
  'ş': 's',
  'ț': 't',
  'ţ': 't',
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ï': 'i',
  'ó': 'o',
  'ö': 'o',
  'ô': 'o',
  'ú': 'u',
  'ü': 'u',
  'ç': 'c',
};

/// Text pentru comparat: litere mici, fără diacritice („Încălzire” -> „incalzire”).
String normalizeaza(String text) {
  final mic = text.toLowerCase();
  final b = StringBuffer();
  for (final c in mic.split('')) {
    b.write(_faraDiacritice[c] ?? c);
  }
  return b.toString();
}

/// Doar problemele publicate sau rezolvate apar în căutare.
const stariCautabile = {StareProblema.publicata, StareProblema.rezolvata};

/// Problemele care se potrivesc: fiecare cuvânt din [text] apare în titlu
/// sau în descriere (oriunde, în orice ordine), plus filtrele opționale.
List<Problema> cauta(
  Iterable<Problema> probleme, {
  String text = '',
  String? idCategorie,
  NivelUrgenta? urgenta,
}) {
  final cuvinte = normalizeaza(text)
      .split(RegExp(r'\s+'))
      .where((c) => c.isNotEmpty)
      .toList();
  return probleme.where((p) {
    if (!stariCautabile.contains(p.stare)) return false;
    if (idCategorie != null && p.idCategorie != idCategorie) return false;
    if (urgenta != null && p.urgenta != urgenta) return false;
    if (cuvinte.isEmpty) return true;
    final continut = normalizeaza('${p.titlu} ${p.descriere}');
    return cuvinte.every(continut.contains);
  }).toList();
}
