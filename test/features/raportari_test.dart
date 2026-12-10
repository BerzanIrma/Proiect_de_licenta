import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/profil/profile_screen.dart';
import 'package:asistenta_casnica/main.dart';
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

      final toate = await ProblemeRepository().raportari();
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

    test('rezolvarea schimbă starea', () async {
      final repo = ProblemeRepository();
      final r = await repo.raporteaza(
        tip: TipContinut.problema,
        idContinut: 'p1',
        idUtilizator: 'elena@exemplu.md',
        motiv: MotivRaportare.periculos,
      );
      await repo.rezolvaRaportarea(r.id);
      expect(await repo.raportari(stare: StareRaportare.inAsteptare), isEmpty);
      expect(
        (await repo.raportari(stare: StareRaportare.rezolvata)).single.id,
        r.id,
      );
      expect(() => repo.rezolvaRaportarea('lipsa'), throwsStateError);
    });
  });

  group('rol', () {
    test('conturile vechi, fără rol, sunt utilizatori', () {
      final u = Utilizator.fromJson({
        'nume': 'Elena',
        'email': 'elena@exemplu.md',
        'membruDin': '2026-01-01T00:00:00.000',
      });
      expect(u.rol, RolUtilizator.utilizator);
      expect(u.esteAdministrator, isFalse);
    });

    test(
      'contul de administrator de test se creează și se poate loga',
      () async {
        final auth = AuthService();
        await auth.init();
        expect(auth.autentificat, isFalse); // creat, dar nu conectat automat
        await auth.login(
          email: ' Admin@Asistenta.md ',
          parola: AuthService.parolaAdministratorTest,
        );
        expect(auth.utilizator!.email, AuthService.emailAdministratorTest);
        expect(auth.utilizator!.esteAdministrator, isTrue);

        // A doua pornire nu-l recreează și păstrează rolul din cont.
        final dinNou = AuthService();
        await dinNou.init();
        expect(dinNou.utilizator!.rol, RolUtilizator.administrator);
      },
    );

    test('fără contul de test, emailul nu are cont', () async {
      final auth = AuthService(contAdministratorDeTest: false);
      await auth.init();
      await expectLater(
        auth.login(
          email: AuthService.emailAdministratorTest,
          parola: AuthService.parolaAdministratorTest,
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test(
      'înregistrarea: mereu utilizator, emailul rezervat e respins',
      () async {
        final auth = AuthService();
        await auth.init();
        await expectLater(
          auth.register(
            nume: 'Intrus',
            email: '  ADMIN@asistenta.md',
            parola: 'secret1',
          ),
          throwsA(
            isA<AuthException>().having(
              (e) => e.mesaj,
              'mesaj',
              contains('rezervat'),
            ),
          ),
        );
        expect(auth.autentificat, isFalse);

        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
        expect(auth.utilizator!.rol, RolUtilizator.utilizator);
      },
    );
  });

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  /// Elena (utilizator obișnuit) sau, cu [administrator], contul de test.
  Future<AuthService> autentificare(
    WidgetTester tester, {
    bool administrator = false,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService();
    await tester.runAsync(() async {
      await auth.init();
      if (administrator) {
        await auth.login(
          email: AuthService.emailAdministratorTest,
          parola: AuthService.parolaAdministratorTest,
        );
      } else {
        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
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
      (await tester.runAsync(() => ProblemeRepository().raportari()))!;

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

  Future<void> deschideProfil(
    WidgetTester tester, {
    bool administrator = false,
    Future<void> Function()? pregateste,
  }) async {
    final auth = await autentificare(tester, administrator: administrator);
    if (pregateste != null) await tester.runAsync(pregateste);
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    await tester.tap(find.text('Profil').last);
    await asteapta(tester);
  }

  Finder administrare() =>
      find.byKey(const Key('administrare'), skipOffstage: false);

  testWidgets('utilizatorul obișnuit nu vede „Administrare”', (tester) async {
    await deschideProfil(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(administrare(), findsNothing);
    expect(find.text('Administrare', skipOffstage: false), findsNothing);
  });

  testWidgets('înregistrarea cu emailul rezervat arată un mesaj', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService();
    await tester.runAsync(auth.init);
    await tester.pumpWidget(App(auth: auth));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Creează unul'));
    await tester.pumpAndSettle();
    final campuri = find.byType(TextFormField);
    await tester.enterText(campuri.at(0), 'Intrus');
    await tester.enterText(campuri.at(1), AuthService.emailAdministratorTest);
    await tester.enterText(campuri.at(2), 'secret1');
    await tester.enterText(campuri.at(3), 'secret1');
    await tester.ensureVisible(find.textContaining('Accept regulile'));
    await tester.tap(find.textContaining('Accept regulile'));
    await tester.ensureVisible(find.text('Creează contul'));
    await tester.tap(find.text('Creează contul'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 600)),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Acest email este rezervat. Folosește altă adresă.'),
      findsOneWidget,
    );
    expect(auth.autentificat, isFalse);
  });

  testWidgets('administratorul: Profil → Raportări, ordonate și deschise', (
    tester,
  ) async {
    late String idComentariu;
    late String idRezolvata;
    await deschideProfil(
      tester,
      administrator: true,
      pregateste: () async {
        final probleme = ProblemeRepository();
        final p = await probleme.adauga(problema());
        final solutii = SolutiiRepository();
        final s = await solutii.adaugaSolutie(
          idProblema: p.id,
          idAutor: 'ion@exemplu.md',
          text: 'Strânge garnitura cu o cheie.',
        );
        idComentariu = (await solutii.adaugaComentariu(
          idSolutie: s.id,
          idAutor: 'ion@exemplu.md',
          text: 'A mers la mine.',
        )).id;
        // Cea mai veche, apoi rezolvată: trebuie să fie ultima.
        idRezolvata = (await probleme.raporteaza(
          tip: TipContinut.problema,
          idContinut: p.id,
          idUtilizator: 'ana@exemplu.md',
          motiv: MotivRaportare.altul,
        )).id;
        await probleme.rezolvaRaportarea(idRezolvata);
        await Future.delayed(const Duration(milliseconds: 5));
        await probleme.raporteaza(
          tip: TipContinut.problema,
          idContinut: p.id,
          idUtilizator: 'elena@exemplu.md',
          motiv: MotivRaportare.periculos,
          text: 'Sfat cu curent electric.',
        );
        await Future.delayed(const Duration(milliseconds: 5));
        await probleme.raporteaza(
          tip: TipContinut.comentariu,
          idContinut: idComentariu,
          idUtilizator: 'elena@exemplu.md',
          motiv: MotivRaportare.ofensator,
        );
      },
    );

    expect(administrare(), findsOneWidget);
    final intrare = find.byKey(const Key('deschide_raportari'));
    await tester.ensureVisible(intrare);
    await tester.pumpAndSettle();
    await tester.tap(intrare);
    await asteapta(tester);
    expect(find.widgetWithText(AppBar, 'Raportări'), findsOneWidget);
    expect(find.text('2 raportări în așteptare'), findsOneWidget);

    // Ordinea: în așteptare (cea mai nouă prima), apoi cea rezolvată.
    final carduri = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('raportare-'),
    );
    final tipuri = [
      for (final e in carduri.evaluate())
        find
            .descendant(
              of: find.byWidget(e.widget),
              matching: find.byType(Text),
            )
            .evaluate()
            .map((t) => (t.widget as Text).data)
            .whereType<String>()
            .first,
    ];
    expect(tipuri, ['Comentariu', 'Problemă', 'Problemă']);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('raportare-$idRezolvata')),
        matching: find.text('Rezolvată'),
      ),
      findsOneWidget,
    );
    expect(find.text('În așteptare'), findsNWidgets(2));
    expect(find.text('Sfat cu curent electric.'), findsOneWidget);
    expect(find.text('Fără detalii.'), findsNWidgets(2));
    expect(
      find.textContaining('Periculos', findRichText: true),
      findsOneWidget,
    );

    // Comentariul raportat se deschide cu discuția vizibilă.
    await tester.tap(find.text('Comentariu'));
    await asteapta(tester);
    expect(find.byType(ProblemDetailScreen), findsOneWidget);
    expect(find.text('A mers la mine.', skipOffstage: false), findsOneWidget);
    await tester.pageBack();
    await asteapta(tester);

    await tester.tap(find.text('Sfat cu curent electric.'));
    await asteapta(tester);
    expect(find.byType(ProblemDetailScreen), findsOneWidget);
    expect(find.text('Robinetul picură'), findsOneWidget);
  });

  testWidgets('conținutul șters nu se deschide, apare un mesaj', (
    tester,
  ) async {
    await deschideProfil(
      tester,
      administrator: true,
      pregateste: () async {
        final solutii = SolutiiRepository();
        final s = await solutii.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: 'Strânge garnitura cu o cheie.',
        );
        await solutii.stergeSolutie(s.id);
        await ProblemeRepository().raporteaza(
          tip: TipContinut.solutie,
          idContinut: s.id,
          idUtilizator: 'elena@exemplu.md',
          motiv: MotivRaportare.spam,
        );
      },
    );
    final intrare = find.byKey(const Key('deschide_raportari'));
    await tester.ensureVisible(intrare);
    await tester.pumpAndSettle();
    await tester.tap(intrare);
    await asteapta(tester);
    await tester.tap(find.text('Soluție'));
    await asteapta(tester);
    expect(find.byType(ProblemDetailScreen), findsNothing);
    expect(find.text('Soluția raportată a fost ștearsă.'), findsOneWidget);
  });
}
