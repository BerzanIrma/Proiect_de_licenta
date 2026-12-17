import 'package:asistenta_casnica/core/limba/limba.dart';

class Categorie {
  /// Id-ul din aplicație: codul stabil al celor 6 categorii inițiale
  /// (`electrocasnice`, …) sau `cat_<id din baza de date>` pentru cele
  /// adăugate de administrator.
  final String id;

  /// Numele în română (coloana `denumire`).
  final String denumire;

  /// Numele în rusă (coloana `denumire_ru`); null cât timp lista vine din
  /// aplicație (fără server) sau dacă baza de date nu îl are încă.
  final String? denumireRu;

  /// false = ascunsă de administrator: nu mai poate fi aleasă la probleme
  /// noi, dar problemele vechi o păstrează.
  final bool activa;

  const Categorie({
    required this.id,
    required this.denumire,
    this.denumireRu,
    this.activa = true,
  });

  /// Numele afișat, în limba interfeței: cel din baza de date; pentru cele
  /// 6 categorii inițiale, fără numele rusesc din baza de date, cel din
  /// fișierele de limbă.
  String get nume {
    if (limbaCurenta == Limba.ru) {
      final ru = denumireRu?.trim();
      if (ru != null && ru.isNotEmpty) return ru;
      return _numeInitial ?? denumire;
    }
    return denumire;
  }

  String? get _numeInitial => switch (id) {
    'electrocasnice' => tx.categorieElectrocasnice,
    'instalatii_sanitare' => tx.categorieInstalatiiSanitare,
    'electricitate' => tx.categorieElectricitate,
    'incalzire_climatizare' => tx.categorieIncalzire,
    'reparatii_intretinere' => tx.categorieReparatii,
    'curatenie_igiena' => tx.categorieCuratenie,
    _ => null,
  };

  Categorie copyWith({String? denumire, String? denumireRu, bool? activa}) =>
      Categorie(
        id: id,
        denumire: denumire ?? this.denumire,
        denumireRu: denumireRu ?? this.denumireRu,
        activa: activa ?? this.activa,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'denumire': denumire,
    'denumire_ru': denumireRu,
    'activa': activa,
  };

  factory Categorie.fromJson(Map<String, dynamic> j) => Categorie(
    id: j['id'] as String,
    denumire: j['denumire'] as String,
    denumireRu: j['denumire_ru'] as String?,
    activa: j['activa'] as bool? ?? true,
  );

  @override
  bool operator ==(Object other) => other is Categorie && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Cuvintele-cheie ale unei categorii, pe limbi (pentru sugestia automată).
class CuvinteCategorie {
  final List<String> ro;
  final List<String> ru;
  const CuvinteCategorie({this.ro = const [], this.ru = const []});

  static const gol = CuvinteCategorie();

  List<String> get toate => [...ro, ...ru];
}
