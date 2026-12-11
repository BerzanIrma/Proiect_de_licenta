import '../../helpers/auth_fals.dart';

import 'dart:convert';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/profil/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Problema problema(String titlu, String autor, StareProblema stare) =>
      Problema(
        id: '',
        titlu: titlu,
        descriere: 'O descriere suficient de lungă.',
        idCategorie: 'electricitate',
        urgenta: NivelUrgenta.mediu,
        stare: stare,
        idAutor: autor,
        dataPublicarii: DateTime(2026, 12, 1),
      );

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  /// Pornește aplicația ca Elena, după [pregateste], și deschide Profilul.
  Future<void> deschideProfil(
    WidgetTester tester, {
    Future<void> Function()? pregateste,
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
      await pregateste?.call();
    });
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    await tester.tap(find.text('Profil').last);
    await asteapta(tester);
  }

  Finder lista() => find
      .descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> arata(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(f, 150, scrollable: lista());
    await tester.pumpAndSettle();
  }

  Finder statistica(String eticheta) => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == eticheta,
  );

  String text(WidgetTester tester, String cheie) =>
      tester.widget<Text>(find.byKey(Key(cheie))).data!;

  testWidgets(
    'utilizator nou: nume real, Bronze, 0 puncte, fără date inventate',
    (tester) async {
      await deschideProfil(tester);
      expect(find.widgetWithText(AppBar, 'Profil'), findsOneWidget);
      expect(find.text('Elena Rusu'), findsOneWidget);
      expect(find.textContaining('Membru din '), findsOneWidget);
      expect(find.text('Bronze'), findsWidgets);
      expect(text(tester, 'puncte'), '0');
      expect(text(tester, 'pana_la_urmatorul'), '500 până la Silver');
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byKey(const Key('progres_nivel')),
            )
            .value,
        0,
      );
      expect(find.textContaining('Încă nu ai recompense'), findsOneWidget);
      // Datele inventate din vechiul Profil au dispărut.
      for (final t in [
        '1240',
        '1240 / 1500 puncte',
        '38',
        '126',
        'Membră din ianuarie 2026',
      ]) {
        expect(find.text(t), findsNothing);
      }
    },
  );

  testWidgets(
    'date reale: statistici, recompense, taburi și deschiderea unei probleme',
    (tester) async {
      await deschideProfil(
        tester,
        pregateste: () async {
          final probleme = ProblemeRepository();
          final solutii = SolutiiRepository();
          final mea = await probleme.adauga(
            problema(
              'Priza scânteiază',
              'elena@exemplu.md',
              StareProblema.publicata,
            ),
          );
          await probleme.adauga(
            problema(
              'Ciorna mea',
              'elena@exemplu.md',
              StareProblema.inCompletare,
            ),
          );
          await probleme.adauga(
            problema('Ștearsă', 'elena@exemplu.md', StareProblema.eliminata),
          );
          final aluiIon = await probleme.adauga(
            problema(
              'Becul pâlpâie',
              'ion@exemplu.md',
              StareProblema.publicata,
            ),
          );

          final s = await solutii.adaugaSolutie(
            idProblema: aluiIon.id,
            idAutor: 'elena@exemplu.md',
            text: 'Schimbă starterul lămpii.',
          );
          await solutii.evalueaza(
            idSolutie: s.id,
            idEvaluator: 'ion@exemplu.md',
            nota: 5,
          );
          await solutii.evalueaza(
            idSolutie: s.id,
            idEvaluator: 'ana@exemplu.md',
            nota: 3,
          );
          await probleme.marcheazaRezolvata(mea.id);
        },
      );

      expect(text(tester, 'puncte'), '15');
      expect(text(tester, 'pana_la_urmatorul'), '485 până la Silver');
      expect(statistica('Probleme: 2'), findsOneWidget); // fără cea ștearsă
      expect(statistica('Soluții: 1'), findsOneWidget);
      expect(statistica('Evaluări 4–5: 1'), findsOneWidget);

      await arata(tester, find.text('Ai rezolvat problema „Priza scânteiază”'));
      expect(
        find.text('Soluția ta la „Becul pâlpâie” a primit nota 5'),
        findsOneWidget,
      );
      expect(find.text('+5'), findsOneWidget);
      expect(find.text('+10'), findsOneWidget);

      // Tabul „Problemele mele”: cu starea fiecăreia, fără cea ștearsă.
      await arata(tester, find.text('Ciorna mea'));
      expect(find.text('Priza scânteiază'), findsWidgets);
      expect(find.text('Ștearsă'), findsNothing);
      expect(find.text('În completare'), findsOneWidget);

      // Tabul „Soluțiile mele”: problema, media și numărul evaluărilor.
      await tester.tap(find.text('Soluțiile mele'));
      await tester.pumpAndSettle();
      await arata(tester, find.text('Schimbă starterul lămpii.'));
      expect(find.text('La: Becul pâlpâie'), findsOneWidget);
      expect(find.text('4,0 · 2 evaluări'), findsOneWidget);

      await tester.tap(find.text('Schimbă starterul lămpii.'));
      await asteapta(tester);
      expect(find.byType(ProblemDetailScreen), findsOneWidget);
      expect(find.text('Becul pâlpâie'), findsWidgets);
    },
  );

  testWidgets('Silver și Gold, cu bara de progres', (tester) async {
    Future<void> cuPuncte(int puncte) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'recompense',
        jsonEncode([
          for (var i = 0; i < puncte ~/ 10; i++)
            {
              'id': 'r$i',
              'tip': 'evaluareBuna',
              'idUtilizator': 'elena@exemplu.md',
              'puncte': 10,
              'data': DateTime(2026, 12, 1).toIso8601String(),
              'idProblema': 'p',
              'idSolutie': 's',
              'idEvaluator': 'e$i',
              'nota': 5,
            },
        ]),
      );
    }

    await deschideProfil(tester, pregateste: () => cuPuncte(1000));
    expect(find.text('Silver'), findsWidgets);
    expect(text(tester, 'pana_la_urmatorul'), '500 până la Gold');
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byKey(const Key('progres_nivel')),
          )
          .value,
      0.5,
    );
    await arata(tester, find.text('Vezi toate (100)')); // doar 5 la început
    expect(find.text('+10'), findsNWidgets(5));
  });

  testWidgets('Gold: nivel maxim', (tester) async {
    await deschideProfil(
      tester,
      pregateste: () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'recompense',
          jsonEncode([
            {
              'id': 'r',
              'tip': 'problemaRezolvata',
              'idUtilizator': 'elena@exemplu.md',
              'puncte': 1500,
              'data': DateTime(2026, 12, 1).toIso8601String(),
              'idProblema': 'p',
            },
          ]),
        );
      },
    );
    expect(find.text('Gold'), findsWidgets);
    expect(text(tester, 'pana_la_urmatorul'), 'Nivel maxim');
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byKey(const Key('progres_nivel')),
          )
          .value,
      1,
    );
  });
}
