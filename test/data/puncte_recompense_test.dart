import 'package:asistenta_casnica/core/config/puncte.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/recompense_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/recompensa.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('niveluri', () {
    test('pragurile', () {
      expect(nivelPentru(0), Nivel.bronze);
      expect(nivelPentru(499), Nivel.bronze);
      expect(nivelPentru(500), Nivel.silver);
      expect(nivelPentru(1499), Nivel.silver);
      expect(nivelPentru(1500), Nivel.gold);
      expect(nivelPentru(99999), Nivel.gold);
    });

    test('progresul spre nivelul următor', () {
      expect(progresSpreUrmatorul(0), 0);
      expect(progresSpreUrmatorul(250), 0.5);
      expect(progresSpreUrmatorul(500), 0);
      expect(progresSpreUrmatorul(1000), 0.5);
      expect(progresSpreUrmatorul(1500), 1);
      expect(Nivel.gold.urmatorul, isNull);
    });
  });

  group('recompense', () {
    final recompense = RecompenseRepository();
    final probleme = ProblemeRepository();
    final solutii = SolutiiRepository();

    Future<Problema> problema({String autor = 'ion@x.md'}) => probleme.adauga(
      Problema(
        id: '',
        titlu: 'Robinetul picură',
        descriere: 'Picură toată noaptea.',
        idCategorie: 'instalatii_sanitare',
        urgenta: NivelUrgenta.mediu,
        stare: StareProblema.publicata,
        idAutor: autor,
        dataPublicarii: DateTime(2026, 12, 1),
      ),
    );

    Future<String> solutie(String idProblema) async =>
        (await solutii.adaugaSolutie(
          idProblema: idProblema,
          idAutor: 'ana@x.md',
          text: 'Schimbă garnitura.',
        )).id;

    test('+10 pentru nota 4 sau 5, cu toate datele recompensei', () async {
      final p = await problema();
      final s = await solutie(p.id);
      await solutii.evalueaza(idSolutie: s, idEvaluator: 'ion@x.md', nota: 5);

      final r = (await recompense.alUtilizatorului('ana@x.md')).single;
      expect(r.tip, TipRecompensa.evaluareBuna);
      expect(r.puncte, puncteEvaluareBuna);
      expect(r.idProblema, p.id);
      expect(r.idSolutie, s);
      expect(r.idEvaluator, 'ion@x.md');
      expect(r.nota, 5);
      expect(DateTime.now().difference(r.data).inMinutes, 0);
      expect(await recompense.puncte('ana@x.md'), 10);
      expect(await recompense.puncte('ion@x.md'), 0); // evaluatorul nu primește
    });

    test('notele 1–3 nu dau puncte', () async {
      final s = await solutie((await problema()).id);
      for (final n in [1, 2, 3]) {
        await solutii.evalueaza(idSolutie: s, idEvaluator: 'e$n@x.md', nota: n);
      }
      expect(await recompense.alUtilizatorului('ana@x.md'), isEmpty);
    });

    test(
      'nota se dă o singură dată (ca în schemă); punctele tot o dată',
      () async {
        final s = await solutie((await problema()).id);
        await solutii.evalueaza(idSolutie: s, idEvaluator: 'ion@x.md', nota: 5);
        await expectLater(
          solutii.evalueaza(idSolutie: s, idEvaluator: 'ion@x.md', nota: 2),
          throwsA(isA<EvaluareExistentaException>()),
        );
        expect(await recompense.puncte('ana@x.md'), 10);
        expect((await solutii.evaluariPentru([s], 'ion@x.md'))[s]!.notaMea, 5);

        // Alt evaluator: alte 10 puncte.
        await solutii.evalueaza(idSolutie: s, idEvaluator: 'eva@x.md', nota: 4);
        expect(await recompense.puncte('ana@x.md'), 20);
      },
    );

    test('o notă mică nu aduce puncte și nu se mai poate schimba', () async {
      final s = await solutie((await problema()).id);
      await solutii.evalueaza(idSolutie: s, idEvaluator: 'ion@x.md', nota: 2);
      expect(await recompense.puncte('ana@x.md'), 0);
      await expectLater(
        solutii.evalueaza(idSolutie: s, idEvaluator: 'ion@x.md', nota: 4),
        throwsA(isA<EvaluareExistentaException>()),
      );
      expect(await recompense.puncte('ana@x.md'), 0);
    });

    test('fără puncte pentru conținut șters', () async {
      final p = await problema();
      final s = await solutie(p.id);
      await solutii.stergeSolutie(s);
      await expectLater(
        solutii.evalueaza(idSolutie: s, idEvaluator: 'ion@x.md', nota: 5),
        throwsA(isA<ElementNegasitException>()),
      );

      final p2 = await problema();
      final s2 = await solutie(p2.id);
      await probleme.elimina(p2.id);
      await solutii.evalueaza(idSolutie: s2, idEvaluator: 'ion@x.md', nota: 5);
      expect(await recompense.alUtilizatorului('ana@x.md'), isEmpty);
    });

    test(
      'autorul nu-și poate evalua soluția; nota trebuie să fie 1–5',
      () async {
        final s = await solutie((await problema()).id);
        await expectLater(
          solutii.evalueaza(idSolutie: s, idEvaluator: 'ana@x.md', nota: 5),
          throwsA(isA<VotPropriuException>()),
        );
        await expectLater(
          solutii.evalueaza(idSolutie: s, idEvaluator: 'ion@x.md', nota: 6),
          throwsA(isA<ArgumentError>()),
        );
        expect(await recompense.alUtilizatorului('ana@x.md'), isEmpty);
      },
    );

    test('media și numărul evaluărilor', () async {
      final s = await solutie((await problema()).id);
      await solutii.evalueaza(idSolutie: s, idEvaluator: 'a@x.md', nota: 5);
      await solutii.evalueaza(idSolutie: s, idEvaluator: 'b@x.md', nota: 4);
      await solutii.evalueaza(idSolutie: s, idEvaluator: 'c@x.md', nota: 3);
      final e = (await solutii.evaluariPentru([s], 'b@x.md'))[s]!;
      expect((e.medie, e.numar, e.notaMea), (4.0, 3, 4));
      expect((await solutii.evaluariPentru([s], 'z@x.md'))[s]!.notaMea, isNull);
    });

    test('+5 la marcarea ca rezolvată, o singură dată pe problemă', () async {
      final p = await problema();
      await probleme.marcheazaRezolvata(p.id);
      var r = (await recompense.alUtilizatorului('ion@x.md')).single;
      expect(
        (r.tip, r.puncte, r.idProblema),
        (TipRecompensa.problemaRezolvata, 5, p.id),
      );

      // Modificată, publicată din nou și marcată iar: fără puncte noi.
      final rez = (await probleme.toate()).single;
      await probleme.modifica(rez.copyWith(stare: StareProblema.publicata));
      await probleme.marcheazaRezolvata(p.id);
      expect(await recompense.puncte('ion@x.md'), 5);

      await expectLater(
        probleme.marcheazaRezolvata(p.id),
        throwsA(isA<StateError>()),
      );
    });
  });
}
