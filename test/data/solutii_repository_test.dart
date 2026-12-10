import 'dart:convert';

import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/models/comentariu.dart';
import 'package:asistenta_casnica/data/models/solutie.dart';
import 'package:asistenta_casnica/data/models/vot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final repo = SolutiiRepository();
  const textBun = 'Strânge garnitura cu o cheie.';

  Future<Solutie> solutie(String idProblema, {String autor = 'ana@x.md'}) =>
      repo.adaugaSolutie(
        idProblema: idProblema,
        idAutor: autor,
        text: '  $textBun  ',
      );

  group('validări', () {
    test('soluție: 10–2000 caractere, după trim', () {
      expect(ValidariSolutie.solutie(''), 'Scrie o soluție.');
      expect(ValidariSolutie.solutie('   '), 'Scrie o soluție.');
      expect(
        ValidariSolutie.solutie('Prea scurt'.substring(0, 9)),
        'Soluția trebuie să aibă cel puțin 10 caractere.',
      );
      expect(ValidariSolutie.solutie('a' * 10), isNull);
      expect(ValidariSolutie.solutie('a' * 2000), isNull);
      expect(
        ValidariSolutie.solutie('a' * 2001),
        'Soluția poate avea cel mult 2000 de caractere.',
      );
    });

    test('comentariu: 1–1000 caractere', () {
      expect(ValidariSolutie.comentariu('  '), 'Scrie un comentariu.');
      expect(ValidariSolutie.comentariu('a'), isNull);
      expect(ValidariSolutie.comentariu('a' * 1000), isNull);
      expect(
        ValidariSolutie.comentariu('a' * 1001),
        'Comentariul poate avea cel mult 1000 de caractere.',
      );
    });
  });

  group('soluții', () {
    test(
      'adăugare: text curățat, ordine cronologică, numărare pe probleme',
      () async {
        final a = await solutie('p1');
        final b = await solutie('p1', autor: 'ion@x.md');
        await solutie('p2');

        expect(a.text, textBun);
        expect((await repo.solutiiPentru('p1')).map((s) => s.id), [a.id, b.id]);
        expect(await repo.numarPeProbleme(), {'p1': 2, 'p2': 1});
      },
    );

    test('textul invalid e respins și nu se salvează nimic', () async {
      await expectLater(
        repo.adaugaSolutie(idProblema: 'p1', idAutor: 'a', text: 'scurt'),
        throwsA(isA<TextInvalidException>()),
      );
      expect(await repo.solutiiPentru('p1'), isEmpty);
    });

    test('modificare: text nou și data modificării', () async {
      final s = await solutie('p1');
      expect(s.dataModificarii, isNull);
      final m = await repo.modificaSolutie(s.id, 'Schimbă garnitura de tot.');
      expect(m.text, 'Schimbă garnitura de tot.');
      expect(m.dataModificarii, isNotNull);
      expect(m.data, s.data);
      expect(
        (await repo.solutiiPentru('p1')).single.text,
        'Schimbă garnitura de tot.',
      );
      await expectLater(
        repo.modificaSolutie(s.id, 'x'),
        throwsA(isA<TextInvalidException>()),
      );
    });

    test(
      'ștergere logică: dispare din liste și din număr, datele rămân',
      () async {
        final s = await solutie('p1');
        await repo.stergeSolutie(s.id);
        expect(await repo.solutiiPentru('p1'), isEmpty);
        expect(await repo.numarPeProbleme(), isEmpty);

        final raw = (await SharedPreferences.getInstance()).getString(
          'solutii',
        )!;
        final salvata = Solutie.fromJson(
          (jsonDecode(raw) as List).single as Map<String, dynamic>,
        );
        expect(salvata.stearsa, isTrue);
        expect(salvata.text, textBun);

        await expectLater(
          repo.stergeSolutie(s.id),
          throwsA(isA<ElementNegasitException>()),
        );
        await expectLater(
          repo.modificaSolutie(s.id, textBun),
          throwsA(isA<ElementNegasitException>()),
        );
      },
    );

    test('soluțiile salvate înainte de pasul 7 se citesc', () async {
      SharedPreferences.setMockInitialValues({
        'solutii': jsonEncode([
          {
            'id': 's1',
            'idProblema': 'p1',
            'idAutor': 'a',
            'text': textBun,
            'data': DateTime(2026, 12, 1).toIso8601String(),
          },
        ]),
      });
      final s = (await repo.solutiiPentru('p1')).single;
      expect(s.stearsa, isFalse);
      expect(s.dataModificarii, isNull);
    });
  });

  group('comentarii', () {
    test('adăugare, ordine, ștergere logică', () async {
      final s = await solutie('p1');
      final c1 = await repo.adaugaComentariu(
        idSolutie: s.id,
        idAutor: 'ion@x.md',
        text: ' Merci! ',
      );
      final c2 = await repo.adaugaComentariu(
        idSolutie: s.id,
        idAutor: 'ana@x.md',
        text: 'A mers?',
      );
      expect(c1.text, 'Merci!');
      expect((await repo.comentariiPentru(s.id)).map((c) => c.id), [
        c1.id,
        c2.id,
      ]);

      await repo.stergeComentariu(c1.id);
      expect((await repo.comentariiPentru(s.id)).single.id, c2.id);
      final raw = (await SharedPreferences.getInstance()).getString(
        'comentarii',
      )!;
      final toate = (jsonDecode(raw) as List).map(
        (e) => Comentariu.fromJson(e as Map<String, dynamic>),
      );
      expect(toate.firstWhere((c) => c.id == c1.id).sters, isTrue);
    });

    test('comentariul gol sau prea lung e respins', () async {
      final s = await solutie('p1');
      await expectLater(
        repo.adaugaComentariu(idSolutie: s.id, idAutor: 'a', text: '   '),
        throwsA(isA<TextInvalidException>()),
      );
      await expectLater(
        repo.adaugaComentariu(idSolutie: s.id, idAutor: 'a', text: 'a' * 1001),
        throwsA(isA<TextInvalidException>()),
      );
      expect(await repo.comentariiPentru(s.id), isEmpty);
    });

    test('nu se poate comenta la o soluție ștearsă sau inexistentă', () async {
      final s = await solutie('p1');
      await repo.stergeSolutie(s.id);
      await expectLater(
        repo.adaugaComentariu(idSolutie: s.id, idAutor: 'a', text: 'Hm'),
        throwsA(isA<ElementNegasitException>()),
      );
      await expectLater(
        repo.adaugaComentariu(idSolutie: 'nu', idAutor: 'a', text: 'Hm'),
        throwsA(isA<ElementNegasitException>()),
      );
    });
  });

  group('voturi', () {
    Future<bool?> vot(
      String id,
      String cine,
      bool like, {
      TipTinta tip = TipTinta.solutie,
    }) => repo.voteaza(tip: tip, idTinta: id, idUtilizator: cine, like: like);

    test('like, retragere, schimbare în dislike; un vot de persoană', () async {
      final s = await solutie('p1'); // autor ana@x.md
      expect(await vot(s.id, 'ion@x.md', true), isTrue);
      expect(await vot(s.id, 'eva@x.md', true), isTrue);
      var r = (await repo.voturiPentru(TipTinta.solutie, [
        s.id,
      ], 'ion@x.md'))[s.id]!;
      expect((r.likes, r.dislikes, r.votulMeu), (2, 0, true));

      expect(await vot(s.id, 'ion@x.md', true), isNull); // același vot: retras
      r = (await repo.voturiPentru(TipTinta.solutie, [
        s.id,
      ], 'ion@x.md'))[s.id]!;
      expect((r.likes, r.dislikes, r.votulMeu), (1, 0, null));

      await vot(s.id, 'ion@x.md', true);
      expect(
        await vot(s.id, 'ion@x.md', false),
        isFalse,
      ); // votul opus îl înlocuiește
      r = (await repo.voturiPentru(TipTinta.solutie, [
        s.id,
      ], 'ion@x.md'))[s.id]!;
      expect((r.likes, r.dislikes, r.votulMeu), (1, 1, false));
    });

    test('voturile la comentarii sunt separate de cele la soluții', () async {
      final s = await solutie('p1');
      final c = await repo.adaugaComentariu(
        idSolutie: s.id,
        idAutor: 'ana@x.md',
        text: 'Hm',
      );
      await vot(c.id, 'ion@x.md', false, tip: TipTinta.comentariu);
      final rc = (await repo.voturiPentru(TipTinta.comentariu, [
        c.id,
      ], null))[c.id]!;
      expect((rc.likes, rc.dislikes, rc.votulMeu), (0, 1, null));
      final rs = (await repo.voturiPentru(TipTinta.solutie, [
        s.id,
      ], null))[s.id]!;
      expect((rs.likes, rs.dislikes), (0, 0));
    });

    test('autorul nu-și poate vota; țintele șterse nu se pot vota', () async {
      final s = await solutie('p1');
      await expectLater(
        vot(s.id, 'ana@x.md', true),
        throwsA(isA<VotPropriuException>()),
      );
      final c = await repo.adaugaComentariu(
        idSolutie: s.id,
        idAutor: 'ion@x.md',
        text: 'Hm',
      );
      await expectLater(
        vot(c.id, 'ion@x.md', true, tip: TipTinta.comentariu),
        throwsA(isA<VotPropriuException>()),
      );

      await repo.stergeComentariu(c.id);
      await expectLater(
        vot(c.id, 'ana@x.md', true, tip: TipTinta.comentariu),
        throwsA(isA<ElementNegasitException>()),
      );
      await repo.stergeSolutie(s.id);
      await expectLater(
        vot(s.id, 'ion@x.md', true),
        throwsA(isA<ElementNegasitException>()),
      );
      // Un id de comentariu nu e acceptat ca soluție.
      await expectLater(
        vot(c.id, 'eva@x.md', true),
        throwsA(isA<ElementNegasitException>()),
      );
    });
  });
}
