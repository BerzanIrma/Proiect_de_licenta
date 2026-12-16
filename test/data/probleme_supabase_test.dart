import 'dart:io';

import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository_supabase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Rândurile din tabelul „categorii”, ca în schema.sql.
final randuriCategorii = [
  {'id': 1, 'denumire': 'Electrocasnice'},
  {'id': 2, 'denumire': 'Instalații sanitare'},
  {'id': 3, 'denumire': 'Electricitate'},
  {'id': 4, 'denumire': 'Încălzire și climatizare'},
  {'id': 5, 'denumire': 'Reparații și întreținere'},
  {'id': 6, 'denumire': 'Curățenie și igienă'},
];

Map<String, dynamic> rand({
  Object id = 42,
  String stare = 'publicata',
  String? stearsaLa,
  int? idCategorie = 2,
  String? numeAutor = 'Elena Rusu',
}) => {
  'id': id,
  'titlu': 'Robinetul picură',
  'descriere': 'Robinetul din bucătărie picură toată noaptea.',
  'nivel_urgenta': 'ridicat',
  'stare': stare,
  'id_autor': 'uuid-elena',
  'id_categorie': idCategorie,
  'data_publicare': '2026-12-01T10:00:00+00:00',
  'stearsa_la': stearsaLa,
  'profiluri': numeAutor == null ? null : {'nume': numeAutor},
  // în ordinea primită de la server, nu neapărat a încărcării
  'imagini': [
    {'id': 12, 'cale_fisier': 'uuid-elena/b.jpg'},
    {'id': 11, 'cale_fisier': 'uuid-elena/a.jpg'},
  ],
};

void main() {
  setUp(reseteazaCategorii);
  tearDown(reseteazaCategorii);

  test('fără Supabase conectat se folosește varianta locală', () {
    expect(ProblemeRepository(), isA<ProblemeRepositoryLocal>());
  });

  group('categorii', () {
    test('din baza de date, cu id-urile cunoscute ale aplicației', () {
      expect(categoriiDinServer, isFalse);
      actualizeazaCategorii([
        ...randuriCategorii,
        {'id': 9, 'denumire': 'Grădină'},
      ]);
      expect(categoriiDinServer, isTrue);
      expect(categorii.length, 7);
      expect(categorii[1].id, 'instalatii_sanitare');
      expect(categorii.last.id, 'cat_9');
      expect(categorii.last.denumire, 'Grădină');
      expect(idServerCategorie('electricitate'), 3);
      expect(idCategorieDinServer(9), 'cat_9');
    });

    test('o listă goală din baza de date nu șterge categoriile', () {
      actualizeazaCategorii([]);
      expect(categorii.length, 6);
      expect(categoriiDinServer, isFalse);
    });
  });

  group('rând → problemă', () {
    setUp(() => actualizeazaCategorii(randuriCategorii));

    test('câmpurile și numele autorului', () {
      final p = problemaDinRand(rand());
      expect(p.id, '42');
      expect(p.idCategorie, 'instalatii_sanitare');
      expect(p.urgenta, NivelUrgenta.ridicat);
      expect(p.stare, StareProblema.publicata);
      expect(p.idAutor, 'uuid-elena');
      expect(p.numeAutor, 'Elena Rusu');
      expect(p.dataPublicarii, DateTime.utc(2026, 12, 1, 10).toLocal());
      expect(p.fotografii, ['uuid-elena/a.jpg', 'uuid-elena/b.jpg']);
    });

    test('toate stările din schemă', () {
      for (final s in StareProblema.values) {
        expect(stareDinServer(stareServer(s)), s);
        expect(problemaDinRand(rand(stare: stareServer(s))).stare, s);
      }
      expect(stareServer(StareProblema.inCompletare), 'in_completare');
      expect(() => stareDinServer('alta'), throwsFormatException);
    });

    test('ștearsă de autor (stearsa_la) apare ca eliminată', () {
      final p = problemaDinRand(rand(stearsaLa: '2026-12-02T08:00:00Z'));
      expect(p.stare, StareProblema.eliminata);
    });

    test('fără categorie sau fără profil', () {
      final p = problemaDinRand(rand(idCategorie: null, numeAutor: null));
      expect(p.idCategorie, '');
      expect(p.numeAutor, isNull);
    });
  });

  group('problemă → rând', () {
    const p = Problema(
      id: '',
      titlu: 'Priza face scântei',
      descriere: 'Priza din sufragerie face scântei la fiecare folosire.',
      idCategorie: 'electricitate',
      urgenta: NivelUrgenta.mediu,
      stare: StareProblema.publicata,
      idAutor: 'uuid-elena',
    );

    test('categoria devine id-ul numeric din baza de date', () {
      actualizeazaCategorii(randuriCategorii);
      expect(continutPentruServer(p), {
        'titlu': p.titlu,
        'descriere': p.descriere,
        'nivel_urgenta': 'mediu',
        'id_categorie': 3,
      });
    });

    test('categorie necunoscută pe server: mesaj în română', () {
      expect(
        () => continutPentruServer(p),
        throwsA(
          isA<ProblemeException>().having(
            (e) => e.mesaj,
            'mesaj',
            MesajeProbleme.categorieLipsa,
          ),
        ),
      );
    });
  });

  group('erori → mesaje în română', () {
    String mesaj(Object e) => mesajPentruEroareProbleme(e).mesaj;
    PostgrestException pg(String cod, [String text = 'x']) =>
        PostgrestException(message: text, code: cod);

    test('fără internet', () {
      expect(
        mesaj(const SocketException('Failed host lookup')),
        MesajeProbleme.faraInternet,
      );
      expect(
        mesaj(Exception('ClientException: Connection closed')),
        MesajeProbleme.faraInternet,
      );
    });

    test('erorile bazei de date', () {
      expect(mesaj(pg('42501')), MesajeProbleme.faraDrept);
      expect(mesaj(pg('23514')), MesajeProbleme.textInvalid);
      expect(mesaj(pg('23503')), MesajeProbleme.legaturaLipsa);
      expect(mesaj(pg('PGRST301')), MesajeProbleme.sesiuneExpirata);
      expect(mesaj(pg('42P01')), MesajeProbleme.serverNepregatit);
      expect(mesaj(pg('XX000')), MesajeProbleme.server);
    });

    test('mesajul trigger-elor (deja în română) ajunge în aplicație', () {
      expect(
        mesaj(pg('P0001', 'Numai autorul poate marca problema ca rezolvată.')),
        'Numai autorul poate marca problema ca rezolvată.',
      );
    });

    test('altă eroare: mesaj general', () {
      expect(mesaj(StateError('?')), MesajeProbleme.necunoscuta);
      expect(mesajEroare(StateError('?'), 'Implicit.'), 'Implicit.');
      expect(
        mesajEroare(const ProblemeException('Din server.'), 'Implicit.'),
        'Din server.',
      );
    });
  });
}
