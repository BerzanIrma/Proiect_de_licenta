import '../../helpers/auth_fals.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/acasa.dart';

import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const solutieBuna = 'Strânge garnitura cu o cheie.';

  Problema problema({StareProblema stare = StareProblema.publicata}) =>
      Problema(
        id: 'p1',
        titlu: 'Robinetul picură',
        descriere: 'Picură toată noaptea, chiar și strâns tare.',
        idCategorie: 'instalatii_sanitare',
        urgenta: NivelUrgenta.ridicat,
        stare: stare,
        idAutor: 'ion@exemplu.md',
        dataPublicarii: DateTime(2026, 12, 1),
      );

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<AuthService> autentificare(WidgetTester tester) async {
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
    });
    return auth;
  }

  /// Deschide detaliile problemei, după ce [pregateste] a salvat date.
  Future<void> deschide(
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

  Finder lista() => find
      .descendant(
        of: find.byType(ProblemDetailScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> arata(WidgetTester tester, Finder f) async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Mesajul de jos (SnackBar) poate acoperi butoanele de la marginea listei.
    for (final m in tester.stateList<ScaffoldMessengerState>(
      find.byType(ScaffoldMessenger),
    )) {
      m.hideCurrentSnackBar();
    }
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(f, 150, scrollable: lista());
    await tester.pumpAndSettle();
  }

  Future<void> apasa(WidgetTester tester, Finder f) async {
    await arata(tester, f);
    await tester.tap(f);
    await asteapta(tester);
  }

  Future<void> scrie(WidgetTester tester, Key key, String text) async {
    await arata(tester, find.byKey(key));
    await tester.enterText(find.byKey(key), text);
    await tester.pump();
  }

  /// Deschide foaia „Propune o soluție” din bara de jos.
  Future<void> deschideFormular(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('bara_propunere')));
    await asteapta(tester);
    expect(find.byKey(const Key('propune_solutie')), findsOneWidget);
  }

  Future<void> publica(WidgetTester tester, String text) async {
    await deschideFormular(tester);
    await tester.enterText(find.byKey(const Key('propune_solutie')), text);
    await tester.tap(find.text('Publică soluția'));
    await asteapta(tester);
  }

  String numarSolutii(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('numar_solutii'))).data!;

  testWidgets(
    'fără soluții: mesajul de început, bara și butonul de propunere',
    (tester) async {
      await deschide(tester);
      await arata(
        tester,
        find.text('Nicio soluție încă. Fii primul care ajută.'),
      );
      expect(numarSolutii(tester), '0');
      expect(find.byKey(const Key('bara_propunere')), findsOneWidget);

      await apasa(tester, find.text('Propune o soluție'));
      expect(find.byKey(const Key('propune_solutie')), findsOneWidget);
    },
  );

  testWidgets('soluția goală sau prea scurtă e respinsă cu mesaj', (
    tester,
  ) async {
    await deschide(tester);
    await deschideFormular(tester);
    await tester.tap(find.text('Publică soluția'));
    await asteapta(tester);
    expect(find.text('Scrie o soluție.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('propune_solutie')), 'Scurt');
    await tester.tap(find.text('Publică soluția'));
    await asteapta(tester);
    expect(
      find.text('Soluția trebuie să aibă cel puțin 10 caractere.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('propune_solutie')),
      findsOneWidget,
    ); // foaia rămâne
    expect(
      await tester.runAsync(() => SolutiiRepository().solutiiPentru('p1')),
      isEmpty,
    );
  });

  testWidgets('publicare: apare cu autor, timp și insignă; ciorna se golește', (
    tester,
  ) async {
    await deschide(tester);
    await publica(tester, solutieBuna);

    expect(
      find.byKey(const Key('propune_solutie')),
      findsNothing,
    ); // foaia s-a închis
    expect(find.text('Soluția a fost publicată.'), findsOneWidget);
    await arata(tester, find.text(solutieBuna));
    expect(numarSolutii(tester), '1');
    expect(find.text('Elena Rusu'), findsWidgets);
    expect(find.text('acum'), findsOneWidget);
    expect(
      find.text('Nicio soluție încă. Fii primul care ajută.'),
      findsNothing,
    );

    await deschideFormular(tester);
    final camp = tester.widget<TextField>(
      find.byKey(const Key('propune_solutie')),
    );
    expect(camp.controller!.text, isEmpty);
  });

  testWidgets('ciorna rămâne dacă închizi foaia fără să publici', (
    tester,
  ) async {
    await deschide(tester);
    await deschideFormular(tester);
    await tester.enterText(
      find.byKey(const Key('propune_solutie')),
      'Încă mă gândesc',
    );
    await tester.tapAt(const Offset(200, 40)); // în afara foii
    await asteapta(tester);
    expect(find.byKey(const Key('propune_solutie')), findsNothing);

    await deschideFormular(tester);
    final camp = tester.widget<TextField>(
      find.byKey(const Key('propune_solutie')),
    );
    expect(camp.controller!.text, 'Încă mă gândesc');
  });

  testWidgets('autorul își modifică și își șterge soluția', (tester) async {
    await deschide(tester);
    await publica(tester, solutieBuna);

    await apasa(tester, find.byTooltip('Acțiuni soluție'));
    await tester.tap(find.text('Modifică').last);
    await asteapta(tester);
    await scrie(tester, const Key('modifica_solutie'), 'x');
    await apasa(tester, find.text('Salvează'));
    expect(
      find.text('Soluția trebuie să aibă cel puțin 10 caractere.'),
      findsOneWidget,
    );

    await scrie(
      tester,
      const Key('modifica_solutie'),
      'Schimbă garnitura de tot.',
    );
    await apasa(tester, find.text('Salvează'));
    expect(find.text('Schimbă garnitura de tot.'), findsOneWidget);
    expect(find.textContaining('· modificată'), findsOneWidget);

    await apasa(tester, find.byTooltip('Acțiuni soluție'));
    await tester.tap(find.text('Șterge'));
    await asteapta(tester);
    expect(find.text('Ștergi soluția?'), findsOneWidget);
    await tester.tap(find.text('Anulează'));
    await asteapta(tester);
    expect(find.text('Schimbă garnitura de tot.'), findsOneWidget);

    await apasa(tester, find.byTooltip('Acțiuni soluție'));
    await tester.tap(find.text('Șterge'));
    await asteapta(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Șterge'));
    await asteapta(tester);
    expect(find.text('Soluția a fost ștearsă.'), findsOneWidget);
    expect(find.text('Schimbă garnitura de tot.'), findsNothing);
    expect(
      find.text('Nicio soluție încă. Fii primul care ajută.'),
      findsOneWidget,
    );
  });

  testWidgets('la soluțiile și comentariile altora nu apar acțiunile', (
    tester,
  ) async {
    await deschide(
      tester,
      pregateste: (r) async {
        final s = await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: solutieBuna,
        );
        await r.adaugaComentariu(
          idSolutie: s.id,
          idAutor: 'ion@exemplu.md',
          text: 'A mers la mine.',
        );
      },
    );
    expect(find.text('A mers la mine.'), findsNothing); // discuția e strânsă
    await apasa(tester, find.text('1 comentariu'));
    await arata(tester, find.text('A mers la mine.'));
    expect(find.text(solutieBuna), findsOneWidget);
    expect(find.text('ion@exemplu.md'), findsWidgets); // cont necunoscut local
    expect(find.byTooltip('Acțiuni soluție'), findsNothing);
    expect(find.byTooltip('Șterge comentariul'), findsNothing);
    expect(
      find.byKey(const Key('comentariu')),
      findsOneWidget,
    ); // poate comenta, însă
  });

  testWidgets('comentarii: gol respins, publicare, ștergere de către autor', (
    tester,
  ) async {
    await deschide(
      tester,
      pregateste: (r) async {
        await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: solutieBuna,
        );
      },
    );
    await apasa(tester, find.text('Comentează'));
    await apasa(tester, find.byTooltip('Trimite comentariul'));
    expect(find.text('Scrie un comentariu.'), findsOneWidget);

    await scrie(tester, const Key('comentariu'), 'Mulțumesc, încerc diseară.');
    await apasa(tester, find.byTooltip('Trimite comentariul'));
    expect(find.text('Comentariul a fost publicat.'), findsOneWidget);
    expect(find.text('Mulțumesc, încerc diseară.'), findsOneWidget);
    // Câmpul rămâne deschis, gol, pentru încă un comentariu.
    final camp = tester.widget<TextField>(find.byKey(const Key('comentariu')));
    expect(camp.controller!.text, isEmpty);
    expect(find.text('1 comentariu'), findsOneWidget);

    await apasa(tester, find.byTooltip('Șterge comentariul'));
    expect(find.text('Ștergi comentariul?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Șterge'));
    await asteapta(tester);
    expect(find.text('Comentariul a fost șters.'), findsOneWidget);
    expect(find.text('Mulțumesc, încerc diseară.'), findsNothing);
  });

  testWidgets('problemă în completare: soluțiile se văd, dar nu se adaugă', (
    tester,
  ) async {
    await deschide(
      tester,
      p: problema(stare: StareProblema.inCompletare),
      pregateste: (r) async {
        await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: solutieBuna,
        );
      },
    );
    final mesaj = find.text(
      'Problema este în completare. Soluțiile se pot propune după ce e publicată din nou.',
    );
    await arata(tester, mesaj);
    expect(find.text(solutieBuna), findsOneWidget);
    expect(find.byKey(const Key('bara_propunere')), findsNothing);
    expect(find.text('Comentează'), findsNothing);
  });

  testWidgets('problemă soluționată: se pot propune în continuare', (
    tester,
  ) async {
    await deschide(tester, p: problema(stare: StareProblema.rezolvata));
    await publica(tester, solutieBuna);
    expect(numarSolutii(tester), '1');
  });

  testWidgets('numărul de soluții de pe cardul din Acasă se actualizează', (
    tester,
  ) async {
    final auth = await autentificare(tester);
    await tester.runAsync(() => ProblemeRepository().adauga(problema()));
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    await aratainAcasa(tester, find.text('Nicio soluție'));
    expect(find.text('Nicio soluție'), findsOneWidget);

    await tester.tap(find.text('Robinetul picură'));
    await asteapta(tester);
    await publica(tester, solutieBuna);
    await tester.tap(find.byType(BackButton).last);
    await asteapta(tester);
    await aratainAcasa(tester, find.text('1 soluție'));
    expect(find.text('1 soluție'), findsOneWidget);
  });

  /// Butonul de vot (după eticheta lui) din cardul care conține [text].
  /// Cardul unei soluții conține și comentariile ei; butoanele soluției sunt
  /// primele.
  Finder vot(String text, String eticheta) => find
      .descendant(
        of: find
            .ancestor(
              of: find.text(text),
              matching: find.byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    RegExp(r'^(solutie|comentariu)-')
                        .hasMatch((w.key as ValueKey<String>).value),
              ),
            )
            .first,
        matching: find.byTooltip(eticheta),
      )
      .first;

  String numar(WidgetTester tester, Finder buton) => tester
      .widgetList<Text>(find.descendant(of: buton, matching: find.byType(Text)))
      .last
      .data!;

  testWidgets('like / dislike la comentariul altcuiva', (tester) async {
    await deschide(
      tester,
      pregateste: (r) async {
        final s = await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: solutieBuna,
        );
        await r.adaugaComentariu(
          idSolutie: s.id,
          idAutor: 'ion@exemplu.md',
          text: 'A mers la mine.',
        );
      },
    );
    await apasa(tester, find.text('1 comentariu'));
    await arata(tester, find.text('A mers la mine.'));
    final like = vot('A mers la mine.', 'Îmi place');
    final dislike = vot('A mers la mine.', 'Nu îmi place');

    await apasa(tester, like);
    expect(numar(tester, like), '1');
    await apasa(tester, dislike); // schimbă votul
    expect((numar(tester, like), numar(tester, dislike)), ('0', '1'));
    await apasa(tester, dislike); // retrage votul
    expect(numar(tester, dislike), '0');
  });

  testWidgets('soluțiile nu mai au like/dislike, ci note 1–5', (tester) async {
    await deschide(
      tester,
      pregateste: (r) async {
        await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: solutieBuna,
        );
      },
    );
    await arata(tester, find.text(solutieBuna));
    expect(find.byTooltip('Îmi place'), findsNothing);
    expect(find.text('Nicio evaluare'), findsOneWidget);
    expect(find.text('Evaluează:'), findsOneWidget);

    await apasa(tester, find.byTooltip('Nota 4'));
    expect(find.text('Ai dat nota 4.'), findsOneWidget);
    expect(find.text('Nota ta:'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('media_evaluari'))).data,
      '4,0',
    );
    expect(find.text('1 evaluare'), findsOneWidget);

    // Nota e definitivă, ca în schemă: a doua apăsare doar explică.
    await apasa(tester, find.byTooltip('Nota 2'));
    expect(
      find.text(
        'Ai evaluat deja această soluție. Nota nu se mai poate schimba.',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('media_evaluari'))).data,
      '4,0',
    );
    expect(find.text('1 evaluare'), findsOneWidget);
  });

  testWidgets('media altor evaluări; autorul nu vede stelele de evaluat', (
    tester,
  ) async {
    await deschide(
      tester,
      pregateste: (r) async {
        final s = await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'elena@exemplu.md',
          text: solutieBuna,
        );
        await r.evalueaza(
          idSolutie: s.id,
          idEvaluator: 'ion@exemplu.md',
          nota: 5,
        );
        await r.evalueaza(
          idSolutie: s.id,
          idEvaluator: 'ana@exemplu.md',
          nota: 4,
        );
      },
    );
    await arata(tester, find.text(solutieBuna));
    expect(
      tester.widget<Text>(find.byKey(const Key('media_evaluari'))).data,
      '4,5',
    );
    expect(find.text('2 evaluări'), findsOneWidget);
    expect(find.byTooltip('Nota 5'), findsNothing);
  });

  testWidgets('sortare după media notelor, insignă; apoi cele mai noi', (
    tester,
  ) async {
    await deschide(
      tester,
      pregateste: (r) async {
        final a = await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: 'Prima soluție, notă mică.',
        );
        await Future.delayed(const Duration(milliseconds: 5));
        final b = await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ana@exemplu.md',
          text: 'A doua soluție, apreciată.',
        );
        await r.evalueaza(
          idSolutie: a.id,
          idEvaluator: 'ana@exemplu.md',
          nota: 2,
        );
        await r.evalueaza(
          idSolutie: b.id,
          idEvaluator: 'ion@exemplu.md',
          nota: 5,
        );
      },
    );
    double y(String t) => tester.getTopLeft(find.text(t)).dy;

    await arata(tester, find.text('Prima soluție, notă mică.'));
    expect(
      y('A doua soluție, apreciată.'),
      lessThan(y('Prima soluție, notă mică.')),
    );
    expect(find.text('Cea mai apreciată'), findsOneWidget);
    expect(
      find.text('Autorul problemei'),
      findsOneWidget,
    ); // ion e autorul problemei

    await apasa(tester, find.text('Cele mai noi'));
    await arata(tester, find.text('Prima soluție, notă mică.'));
    expect(
      y('A doua soluție, apreciată.'),
      lessThan(y('Prima soluție, notă mică.')),
    );

    // Elena dă 5 primei: media ei devine 3,5, a doua rămâne prima.
    await apasa(tester, find.text('Cele mai apreciate'));
    await arata(tester, find.text('Prima soluție, notă mică.'));
    final stea = find.descendant(
      of: find.ancestor(
        of: find.text('Prima soluție, notă mică.'),
        matching: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('solutie-'),
        ),
      ),
      matching: find.byTooltip('Nota 5'),
    );
    await apasa(tester, stea);
    expect(
      y('A doua soluție, apreciată.'),
      lessThan(y('Prima soluție, notă mică.')),
    );
  });
}
