import 'package:asistenta_casnica/data/categorii.dart';

/// Sugerează o categorie după cuvintele din titlu și descriere.
/// Funcționează local, fără servicii externe.
///
/// Cuvintele-cheie vin din baza de date (tabelul `categorie_cuvinte`, pe
/// care administratorul le editează în Gestionare → Categorii), în română și
/// în rusă. Listele de mai jos sunt doar REZERVA pentru cele 6 categorii
/// inițiale, cât timp cuvintele din baza de date nu au putut fi citite (ex.
/// fără internet). Sunt aceleași ca seed-ul din
/// supabase/categorii_administrare.sql (un test verifică asta).
///
/// Potrivirea (vezi [cuvantulApare]):
/// - literele mari și diacriticele nu contează („Chiuvetă” = „chiuveta”);
/// - cuvintele de cel mult 4 litere trebuie să apară exact („apa”, nu
///   „apasa”), ca să nu dea sugestii false;
/// - la cuvintele de 5+ litere se ignoră o vocală finală și se caută
///   începutul cuvântului: „chiuvetă” prinde „chiuvetei”, „robinet” prinde
///   „robinetul”, «раковина» prinde «раковины»;
/// - expresiile cu spații trebuie să apară întocmai („aer conditionat”).

/// Rezerva în română (lista folosită de aplicație înainte de pasul 11c).
const cuvinteRezervaRo = <String, List<String>>{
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

/// Rezerva în rusă (lista de pornire scrisă la pasul 11c; de verificat de un
/// vorbitor de rusă). Unele sunt rădăcini intenționat („стиральн”).
const cuvinteRezervaRu = <String, List<String>>{
  'electrocasnice': [
    'холодильник',
    'морозильник',
    'стиральн',
    'посудомоечн',
    'духовк',
    'микроволновк',
    'электроплит',
    'варочн',
    'пылесос',
    'сушилк',
    'утюг',
    'утюга',
    'вытяжк',
    'телевизор',
    'блендер',
    'миксер',
    'чайник',
    'кофеварк',
    'кофемашин',
    'отжим',
    'барабан',
    'стирк',
    'бытовая техника',
  ],
  'instalatii_sanitare': [
    'кран',
    'крана',
    'смесител',
    'раковин',
    'мойк',
    'сифон',
    'слив',
    'засор',
    'труба',
    'протечк',
    'течь',
    'капает',
    'унитаз',
    'бачок',
    'бачк',
    'ванна',
    'душ',
    'душев',
    'канализац',
    'прокладк',
    'водопровод',
    'вода',
    'воды',
    'затоп',
    'сантехник',
    'потоп',
  ],
  'electricitate': [
    'розетк',
    'выключател',
    'щиток',
    'щитк',
    'искр',
    'искрит',
    'замыкан',
    'короткое замыкание',
    'лампочк',
    'люстр',
    'свет',
    'света',
    'провод',
    'кабел',
    'электрич',
    'электрик',
    'заземлен',
    'счетчик',
    'напряжен',
    'ток',
    'пробки',
  ],
  'incalzire_climatizare': [
    'батарея',
    'радиатор',
    'котел',
    'котла',
    'отоплен',
    'кондиционер',
    'термостат',
    'бойлер',
    'водонагревател',
    'тепло',
    'холодно',
    'обогрев',
    'вентиляц',
    'вентилятор',
    'печь',
    'печк',
    'камин',
    'дымоход',
    'газ',
    'газа',
    'газов',
    'теплый пол',
  ],
  'reparatii_intretinere': [
    'дверь',
    'окно',
    'окна',
    'стекл',
    'стена',
    'пол',
    'паркет',
    'ламинат',
    'плитк',
    'кафел',
    'петля',
    'замок',
    'замка',
    'ручка',
    'потолок',
    'потолк',
    'штукатурк',
    'трещин',
    'покрас',
    'краск',
    'мебел',
    'шкаф',
    'ящик',
    'крыша',
    'водосток',
    'скрип',
    'ремонт',
    'обои',
  ],
  'curatenie_igiena': [
    'плесен',
    'грибок',
    'сырост',
    'запах',
    'вонь',
    'пятно',
    'таракан',
    'мыши',
    'мышь',
    'крыса',
    'муравь',
    'моль',
    'клоп',
    'насеком',
    'уборк',
    'чистк',
    'дезинфекц',
    'накип',
    'грязь',
    'грязн',
    'пыль',
  ],
};

/// Cuvintele folosite acum pentru fiecare categorie ACTIVĂ: din baza de
/// date, dacă au fost citite; altfel rezerva (doar cele 6 inițiale o au).
Map<String, List<String>> cuvinteSugestie() => {
  for (final c in categoriiActive)
    c.id: cuvinteDinServer
        ? cuvinteCategorie(c.id).toate
        : [...?cuvinteRezervaRo[c.id], ...?cuvinteRezervaRu[c.id]],
};

/// Întoarce id-ul categoriei sugerate sau null dacă nicio categorie nu are
/// un scor clar mai mare decât celelalte.
///
/// Scor: fiecare cuvânt-cheie găsit în titlu valorează 2, iar unul găsit doar
/// în descriere valorează 1. Sugerăm doar dacă cea mai bună categorie are
/// cel puțin 2 puncte și cu cel puțin 2 mai mult decât următoarea.
String? sugereazaCategorie(String titlu, String descriere) {
  final scoruri = scoruriCategorii(titlu, descriere);
  if (scoruri.isEmpty) return null;
  final ordonate = scoruri.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final prima = ordonate.first;
  final aDoua = ordonate.length > 1 ? ordonate[1].value : 0;
  if (prima.value >= 2 && prima.value - aDoua >= 2) return prima.key;
  return null;
}

/// Scorul fiecărei categorii active (id -> puncte). Separat, ca să poată fi
/// testat.
Map<String, int> scoruriCategorii(String titlu, String descriere) {
  final t = TextNormalizat(titlu);
  final d = TextNormalizat(descriere);
  return {
    for (final MapEntry(key: id, value: cuvinte) in cuvinteSugestie().entries)
      // Formele de căutare, fără dubluri: „priza” și „prize” sunt aceeași
      // („priz…”) și se numără o singură dată.
      id: {for (final k in cuvinte) formaCautare(k)}
          .whereType<String>()
          .fold(0, (s, f) => s + (t.contine(f) ? 2 : (d.contine(f) ? 1 : 0))),
  };
}

/// true dacă [cuvant] (un cuvânt-cheie) apare în [text], după regulile de
/// mai sus.
bool cuvantulApare(String cuvant, String text) {
  final f = formaCautare(cuvant);
  return f != null && TextNormalizat(text).contine(f);
}

/// Forma în care se caută un cuvânt-cheie: normalizat; expresiile (cu
/// spații) și cuvintele de cel mult 4 litere rămân întregi; la celelalte se
/// taie o vocală finală și se adaugă „*” (= început de cuvânt). null pentru
/// un cuvânt gol.
String? formaCautare(String cuvant) {
  final k = normalizeazaText(cuvant);
  if (k.isEmpty) return null;
  if (k.contains(' ') || k.length <= 4) return k;
  final radacina = _vocaleFinale.contains(k[k.length - 1])
      ? k.substring(0, k.length - 1)
      : k;
  return '$radacina*';
}

const _vocaleFinale = 'aeiouаеиоуыэюяьй';

/// Litere mici, fără diacritice (ă â î ș ț → a a i s t, ё → е); orice nu e
/// literă latină, literă chirilică sau cifră devine spațiu.
String normalizeazaText(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ăâ]'), 'a')
    .replaceAll('î', 'i')
    .replaceAll(RegExp('[șş]'), 's')
    .replaceAll(RegExp('[țţ]'), 't')
    .replaceAll('ё', 'е')
    .replaceAll(RegExp(r'[^a-z0-9а-я]+'), ' ')
    .trim();

class TextNormalizat {
  final String _padded; // „ cuvant1 cuvant2 ”, pentru expresii
  final List<String> _cuvinte;

  TextNormalizat(String s) : this._(normalizeazaText(s));
  TextNormalizat._(String n)
    : _padded = ' $n ',
      _cuvinte = n.split(' ').where((w) => w.isNotEmpty).toList();

  /// [f] e o formă dată de [formaCautare]. O expresie trebuie să apară
  /// întocmai (ultimul ei cuvânt poate continua: „aer conditionatul”).
  bool contine(String f) {
    if (f.endsWith('*')) {
      final radacina = f.substring(0, f.length - 1);
      return _cuvinte.any((w) => w.startsWith(radacina));
    }
    if (f.contains(' ')) return _padded.contains(' $f');
    return _cuvinte.contains(f);
  }
}
