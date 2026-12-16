import '../../helpers/auth_fals.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/core/widgets/banner_risc.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/utils/risc.dart';
import 'package:asistenta_casnica/features/acasa/home_screen.dart';
import 'package:asistenta_casnica/features/probleme/new_problem_screen.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/probleme/logica/similare.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/acasa.dart';

import 'package:shared_preferences/shared_preferences.dart';

Problema problema(
  String titlu,
  String descriere, {
  StareProblema stare = StareProblema.publicata,
  String id = '',
  int zi = 1,
}) => Problema(
  id: id,
  titlu: titlu,
  descriere: descriere,
  idCategorie: 'instalatii_sanitare',
  urgenta: NivelUrgenta.mediu,
  stare: stare,
  idAutor: 'ion@exemplu.md',
  dataPublicarii: DateTime(2026, 12, zi),
);

void main() {
  group('risc', () {
    test('indicatori fără diacritice, la început de cuvânt, cu terminații', () {
      expect(indicatorRisc('Priza face SCÂNTEI'), 'scantei');
      expect(indicatorRisc('scânteile sar din priză'), 'scantei');
      expect(indicatorRisc('Simt miros de gaz în bucătărie'), 'miros de gaz');
      expect(indicatorRisc('Iese fum din aragaz'), 'fum');
      expect(indicatorRisc('Baia e inundată'), 'inunda');
      expect(indicatorRisc('Risc de electrocutare'), 'electrocut');
      expect(areRisc('Scurtcircuit', ''), isTrue);
      expect(areRisc('Titlu liniștit', 'Dar a luat foc cablul'), isTrue);
    });

    test('fără fals-pozitive pe cuvinte care doar conțin indicatorul', () {
      expect(indicatorRisc('Robinetul picură'), isNull);
      expect(
        indicatorRisc('Mă duc la sufocare de căldură'),
        isNull,
      ); // „foc” în interior
      expect(
        indicatorRisc('Parfumul e prea tare'),
        isNull,
      ); // „fum” în interior
    });
  });

  group('similare', () {
    test('cuvinte-cheie: fără scurte, fără uzuale, fără diacritice', () {
      expect(cuvinteCheie('Robinetul din baie NU merge deloc, foarte rău'), {
        'robinetul',
        'baie',
        'deloc',
      });
    });

    test('potrivire pe forme: articol, plural', () {
      expect(cuvinteSePotrivesc('robinetul', 'robinet'), isTrue);
      expect(cuvinteSePotrivesc('priza', 'prize'), isTrue);
      expect(cuvinteSePotrivesc('scurtcircuit', 'scurgere'), isFalse);
    });

    test(
      'ordonare după scor; doar publicate/rezolvate; fără cea modificată',
      () {
        final lista = [
          problema('Robinetul din baie picură', 'Garnitura e veche.', id: '1'),
          problema(
            'Chiuveta înfundată',
            'Apa curge greu, robinetul e ok.',
            id: '2',
            zi: 5,
          ),
          problema(
            'Robinet stricat',
            'Ciornă.',
            id: '3',
            stare: StareProblema.inCompletare,
          ),
          problema(
            'Robinet rezolvat',
            'Gata.',
            id: '4',
            stare: StareProblema.rezolvata,
          ),
          problema('Priza nu merge', 'Nimic comun.', id: '5'),
        ];
        final r = problemeSimilare(
          lista,
          titlu: 'Robinet care picură',
          descriere: '',
        );
        // 1: „robinet” și „picura” în titlu; 4: „robinet” în titlu; 2: doar în descriere.
        expect(r.map((p) => p.id), ['1', '4', '2']);

        expect(
          problemeSimilare(
            lista,
            titlu: 'Robinet',
            descriere: '',
            exclude: '1',
          ).map((p) => p.id),
          ['4', '2'],
        );
        expect(
          problemeSimilare(lista, titlu: 'Nu merge', descriere: 'ajutor'),
          isEmpty,
        );
      },
    );
  });

  group('ecrane', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<void> porneste(WidgetTester tester, List<Problema> probleme) async {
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
        for (final p in probleme) {
          await ProblemeRepository().adauga(p);
        }
      });
      await tester.pumpWidget(App(auth: auth));
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> asteapta(WidgetTester tester) async {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    Finder inFormular(Finder f) =>
        find.descendant(of: find.byType(NewProblemScreen), matching: f);

    testWidgets(
      'formular: similare live, mesaj discret, deschidere și întoarcere',
      (tester) async {
        await porneste(tester, [
          problema('Robinetul din baie picură', 'Garnitura e veche.'),
          problema(
            'Ciornă robinet',
            'Nu apare.',
            stare: StareProblema.inCompletare,
          ),
        ]);
        await tester.tap(find.byTooltip('Problemă nouă'));
        await asteapta(tester);

        // Fără text: secțiunea nu apare deloc.
        expect(find.text('Probleme similare'), findsNothing);
        expect(find.text('Nu s-au găsit probleme similare.'), findsNothing);

        await tester.enterText(
          find.byKey(const Key('titlu')),
          'Calorifer rece',
        );
        await tester.pump();
        expect(find.text('Nu s-au găsit probleme similare.'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('titlu')),
          'Robinet care picură',
        );
        await tester.pump();
        expect(find.text('Probleme similare'), findsOneWidget);
        expect(
          inFormular(find.text('Robinetul din baie picură')),
          findsOneWidget,
        );
        expect(inFormular(find.text('Ciornă robinet')), findsNothing);
        expect(inFormular(find.text('Publicată')), findsOneWidget);
        expect(inFormular(find.text('Nicio soluție')), findsOneWidget);

        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          inFormular(find.text('Robinetul din baie picură')),
        );
        await tester.pumpAndSettle();
        await tester.tap(inFormular(find.text('Robinetul din baie picură')));
        await asteapta(tester);
        expect(find.byType(ProblemDetailScreen), findsOneWidget);
        await tester.tap(find.byType(BackButton).last);
        await asteapta(tester);
        // Textul scris rămâne; publicarea poate continua.
        expect(find.text('Robinet care picură'), findsOneWidget);
        expect(find.text('Publică problema').hitTestable(), findsOneWidget);
      },
    );

    testWidgets('formular: banner de risc apare și dispare odată cu textul', (
      tester,
    ) async {
      await porneste(tester, []);
      await tester.tap(find.byTooltip('Problemă nouă'));
      await asteapta(tester);
      expect(find.byKey(const Key('banner_risc')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('descriere')),
        'Iese fum din priză de azi.',
      );
      await tester.pump();
      expect(find.byKey(const Key('banner_risc')), findsOneWidget);
      expect(find.text(textRiscTitlu), findsOneWidget);
      expect(find.textContaining('112'), findsOneWidget);
      expect(
        find.textContaining('nu sunt consultanță profesională'),
        findsOneWidget,
      );
      expect(find.textContaining('nu garantează'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('descriere')),
        'Priza nu mai merge de azi.',
      );
      await tester.pump();
      expect(find.byKey(const Key('banner_risc')), findsNothing);
    });

    testWidgets('banner compact pe card și complet în detalii', (tester) async {
      await porneste(tester, [
        problema('Miros de gaz în bucătărie', 'Simt de dimineață.', zi: 2),
        problema('Robinetul picură', 'Garnitura e veche.'),
      ]);
      final inAcasa = find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byKey(const Key('banner_risc_compact')),
      );
      await aratainAcasa(tester, find.text('Robinetul picură'));
      expect(inAcasa, findsOneWidget); // doar pe problema cu risc

      await aratainAcasa(tester, find.text('Miros de gaz în bucătărie'));
      await tester.tap(find.text('Miros de gaz în bucătărie'));
      await asteapta(tester);
      expect(find.byKey(const Key('banner_risc')), findsOneWidget);
      expect(find.text(textRiscTitlu), findsOneWidget);
    });
  });
}
