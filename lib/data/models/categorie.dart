import 'package:asistenta_casnica/core/limba/limba.dart';

class Categorie {
  final String id;

  /// Denumirea din baza de date (în română); după ea se recunosc
  /// categoriile cunoscute.
  final String denumire;
  const Categorie({required this.id, required this.denumire});

  /// Numele afișat, în limba interfeței. O categorie necunoscută aplicației
  /// (adăugată mai târziu în baza de date) are doar [denumire].
  String get nume => switch (id) {
    'electrocasnice' => tx.categorieElectrocasnice,
    'instalatii_sanitare' => tx.categorieInstalatiiSanitare,
    'electricitate' => tx.categorieElectricitate,
    'incalzire_climatizare' => tx.categorieIncalzire,
    'reparatii_intretinere' => tx.categorieReparatii,
    'curatenie_igiena' => tx.categorieCuratenie,
    _ => denumire,
  };

  Map<String, dynamic> toJson() => {'id': id, 'denumire': denumire};

  factory Categorie.fromJson(Map<String, dynamic> j) =>
      Categorie(id: j['id'] as String, denumire: j['denumire'] as String);

  @override
  bool operator ==(Object other) => other is Categorie && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
