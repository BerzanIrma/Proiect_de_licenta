import '../helpers/auth_fals.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ProblemeRepository – raportări', () {
    test('salvează în așteptare și refuză a doua raportare', () async {
      final repo = ProblemeRepository();
      final r = await repo.raporteaza(
        tip: TipContinut.solutie,
        idContinut: 's1',
        idUtilizator: 'elena@exemplu.md',
        motiv: MotivRaportare.spam,
        text: '   ',
      );
      expect(r.stare, StareRaportare.inAsteptare);
      expect(r.text, isNull);

      await expectLater(
        repo.raporteaza(
          tip: TipContinut.solutie,
          idContinut: 's1',
          idUtilizator: 'elena@exemplu.md',
          motiv: MotivRaportare.altul,
        ),
        throwsA(isA<RaportareDuplicataException>()),
      );

      // Alt utilizator sau alt tip de conținut cu același id: e permis.
      await repo.raporteaza(
        tip: TipContinut.solutie,
        idContinut: 's1',
        idUtilizator: 'ion@exemplu.md',
        motiv: MotivRaportare.ofensator,
        text: ' Jignește. ',
      );
      await repo.raporteaza(
        tip: TipContinut.comentariu,
        idContinut: 's1',
        idUtilizator: 'elena@exemplu.md',
        motiv: MotivRaportare.periculos,
      );

      final toate = await ProblemeRepositoryLocal().raportari();
      expect(toate, hasLength(3));
      expect(toate.where((r) => r.text == 'Jignește.'), hasLength(1));
      expect(
        await repo.aRaportat(
          tip: TipContinut.solutie,
          idContinut: 's1',
          idUtilizator: 'elena@exemplu.md',
        ),
        isTrue,
      );
    });

    test('decizia închide toate raportările aceluiași conținut', () async {
      final repo = ProblemeRepositoryLocal();
      Future<Raportare> raporteaza(String cine, String id) => repo.raporteaza(
        tip: TipContinut.problema,
        idContinut: id,
        idUtilizator: cine,
        motiv: MotivRaportare.periculos,
      );
      final r1 = await raporteaza('elena@exemplu.md', 'p1');
      await raporteaza('ion@exemplu.md', 'p1');
      final alta = await raporteaza('elena@exemplu.md', 'p2');

      final rezolvate = await repo.decideRaportarea(
        r1.id,
        DecizieModerare.ascunsa,
        'Instrucțiuni periculoase.',
      );
      expect(rezolvate, hasLength(2));
      expect(
        rezolvate.every((r) => r.stare == StareRaportare.acceptata),
        isTrue,
      );
      expect(rezolvate.first.motivDecizie, 'Instrucțiuni periculoase.');
      expect(
        (await repo.raportari(stare: StareRaportare.inAsteptare)).single.id,
        alta.id,
      );
      await expectLater(
        repo.decideRaportarea(r1.id, DecizieModerare.pastrata, 'Din nou.'),
        throwsStateError,
      );
      final pastrata = await repo.decideRaportarea(
        alta.id,
        DecizieModerare.pastrata,
        'Conținut în regulă.',
      );
      expect(pastrata.single.stare, StareRaportare.respinsa);
      expect(
        () => repo.decideRaportarea('lipsa', DecizieModerare.pastrata, 'x'),
        throwsStateError,
      );
    });
  });

  group('rol', () {
    test('rolul vine din „profiluri.rol”; orice altceva e utilizator', () {
      expect(rolDin('administrator'), RolUtilizator.administrator);
      expect(rolDin('utilizator'), RolUtilizator.utilizator);
      expect(rolDin(null), RolUtilizator.utilizator);
      expect(rolDin('Administrator '), RolUtilizator.utilizator);
    });

    test('contul nou e utilizator; rolul schimbat în bază se citește la '
        'următoarea pornire', () async {
      final auth = AuthService(backend: AuthFals());
      await auth.init();
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
      expect(auth.utilizator!.rol, RolUtilizator.utilizator);

      await AuthFals.seteazaRol(
        'elena@exemplu.md',
        RolUtilizator.administrator,
      );
      final dinNou = AuthService(backend: AuthFals());
      await dinNou.init();
      expect(dinNou.utilizator!.esteAdministrator, isTrue);
      expect(dinNou.utilizator!.rolConfirmat, isTrue);
    });

    test(
      'profil imposibil de citit: rol neconfirmat, apoi reverificat',
      () async {
        addTearDown(() => AuthFals.profilIndisponibil = false);
        final auth = AuthService(backend: AuthFals());
        await auth.init();
        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
        AuthFals.profilIndisponibil = true;
        final dinNou = AuthService(backend: AuthFals());
        await dinNou.init();
        expect(dinNou.utilizator!.rolConfirmat, isFalse);
        expect(await dinNou.reverificaRolul(), isFalse);
        AuthFals.profilIndisponibil = false;
        expect(await dinNou.reverificaRolul(), isTrue);
      },
    );
  });

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  /// Elena; cu [administrator], rolul ei din „baza de date” e administrator.
  Future<AuthService> autentificare(
    WidgetTester tester, {
    bool administrator = false,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(() async {
      await auth.init();
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
      if (administrator) {
        await AuthFals.seteazaRol(
          'elena@exemplu.md',
          RolUtilizator.administrator,
        );
        await auth.logout();
        await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
      }
    });
    return auth;
  }

  Problema problema({String autor = 'ion@exemplu.md'}) => Problema(
    id: 'p1',
    titlu: 'Robinetul picură',
    descriere: 'Picură toată noaptea, chiar și strâns tare.',
    idCategorie: 'instalatii_sanitare',
    urgenta: NivelUrgenta.ridicat,
    stare: StareProblema.publicata,
    idAutor: autor,
    dataPublicarii: DateTime(2026, 12, 1),
  );

  Future<void> deschideDetalii(
    WidgetTester tester, {
    Problema? p,
    Future<void> Function(SolutiiRepository)? pregateste,
  }) async {
    final auth = await autentificare(tester);
    if (pregateste != null) {
      await tester.runAsync(() => pregateste(SolutiiRepository()));
    }
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          theme: buildTheme(),
          home: ProblemDetailScreen(problema: p ?? problema()),
        ),
      ),
    );
    await asteapta(tester);
  }

  Future<void> completeazaSiTrimite(
    WidgetTester tester, {
    MotivRaportare motiv = MotivRaportare.spam,
    String? text,
  }) async {
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.byKey(Key('motiv_${motiv.name}')));
    await tester.pumpAndSettle();
    if (text != null) {
      await tester.enterText(find.byKey(const Key('text_raportare')), text);
    }
    await tester.tap(find.byKey(const Key('trimite_raportarea')));
    await asteapta(tester);
  }

  /// Ascunde mesajul de jos (poate acoperi butoane), aduce [f] în ecran și
  /// îl apasă.
  Future<void> apasa(WidgetTester tester, Finder f) async {
    for (final m in tester.stateList<ScaffoldMessengerState>(
      find.byType(ScaffoldMessenger),
    )) {
      m.hideCurrentSnackBar();
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await asteapta(tester);
  }

  Future<List<Raportare>> salvate(WidgetTester tester) async =>
      (await tester.runAsync(() => ProblemeRepositoryLocal().raportari()))!;

  testWidgets('raportează o problemă; a doua oară primește un mesaj', (
    tester,
  ) async {
    await deschideDetalii(tester);

    await tester.tap(find.byKey(const Key('raporteaza_problema')));
    await tester.pumpAndSettle();
    // Fără motiv ales, butonul e inactiv.
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('trimite_raportarea')))
          .onPressed,
      isNull,
    );
    await completeazaSiTrimite(
      tester,
      motiv: MotivRaportare.periculos,
      text: 'Sfat cu curent electric.',
    );
    expect(find.textContaining('Raportarea a fost trimisă'), findsOneWidget);

    final r = (await salvate(tester)).single;
    expect(r.tip, TipContinut.problema);
    expect(r.idContinut, 'p1');
    expect(r.idUtilizator, 'elena@exemplu.md');
    expect(r.motiv, MotivRaportare.periculos);
    expect(r.text, 'Sfat cu curent electric.');
    expect(r.stare, StareRaportare.inAsteptare);

    await tester.tap(find.byKey(const Key('raporteaza_problema')));
    await asteapta(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Ai raportat deja această problemă.'), findsOneWidget);
    expect(await salvate(tester), hasLength(1));
  });

  testWidgets('autorul nu își poate raporta problema', (tester) async {
    await deschideDetalii(tester, p: problema(autor: 'elena@exemplu.md'));
    expect(find.byKey(const Key('raporteaza_problema')), findsNothing);
  });

  testWidgets('raportează o soluție și un comentariu', (tester) async {
    late String idSolutie;
    late String idComentariu;
    await deschideDetalii(
      tester,
      pregateste: (r) async {
        final s = await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: 'Strânge garnitura cu o cheie.',
        );
        idSolutie = s.id;
        idComentariu = (await r.adaugaComentariu(
          idSolutie: s.id,
          idAutor: 'ion@exemplu.md',
          text: 'A mers la mine.',
        )).id;
      },
    );

    await apasa(tester, find.byKey(ValueKey('actiuni-solutie-$idSolutie')));
    // La soluția altcuiva, meniul are doar „Raportează”.
    expect(find.text('Modifică'), findsNothing);
    expect(find.text('Șterge'), findsNothing);
    await tester.tap(find.text('Raportează'));
    await tester.pumpAndSettle();
    await completeazaSiTrimite(tester);

    await apasa(tester, find.text('1 comentariu'));
    final steag = find.byKey(ValueKey('raporteaza-comentariu-$idComentariu'));
    await apasa(tester, steag);
    await completeazaSiTrimite(tester, motiv: MotivRaportare.ofensator);

    final r = await salvate(tester);
    expect(r.map((x) => (x.tip, x.idContinut)).toSet(), {
      (TipContinut.solutie, idSolutie),
      (TipContinut.comentariu, idComentariu),
    });

    await apasa(tester, steag);
    expect(find.text('Ai raportat deja acest comentariu.'), findsOneWidget);
  });
}
