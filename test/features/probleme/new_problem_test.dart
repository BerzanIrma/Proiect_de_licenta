import '../../helpers/auth_fals.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/features/probleme/new_problem_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> deschideFormular(WidgetTester tester) async {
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
    await tester.pumpWidget(App(auth: auth));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Problemă nouă'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Problemă nouă'), findsOneWidget);
  }

  /// Derulează formularul până la [text] și îl apasă.
  Future<void> apasa(WidgetTester tester, String text) async {
    final formular = find
        .descendant(
          of: find.byType(NewProblemScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final tinta = find.descendant(of: formular, matching: find.text(text));
    // Altfel câmpul în focus derulează formularul înapoi la cursor.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(tinta, 100, scrollable: formular);
    await tester.ensureVisible(tinta);
    await tester.pumpAndSettle();
    await tester.tap(tinta);
    await tester.pump();
  }

  /// Butonul e fixat jos, în afara listei care se derulează.
  Future<void> apasaPublica(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publică problema'));
    await tester.pump();
  }

  Future<List<Problema>> salvate(WidgetTester tester) async =>
      (await tester.runAsync(() => ProblemeRepository().toate()))!;

  testWidgets('formular gol: mesaje sub câmpuri, nimic salvat', (tester) async {
    await deschideFormular(tester);
    await apasaPublica(tester);
    await tester.pumpAndSettle();

    expect(find.text('Scrie un titlu.'), findsOneWidget);
    expect(find.text('Descrie problema.'), findsOneWidget);
    expect(find.text('Alege o categorie.'), findsOneWidget);
    expect(find.text('Alege nivelul de urgență.'), findsOneWidget);
    expect(await salvate(tester), isEmpty);
  });

  testWidgets('date prea scurte: nu se salvează, textul rămâne', (
    tester,
  ) async {
    await deschideFormular(tester);
    await tester.enterText(find.byKey(const Key('titlu')), 'Ușă');
    await tester.enterText(find.byKey(const Key('descriere')), 'Prea scurt');
    await apasaPublica(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Titlul trebuie să aibă cel puțin 5 caractere.'),
      findsOneWidget,
    );
    expect(
      find.text('Descrierea trebuie să aibă cel puțin 20 de caractere.'),
      findsOneWidget,
    );
    expect(find.text('Ușă'), findsOneWidget);
    expect(find.text('Prea scurt'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Problemă nouă'), findsOneWidget);
    expect(await salvate(tester), isEmpty);
  });

  testWidgets(
    'sugestie, schimbată de utilizator, publicare și întoarcere pe Acasă',
    (tester) async {
      await deschideFormular(tester);
      await tester.enterText(
        find.byKey(const Key('titlu')),
        'Robinetul din baie picură',
      );
      await tester.enterText(
        find.byKey(const Key('descriere')),
        'Picură toată noaptea, chiar și strâns tare.',
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Am sugerat o categorie după text. Poți alege alta.'),
        findsOneWidget,
      );

      // Utilizatorul alege altă categorie decât cea sugerată.
      await apasa(tester, 'Reparații și întreținere');
      expect(
        find.text('Am sugerat o categorie după text. Poți alege alta.'),
        findsNothing,
      );

      await apasa(tester, 'Ridicată');
      await apasaPublica(tester);
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      final p = (await salvate(tester)).single;
      expect(p.titlu, 'Robinetul din baie picură');
      expect(p.idCategorie, 'reparatii_intretinere');
      expect(p.urgenta, NivelUrgenta.ridicat);
      expect(p.stare, StareProblema.publicata);
      expect(p.idAutor, 'elena@exemplu.md');
      expect(DateTime.now().difference(p.dataPublicarii!).inMinutes, 0);

      // Înapoi pe Acasă: mesajul și problema în listă.
      expect(find.text('Ce s-a stricat azi?'), findsOneWidget);
      expect(find.text('Problema a fost publicată.'), findsOneWidget);
      expect(find.text('Robinetul din baie picură'), findsOneWidget);
    },
  );

  testWidgets('fără sugestie: publicarea merge cu categoria aleasă manual', (
    tester,
  ) async {
    await deschideFormular(tester);
    await tester.enterText(
      find.byKey(const Key('titlu')),
      'Am nevoie de ajutor',
    );
    await tester.enterText(
      find.byKey(const Key('descriere')),
      'Nu știu exact ce s-a întâmplat, dar ceva nu merge.',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Am sugerat o categorie după text. Poți alege alta.'),
      findsNothing,
    );

    await apasa(tester, 'Electrocasnice');
    await apasa(tester, 'Scăzută');
    await apasaPublica(tester);
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    final p = (await salvate(tester)).single;
    expect(p.idCategorie, 'electrocasnice');
    expect(p.urgenta, NivelUrgenta.scazut);
    expect(find.text('Problema a fost publicată.'), findsOneWidget);
  });

  testWidgets(
    'aspect: pașii se bifează pe măsură ce completezi, butonul stă jos',
    (tester) async {
      await deschideFormular(tester);
      String completate() =>
          tester.widget<Text>(find.byKey(const Key('completate'))).data!;
      expect(completate(), '0 din 4 completate');
      expect(find.text('Ce s-a stricat?'), findsOneWidget);

      // Butonul de publicare e vizibil fără derulare.
      expect(find.text('Publică problema').hitTestable(), findsOneWidget);

      // Un titlu fără cuvinte-cheie: nu sugerează nicio categorie.
      await tester.enterText(
        find.byKey(const Key('titlu')),
        'Am nevoie de ajutor',
      );
      await tester.pump();
      expect(completate(), '1 din 4 completate');
      expect(find.bySemanticsLabel('Completat'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('descriere')),
        'Robinetul picură toată noaptea, chiar și strâns tare.',
      );
      await tester.pump();
      // „Robinetul” sugerează o categorie, care contează drept aleasă.
      expect(completate(), '3 din 4 completate');

      await apasa(tester, 'Medie');
      await tester.pumpAndSettle();
      expect(completate(), '4 din 4 completate');
      expect(find.text('Poate aștepta'), findsOneWidget);
      expect(find.text('Cât mai repede'), findsOneWidget);
    },
  );
}
