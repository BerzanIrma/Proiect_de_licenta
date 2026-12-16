import '../helpers/auth_fals.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/salvari_repository.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/salvate/saved_screen.dart';
import 'package:asistenta_casnica/features/cautare/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Problema problema(
    String titlu,
    String descriere, {
    String cat = 'electricitate',
    NivelUrgenta u = NivelUrgenta.mediu,
    StareProblema stare = StareProblema.publicata,
    int zi = 1,
  }) => Problema(
    id: '',
    titlu: titlu,
    descriere: descriere,
    idCategorie: cat,
    urgenta: u,
    stare: stare,
    idAutor: 'ion@exemplu.md',
    dataPublicarii: DateTime(2026, 12, zi),
  );

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> porneste(
    WidgetTester tester,
    List<Problema> probleme, {
    Future<void> Function(List<Problema>)? dupa,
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
      final salvate = <Problema>[];
      for (final p in probleme) {
        salvate.add(await ProblemeRepository().adauga(p));
      }
      await dupa?.call(salvate);
    });
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
  }

  Finder inCautare(Finder f) =>
      find.descendant(of: find.byType(SearchScreen), matching: f);

  /// Derulează rândul de filtre [rand] („Categorie”/„Urgență”) până la
  /// [optiune] și o apasă.
  Future<void> filtru(WidgetTester tester, String rand, String optiune) async {
    // Rândurile orizontale, în ordine: Categorie, Urgență. Nu după etichetă:
    // ea iese din ecran la derulare și rândul n-ar mai fi găsit.
    // (Câmpul de text are și el un Scrollable orizontal, deci căutăm ListView.)
    final rand_ = inCautare(
      find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.horizontal,
      ),
    ).at(rand == 'Categorie' ? 0 : 1);
    final scroll = find
        .descendant(of: rand_, matching: find.byType(Scrollable))
        .first;
    final tinta = find.descendant(of: scroll, matching: find.text(optiune));
    await tester.scrollUntilVisible(tinta, 80, scrollable: scroll);
    await tester.pumpAndSettle();
    await tester.tap(tinta);
    await tester.pump();
  }

  Finder inSalvate(Finder f) =>
      find.descendant(of: find.byType(SavedScreen), matching: f);

  final setDeBaza = [
    problema(
      'Încălzirea nu pornește',
      'Centrala afișează eroare E1.',
      cat: 'incalzire_climatizare',
      u: NivelUrgenta.ridicat,
      zi: 3,
    ),
    problema('Priza din baie', 'Scânteiază când bag ștecherul.', zi: 2),
    problema(
      'Robinetul picură',
      'Garnitura pare uzată.',
      cat: 'instalatii_sanitare',
      stare: StareProblema.rezolvata,
      u: NivelUrgenta.scazut,
    ),
    problema(
      'Ciornă ascunsă',
      'Nu trebuie găsită.',
      stare: StareProblema.inCompletare,
    ),
  ];

  testWidgets('câmpul din Acasă deschide Căutarea, cu cursorul în câmp', (
    tester,
  ) async {
    await porneste(tester, setDeBaza);
    await tester.tap(find.text('Caută o problemă…').first);
    await asteapta(tester);
    expect(find.widgetWithText(AppBar, 'Căutare'), findsOneWidget);
    final camp = tester.widget<TextField>(
      find.byKey(const Key('camp_cautare')),
    );
    expect(camp.focusNode!.hasFocus, isTrue);
    // Fără text: doar cele publicate sau rezolvate, cele mai noi primele.
    expect(
      tester.widget<Text>(find.byKey(const Key('numar_rezultate'))).data,
      '3 rezultate',
    );
    expect(inCautare(find.text('Ciornă ascunsă')), findsNothing);
  });

  testWidgets('text fără diacritice, filtre, mesajul fără rezultate', (
    tester,
  ) async {
    await porneste(tester, setDeBaza);
    await tester.tap(find.text('Căutare').last);
    await asteapta(tester);

    await tester.enterText(find.byKey(const Key('camp_cautare')), 'INCALZIREA');
    await tester.pump();
    expect(inCautare(find.text('Încălzirea nu pornește')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('numar_rezultate'))).data,
      '1 rezultat',
    );

    await tester.enterText(find.byKey(const Key('camp_cautare')), 'scanteiaza');
    await tester.pump();
    expect(inCautare(find.text('Priza din baie')), findsOneWidget);

    await filtru(tester, 'Urgență', 'Ridicată');
    expect(
      inCautare(find.text('Nu s-au găsit probleme pentru căutarea ta.')),
      findsOneWidget,
    );

    await tester.tap(inCautare(find.text('Resetează')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('numar_rezultate'))).data,
      '3 rezultate',
    );

    await filtru(tester, 'Categorie', 'Instalații sanitare');
    expect(inCautare(find.text('Robinetul picură')), findsOneWidget);
    expect(inCautare(find.text('Priza din baie')), findsNothing);
  });

  testWidgets(
    'rezultat -> detalii -> salvez -> apare în Salvate; elimin cu anulare',
    (tester) async {
      await porneste(tester, setDeBaza);
      await tester.tap(find.text('Salvate').last);
      await asteapta(tester);
      expect(
        inSalvate(find.text('Nu ai salvat nicio publicație încă.')),
        findsOneWidget,
      );

      await tester.tap(find.text('Căutare').last);
      await asteapta(tester);
      await tester.tap(inCautare(find.text('Priza din baie')));
      await asteapta(tester);
      expect(find.byType(ProblemDetailScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Salvează'));
      await asteapta(tester);
      expect(find.text('Problema a fost salvată.'), findsOneWidget);
      expect(find.byTooltip('Elimină din salvate'), findsOneWidget);

      await tester.tap(find.byType(BackButton).last);
      await asteapta(tester);
      await tester.tap(find.text('Salvate').last);
      await asteapta(tester);
      expect(inSalvate(find.text('Priza din baie')), findsOneWidget);
      expect(inSalvate(find.text('1 problemă salvată')), findsOneWidget);

      await tester.tap(inSalvate(find.byTooltip('Elimină din salvate')));
      await asteapta(tester);
      expect(
        inSalvate(find.text('Nu ai salvat nicio publicație încă.')),
        findsOneWidget,
      );
      await tester.tap(find.text('Anulează'));
      await asteapta(tester);
      expect(inSalvate(find.text('Priza din baie')), findsOneWidget);

      // Din detalii: marcajul plin, iar a doua apăsare o scoate din salvate.
      await tester.tap(inSalvate(find.text('Priza din baie')));
      await asteapta(tester);
      await tester.tap(find.byTooltip('Elimină din salvate'));
      await asteapta(tester);
      await tester.tap(find.byType(BackButton).last);
      await asteapta(tester);
      expect(
        inSalvate(find.text('Nu ai salvat nicio publicație încă.')),
        findsOneWidget,
      );
    },
  );

  testWidgets('salvările sunt per utilizator; cele ascunse/șterse nu apar', (
    tester,
  ) async {
    await porneste(
      tester,
      setDeBaza,
      dupa: (p) async {
        final salvari = SalvariRepository();
        await salvari.salveaza('ion@exemplu.md', p[0].id); // a lui Ion
        await salvari.salveaza('elena@exemplu.md', p[1].id);
        await salvari.salveaza('elena@exemplu.md', p[3].id); // în completare
      },
    );
    await tester.tap(find.text('Salvate').last);
    await asteapta(tester);
    expect(inSalvate(find.text('Priza din baie')), findsOneWidget);
    expect(inSalvate(find.text('Încălzirea nu pornește')), findsNothing);
    expect(inSalvate(find.text('Ciornă ascunsă')), findsNothing);
  });
}
