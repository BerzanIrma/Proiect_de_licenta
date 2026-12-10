import 'package:asistenta_casnica/data/models/categorie.dart';

/// Lista fixă de categorii. Id-urile sunt stabile: sunt salvate în probleme.
const categorii = <Categorie>[
  Categorie(id: 'electrocasnice', denumire: 'Electrocasnice'),
  Categorie(id: 'instalatii_sanitare', denumire: 'Instalații sanitare'),
  Categorie(id: 'electricitate', denumire: 'Electricitate'),
  Categorie(id: 'incalzire_climatizare', denumire: 'Încălzire și climatizare'),
  Categorie(id: 'reparatii_intretinere', denumire: 'Reparații și întreținere'),
  Categorie(id: 'curatenie_igiena', denumire: 'Curățenie și igienă'),
];

Categorie? categoriaDupaId(String id) {
  for (final c in categorii) {
    if (c.id == id) return c;
  }
  return null;
}
