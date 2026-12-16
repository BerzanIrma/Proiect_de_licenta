import 'dart:async';
import 'dart:io';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/recompensa.dart';
import 'package:asistenta_casnica/data/models/solutie.dart';
import 'package:asistenta_casnica/data/repositories/recompense_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository_supabase.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/solutii/sectiune_solutii.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../helpers/auth_fals.dart';

/// Rândul unei soluții, ca în tabelul „solutii” cu [coloaneSolutie].
Map<String, dynamic> randSolutie({
  Object id = 7,
  String? stearsaLa,
  String? numeAutor = 'Ion Popa',
}) => {
  'id': id,
  'id_problema': 42,
  'id_autor': 'uuid-ion',
  'descriere': 'Strânge garnitura cu o cheie.',
  'data_adaugare': '2026-12-02T08:30:00+00:00',
  'stearsa_la': stearsaLa,
  'profiluri': numeAutor == null ? null : {'nume': numeAutor},
};

/// Soluțiile nu se pot încărca până când [conectat] devine true.
class SolutiiFaraInternet extends SolutiiRepositoryLocal {
  bool conectat = false;

  @override
  Future<List<Solutie>> solutiiPentru(String idProblema) async {
    if (!conectat) {
      throw mesajPentruEroareSolutii(const SocketException('Network is down'));
    }
    return super.solutiiPentru(idProblema);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('fără Supabase conectat se folosesc variantele locale', () {
    expect(SolutiiRepository(), isA<SolutiiRepositoryLocal>());
    expect(RecompenseRepository(), isA<RecompenseRepositoryLocal>());
  });

  group('rând → model', () {
    test('soluția, cu numele autorului din profiluri', () {
      final s = solutieDinRand(randSolutie());
      expect(s.id, '7');
      expect(s.idProblema, '42');
      expect(s.idAutor, 'uuid-ion');
      expect(s.text, 'Strânge garnitura cu o cheie.');
      expect(s.data.toUtc(), DateTime.utc(2026, 12, 2, 8, 30));
      expect(s.stearsa, isFalse);
      expect(s.numeAutor, 'Ion Popa');
    });

    test('soluție ștearsă și fără profil', () {
      final s = solutieDinRand(
        randSolutie(stearsaLa: '2026-12-03T00:00:00Z', numeAutor: null),
      );
      expect(s.stearsa, isTrue);
      expect(s.numeAutor, isNull);
    });

    test('comentariul', () {
      final c = comentariuDinRand({
        'id': 3,
        'id_solutie': 7,
        'id_autor': 'uuid-ana',
        'text': 'Mulțumesc, a mers!',
        'data_adaugare': '2026-12-02T09:00:00Z',
        'stearsa_la': null,
        'profiluri': {'nume': 'Ana'},
      });
      expect(c.id, '3');
      expect(c.idSolutie, '7');
      expect(c.idAutor, 'uuid-ana');
      expect(c.numeAutor, 'Ana');
      expect(c.sters, isFalse);
    });

    test('recompensele scrise de trigger-e', () {
      final utila = recompensaDinRand({
        'id': 1,
        'id_utilizator': 'uuid-ion',
        'tip': 'solutie_utila',
        'puncte': 10,
        'data_acordare': '2026-12-02T10:00:00Z',
        'id_problema': null,
        'id_solutie': 7,
        'solutii': {'id_problema': 42},
      });
      expect(utila.tip, TipRecompensa.evaluareBuna);
      expect(utila.puncte, 10);
      expect(utila.idProblema, '42');
      expect(utila.idSolutie, '7');

      final rezolvata = recompensaDinRand({
        'id': 2,
        'id_utilizator': 'uuid-ion',
        'tip': 'problema_rezolvata',
        'puncte': 5,
        'data_acordare': '2026-12-02T11:00:00Z',
        'id_problema': 42,
        'id_solutie': null,
        'solutii': null,
      });
      expect(rezolvata.tip, TipRecompensa.problemaRezolvata);
      expect(rezolvata.idProblema, '42');
      expect(rezolvata.idSolutie, isNull);
    });
  });

  test('media, numărul și nota mea din rândurile „evaluari”', () {
    final r = rezumatEvaluari(
      ['7', '8'],
      [
        {'id_solutie': 7, 'id_utilizator': 'uuid-ana', 'valoare': 5},
        {'id_solutie': 7, 'id_utilizator': 'uuid-eva', 'valoare': 4},
      ],
      'uuid-eva',
    );
    expect(r['7']!.medie, 4.5);
    expect(r['7']!.numar, 2);
    expect(r['7']!.notaMea, 4);
    expect(r['8']!.numar, 0);
    expect(r['8']!.notaMea, isNull);
  });

  group('erori în română', () {
    String mesaj(Object e) => mesajSolutii(mesajPentruEroareSolutii(e), '?');

    PostgrestException pg(String code, [String message = 'x']) =>
        PostgrestException(message: message, code: code);

    test('fără internet', () {
      for (final e in [
        const SocketException('Failed host lookup'),
        TimeoutException('lent'),
      ]) {
        expect(mesaj(e), MesajeSolutii.faraInternet);
      }
    });

    test('a doua evaluare a aceleiași soluții', () {
      expect(
        mesajPentruEroareSolutii(pg('23505')),
        isA<EvaluareExistentaException>(),
      );
      expect(
        mesaj(pg('23505')),
        'Ai evaluat deja această soluție. Nota nu se mai poate schimba.',
      );
    });

    test('propria soluție: mesajul trigger-ului fara_autoevaluare', () {
      expect(
        mesaj(pg('P0001', 'Nu îți poți evalua propria soluție.')),
        'Nu îți poți evalua propria soluție.',
      );
    });

    test('drepturi, text, sesiune, server nepregătit', () {
      expect(mesaj(pg('42501')), MesajeSolutii.faraDrept);
      expect(mesaj(pg('23514')), MesajeSolutii.textInvalid);
      expect(mesaj(pg('23503')), MesajeSolutii.legaturaLipsa);
      expect(mesaj(pg('PGRST301')), MesajeSolutii.sesiuneExpirata);
      expect(mesaj(pg('42P01')), MesajeSolutii.serverNepregatit);
      expect(mesaj(pg('XX000')), MesajeSolutii.server);
      expect(mesaj(StateError('?')), MesajeSolutii.necunoscuta);
    });

    test('excepțiile aplicației trec neschimbate', () {
      const e = TextInvalidException('Scrie o soluție.');
      expect(mesajPentruEroareSolutii(e), same(e));
      expect(mesaj(const VotPropriuException()), isNot('?'));
    });
  });

  testWidgets('fără internet: mesaj în română și „Reîncearcă”', (tester) async {
    final auth = AuthService(backend: AuthFals());
    final repo = SolutiiFaraInternet();
    await tester.runAsync(() async {
      await auth.init();
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
      await repo.adaugaSolutie(
        idProblema: 'p1',
        idAutor: 'ion@exemplu.md',
        text: 'Strânge garnitura cu o cheie.',
      );
    });
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SectiuneSolutii(
                problema: Problema(
                  id: 'p1',
                  titlu: 'Robinetul picură',
                  descriere: 'Picură toată noaptea, chiar și strâns tare.',
                  idCategorie: 'instalatii_sanitare',
                  urgenta: NivelUrgenta.mediu,
                  stare: StareProblema.publicata,
                  idAutor: 'ion@exemplu.md',
                  dataPublicarii: DateTime(2026, 12, 1),
                ),
                solutii: repo,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text(MesajeSolutii.faraInternet), findsOneWidget);

    repo.conectat = true;
    await tester.tap(find.byKey(const Key('reincarca_solutii')));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text(MesajeSolutii.faraInternet), findsNothing);
    expect(find.text('Strânge garnitura cu o cheie.'), findsOneWidget);
  });
}
