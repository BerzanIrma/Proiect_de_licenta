import 'package:asistenta_casnica/data/models/categorie.dart';

/// Categoriile cunoscute de aplicație. Id-urile text sunt stabile: de ele
/// depind iconițele și sugestia automată. Se folosesc cât timp lista din
/// baza de date nu a fost încă citită (sau nu poate fi citită).
const categoriiImplicite = <Categorie>[
  Categorie(id: 'electrocasnice', denumire: 'Electrocasnice'),
  Categorie(id: 'instalatii_sanitare', denumire: 'Instalații sanitare'),
  Categorie(id: 'electricitate', denumire: 'Electricitate'),
  Categorie(id: 'incalzire_climatizare', denumire: 'Încălzire și climatizare'),
  Categorie(id: 'reparatii_intretinere', denumire: 'Reparații și întreținere'),
  Categorie(id: 'curatenie_igiena', denumire: 'Curățenie și igienă'),
];

/// Categoriile afișate în ecrane. Pornesc cu [categoriiImplicite] și se
/// înlocuiesc cu cele din baza de date prin [actualizeazaCategorii].
List<Categorie> categorii = List.of(categoriiImplicite);

/// Id-ul text din aplicație → id-ul numeric din tabelul „categorii”.
final Map<String, int> _idServer = {};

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

/// Înlocuiește categoriile cu rândurile citite din tabelul „categorii”
/// (`id`, `denumire`). O categorie cunoscută își păstrează id-ul text (după
/// denumire); una nouă primește id-ul `cat_<id>`.
void actualizeazaCategorii(List<Map<String, dynamic>> randuri) {
  final noi = <Categorie>[];
  final iduri = <String, int>{};
  for (final r in randuri) {
    final idServer = (r['id'] as num).toInt();
    final denumire = (r['denumire'] as String).trim();
    final cunoscuta = categoriiImplicite
        .where((c) => c.denumire == denumire)
        .firstOrNull;
    final id = cunoscuta?.id ?? 'cat_$idServer';
    noi.add(Categorie(id: id, denumire: denumire));
    iduri[id] = idServer;
  }
  if (noi.isEmpty) return;
  categorii = noi;
  _idServer
    ..clear()
    ..addAll(iduri);
}

/// Revine la [categoriiImplicite] (pentru teste).
void reseteazaCategorii() {
  categorii = List.of(categoriiImplicite);
  _idServer.clear();
}

Categorie? categoriaDupaId(String id) {
  for (final c in categorii) {
    if (c.id == id) return c;
  }
  return null;
}
