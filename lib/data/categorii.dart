import 'package:asistenta_casnica/data/models/categorie.dart';

/// Categoriile cunoscute de aplicație. Id-urile text sunt stabile (coloana
/// `cod` din baza de date): de ele depind iconițele și lista de rezervă a
/// sugestiei automate. Se folosesc cât timp lista din baza de date nu a fost
/// încă citită (sau nu poate fi citită).
const categoriiImplicite = <Categorie>[
  Categorie(id: 'electrocasnice', denumire: 'Electrocasnice'),
  Categorie(id: 'instalatii_sanitare', denumire: 'Instalații sanitare'),
  Categorie(id: 'electricitate', denumire: 'Electricitate'),
  Categorie(id: 'incalzire_climatizare', denumire: 'Încălzire și climatizare'),
  Categorie(id: 'reparatii_intretinere', denumire: 'Reparații și întreținere'),
  Categorie(id: 'curatenie_igiena', denumire: 'Curățenie și igienă'),
];

/// Toate categoriile cunoscute: active și ascunse (cele ascunse doar dacă
/// baza de date le arată, adică pentru problemele vizibile sau pentru
/// administrator). Pornesc cu [categoriiImplicite] și se înlocuiesc prin
/// [actualizeazaCategorii].
List<Categorie> categorii = List.of(categoriiImplicite);

/// Categoriile care pot fi alese la o problemă nouă și în filtre.
List<Categorie> get categoriiActive =>
    categorii.where((c) => c.activa).toList();

/// Categoriile din formularul unei probleme: cele active și, la modificarea
/// unei probleme vechi, categoria ei, chiar dacă între timp a fost ascunsă.
List<Categorie> categoriiPentruProblema(String? idCategorieCurenta) => [
  for (final c in categorii)
    if (c.activa || c.id == idCategorieCurenta) c,
];

/// Id-ul text din aplicație → id-ul numeric din tabelul „categorii”.
final Map<String, int> _idServer = {};

/// Cuvintele-cheie din baza de date, după id-ul din aplicație. Goale cât
/// timp nu au fost citite (atunci sugestia folosește lista din aplicație).
final Map<String, CuvinteCategorie> _cuvinte = {};
bool _cuvinteDinServer = false;

/// Id-ul numeric din baza de date pentru o categorie, sau null dacă lista
/// din baza de date nu a fost încă citită.
int? idServerCategorie(String idCategorie) => _idServer[idCategorie];

/// Id-ul text din aplicație pentru id-ul numeric din baza de date.
String? idCategorieDinServer(int? idServer) {
  if (idServer == null) return null;
  for (final e in _idServer.entries) {
    if (e.value == idServer) return e.key;
  }
  return null;
}

bool get categoriiDinServer => _idServer.isNotEmpty;

/// true dacă [cuvinteCategorie] vin din baza de date.
bool get cuvinteDinServer => _cuvinteDinServer;

/// Cuvintele-cheie din baza de date ale categoriei [id] (goale dacă nu are
/// sau dacă nu au fost citite).
CuvinteCategorie cuvinteCategorie(String id) =>
    _cuvinte[id] ?? CuvinteCategorie.gol;

/// Id-ul din aplicație pentru un rând din „categorii”: codul stabil, dacă
/// îl are; altfel (baza de date fără coloana `cod`) după denumirea inițială;
/// altfel `cat_<id>`.
String _idAplicatie(Map<String, dynamic> r) {
  final idServer = (r['id'] as num).toInt();
  final cod = (r['cod'] as String?)?.trim();
  if (cod != null && categoriiImplicite.any((c) => c.id == cod)) return cod;
  if (!r.containsKey('cod')) {
    final denumire = (r['denumire'] as String).trim();
    final cunoscuta = categoriiImplicite
        .where((c) => c.denumire == denumire)
        .firstOrNull;
    if (cunoscuta != null) return cunoscuta.id;
  }
  return 'cat_$idServer';
}

/// Înlocuiește categoriile cu rândurile citite din tabelul „categorii”
/// (`id`, `denumire` și, după categorii_administrare.sql, `cod`,
/// `denumire_ru`, `activa`). O listă goală nu schimbă nimic.
void actualizeazaCategorii(List<Map<String, dynamic>> randuri) {
  final noi = <Categorie>[];
  final iduri = <String, int>{};
  for (final r in randuri) {
    final id = _idAplicatie(r);
    final ru = (r['denumire_ru'] as String?)?.trim();
    noi.add(
      Categorie(
        id: id,
        denumire: (r['denumire'] as String).trim(),
        denumireRu: ru == null || ru.isEmpty ? null : ru,
        activa: r['activa'] as bool? ?? true,
      ),
    );
    iduri[id] = (r['id'] as num).toInt();
  }
  if (noi.isEmpty) return;
  categorii = noi;
  _idServer
    ..clear()
    ..addAll(iduri);
}

/// Înlocuiește cuvintele-cheie cu rândurile din „categorie_cuvinte”
/// (`categorie_id`, `limba`, `cuvant`). Se apelează după
/// [actualizeazaCategorii], ca id-urile să fie cunoscute.
void actualizeazaCuvinte(List<Map<String, dynamic>> randuri) {
  final ro = <String, List<String>>{}, ru = <String, List<String>>{};
  for (final r in randuri) {
    final id = idCategorieDinServer((r['categorie_id'] as num?)?.toInt());
    final cuvant = (r['cuvant'] as String?)?.trim();
    if (id == null || cuvant == null || cuvant.isEmpty) continue;
    (r['limba'] == 'ru' ? ru : ro).putIfAbsent(id, () => []).add(cuvant);
  }
  _cuvinte
    ..clear()
    ..addAll({
      for (final id in {...ro.keys, ...ru.keys})
        id: CuvinteCategorie(ro: ro[id] ?? const [], ru: ru[id] ?? const []),
    });
  _cuvinteDinServer = true;
}

/// Varianta locală (fără Supabase): categoriile și cuvintele vin din
/// administrarea locală.
void actualizeazaLocal(
  List<Categorie> lista,
  Map<String, CuvinteCategorie> cuvinte,
) {
  if (lista.isEmpty) return;
  categorii = List.of(lista);
  _cuvinte
    ..clear()
    ..addAll(cuvinte);
  _cuvinteDinServer = true;
}

/// Revine la [categoriiImplicite] (pentru teste).
void reseteazaCategorii() {
  categorii = List.of(categoriiImplicite);
  _idServer.clear();
  _cuvinte.clear();
  _cuvinteDinServer = false;
}

Categorie? categoriaDupaId(String id) {
  for (final c in categorii) {
    if (c.id == id) return c;
  }
  return null;
}
