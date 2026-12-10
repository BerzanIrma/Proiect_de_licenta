import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/features/probleme/logica/sugestie_categorie.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sugerează după titlu, cu sau fără diacritice', () {
    expect(sugereazaCategorie('Robinetul picură', ''), 'instalatii_sanitare');
    expect(sugereazaCategorie('Priza face scântei', ''), 'electricitate');
    expect(sugereazaCategorie('Calorifer rece', ''), 'incalzire_climatizare');
    expect(sugereazaCategorie('MUCEGAI IN BAIE', ''), 'curatenie_igiena');
    expect(
      sugereazaCategorie('Masina de spalat nu stoarce', ''),
      'electrocasnice',
    );
    expect(sugereazaCategorie('Ușa scârțâie', ''), 'reparatii_intretinere');
  });

  test('fără cuvinte-cheie: nicio sugestie', () {
    expect(
      sugereazaCategorie('Ajutor', 'Nu știu ce să fac, vă rog ajutați-mă.'),
      isNull,
    );
  });

  test('un singur cuvânt doar în descriere nu ajunge', () {
    expect(
      sugereazaCategorie('Problemă', 'Ceva ciudat la frigider de ieri.'),
      isNull,
    );
    expect(
      sugereazaCategorie(
        'Problemă',
        'Frigiderul face zgomot și cuptorul la fel.',
      ),
      'electrocasnice',
    );
  });

  test('egalitate între categorii: nicio sugestie', () {
    // „priza” (electricitate) și „robinet” (sanitare), ambele în titlu.
    expect(sugereazaCategorie('Priza de lângă robinet', ''), isNull);
  });

  test('cuvintele scurte trebuie să apară exact', () {
    // „apasa” nu e „apa”, „frig” nu e „frigider”.
    expect(scoruriCategorii('Apăs butonul', '')['instalatii_sanitare'], 0);
  });

  test('toate categoriile au cuvinte-cheie', () {
    final s = scoruriCategorii('', '');
    expect(s.keys.toSet(), categorii.map((c) => c.id).toSet());
  });
}
