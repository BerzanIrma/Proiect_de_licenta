/// Sugerează o categorie după cuvintele din titlu și descriere.
/// Funcționează local, fără servicii externe.
///
/// Cuvintele-cheie sunt scrise fără diacritice și cu litere mici.
/// - Cuvintele de 5+ litere sunt rădăcini: „robinet” prinde și „robinetul”.
/// - Cuvintele mai scurte trebuie să apară exact („apa”, nu „apasa”).
/// - Expresiile cu spații trebuie să apară întocmai („aer conditionat”).
const _cuvinteCheie = <String, List<String>>{
  'electrocasnice': [
    'masina de spalat',
    'spalator',
    'frigider',
    'congelator',
    'cuptor',
    'microunde',
    'aragaz',
    'plita',
    'aspirator',
    'uscator',
    'fier de calcat',
    'hota',
    'centrifug',
    'stoarce',
    'tambur',
    'televizor',
    'mixer',
    'blender',
    'fierbator',
    'cafetier',
    'espressor',
    'electrocasnic',
  ],
  'instalatii_sanitare': [
    'chiuvet',
    'robinet',
    'sifon',
    'scurge',
    'scurgere',
    'teava',
    'tevi',
    'tevil',
    'picur',
    'toalet',
    'rezervor',
    'cada',
    'cazi',
    'dus',
    'dusul',
    'cabina de dus',
    'canalizar',
    'infund',
    'apa',
    'apei',
    'garnitur',
    'inunda',
    'hidrofor',
    'wc',
    'lavoar',
    'baterie de apa',
  ],
  'electricitate': [
    'priza',
    'prize',
    'intrerupator',
    'siguranta',
    'sigurante',
    'tablou electric',
    'scantei',
    'scurtcircuit',
    'bec',
    'becul',
    'becuri',
    'lustra',
    'curent',
    'cablu',
    'cabluri',
    'firele',
    'firul',
    'electric',
    'impamantare',
    'lumina',
    'luminile',
    'contor',
  ],
  'incalzire_climatizare': [
    'calorifer',
    'radiator',
    'centrala',
    'aer conditionat',
    'climatiz',
    'incalz',
    'termostat',
    'boiler',
    'caldura',
    'pompa de caldura',
    'ventilat',
    'soba',
    'sobei',
    'semineu',
    'horn',
    'gaz',
    'gazul',
    'termic',
    'racire',
  ],
  'reparatii_intretinere': [
    'usa',
    'usi',
    'usii',
    'usile',
    'geam',
    'fereastr',
    'perete',
    'pereti',
    'parchet',
    'gresie',
    'faianta',
    'balama',
    'yala',
    'broasca',
    'clanta',
    'tavan',
    'tencuial',
    'fisur',
    'crapat',
    'zugrav',
    'vopsea',
    'mobila',
    'sertar',
    'dulap',
    'acoperis',
    'jgheab',
    'scartai',
    'podea',
    'repara',
  ],
  'curatenie_igiena': [
    'mucegai',
    'igrasie',
    'miros',
    'mirose',
    'pata',
    'pete',
    'gandac',
    'soareci',
    'soarece',
    'furnic',
    'molii',
    'insecte',
    'plosnit',
    'curat',
    'dezinfect',
    'calcar',
    'murdar',
    'praf',
    'igien',
  ],
};

/// Întoarce id-ul categoriei sugerate sau null dacă nicio categorie nu are
/// un scor clar mai mare decât celelalte.
///
/// Scor: fiecare cuvânt-cheie găsit în titlu valorează 2, iar unul găsit doar
/// în descriere valorează 1. Sugerăm doar dacă cea mai bună categorie are
/// cel puțin 2 puncte și cu cel puțin 2 mai mult decât următoarea.
String? sugereazaCategorie(String titlu, String descriere) {
  final scoruri = scoruriCategorii(titlu, descriere);
  final ordonate = scoruri.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final prima = ordonate.first;
  final aDoua = ordonate.length > 1 ? ordonate[1].value : 0;
  if (prima.value >= 2 && prima.value - aDoua >= 2) return prima.key;
  return null;
}

/// Scorul fiecărei categorii (id -> puncte). Separat, ca să poată fi testat.
Map<String, int> scoruriCategorii(String titlu, String descriere) {
  final t = _Text(titlu);
  final d = _Text(descriere);
  return {
    for (final MapEntry(key: id, value: cuvinte) in _cuvinteCheie.entries)
      id: cuvinte.fold(
        0,
        (s, k) => s + (t.contine(k) ? 2 : (d.contine(k) ? 1 : 0)),
      ),
  };
}

class _Text {
  final String _padded; // „ cuvant1 cuvant2 ”, pentru expresii
  final List<String> _cuvinte;

  _Text(String s) : this._(_normalizeaza(s));
  _Text._(String n)
    : _padded = ' $n ',
      _cuvinte = n.split(' ').where((w) => w.isNotEmpty).toList();

  bool contine(String k) {
    if (k.contains(' ')) return _padded.contains(' $k');
    if (k.length >= 5) return _cuvinte.any((w) => w.startsWith(k));
    return _cuvinte.contains(k);
  }

  static String _normalizeaza(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
}
