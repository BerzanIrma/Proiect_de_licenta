import 'package:asistenta_casnica/core/utils/cautare.dart';
import 'package:asistenta_casnica/data/repositories/salvari_repository.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Problema p(
    String id,
    String titlu,
    String descriere, {
    String cat = 'electricitate',
    NivelUrgenta u = NivelUrgenta.mediu,
    StareProblema stare = StareProblema.publicata,
  }) => Problema(
    id: id,
    titlu: titlu,
    descriere: descriere,
    idCategorie: cat,
    urgenta: u,
    stare: stare,
    idAutor: 'a',
  );

  final probleme = [
    p(
      '1',
      'Încălzirea centrală nu pornește',
      'Centrala afișează eroare.',
      cat: 'incalzire_climatizare',
      u: NivelUrgenta.ridicat,
    ),
    p('2', 'Priza din baie', 'Scânteiază când bag ștecherul.'),
    p(
      '3',
      'Robinetul picură',
      'Garnitura pare uzată.',
      cat: 'instalatii_sanitare',
      stare: StareProblema.rezolvata,
      u: NivelUrgenta.scazut,
    ),
    p(
      '4',
      'Ciornă cu priză',
      'În completare.',
      stare: StareProblema.inCompletare,
    ),
    p('5', 'Priză ștearsă', 'Eliminată.', stare: StareProblema.eliminata),
  ];

  List<String> ids(List<Problema> l) => l.map((x) => x.id).toList();

  test('normalizare: litere mici, fără diacritice', () {
    expect(normalizeaza('Încălzire ȘI Țeavă'), 'incalzire si teava');
    expect(normalizeaza('şţ (sedilă)'), 'st (sedila)');
  });

  test('fără text: toate publicate sau rezolvate', () {
    expect(ids(cauta(probleme)), ['1', '2', '3']);
  });

  test('fără diacritice și fără litere mari, în titlu sau descriere', () {
    expect(ids(cauta(probleme, text: 'INCALZIREA')), ['1']);
    expect(ids(cauta(probleme, text: 'scanteiaza')), ['2']); // din descriere
    expect(ids(cauta(probleme, text: 'priză')), [
      '2',
    ]); // nu ciorna, nu cea ștearsă
    expect(ids(cauta(probleme, text: 'garnitura robinetul')), [
      '3',
    ]); // toate cuvintele
    expect(ids(cauta(probleme, text: 'priza centrala')), isEmpty);
  });

  test('filtre pe categorie și urgență, combinate cu textul', () {
    expect(ids(cauta(probleme, idCategorie: 'electricitate')), ['2']);
    expect(ids(cauta(probleme, urgenta: NivelUrgenta.scazut)), ['3']);
    expect(
      ids(cauta(probleme, text: 'priza', urgenta: NivelUrgenta.ridicat)),
      isEmpty,
    );
  });

  group('salvări', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    final repo = SalvariRepository();

    test('o salvare per utilizator și problemă, comutare, ordine', () async {
      expect(await repo.comuta('ana', 'p1'), isTrue);
      await Future.delayed(const Duration(milliseconds: 2));
      await repo.salveaza('ana', 'p2');
      await repo.salveaza('ana', 'p2'); // a doua oară: nimic
      await repo.salveaza('ion', 'p1');
      expect(await repo.salvate('ana'), ['p2', 'p1']);
      expect(await repo.salvate('ion'), ['p1']);

      expect(await repo.comuta('ana', 'p1'), isFalse);
      expect(await repo.esteSalvata('ana', 'p1'), isFalse);
      expect(await repo.esteSalvata('ion', 'p1'), isTrue); // a lui rămâne
    });
  });
}
