import '../../helpers/auth_fals.dart';

import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/features/acasa/home_screen.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/probleme/widgets/detalii_widgets.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/acasa.dart';

import 'package:shared_preferences/shared_preferences.dart';

final pngMic = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Textul în lista din Acasă, inclusiv sub marginea ecranului. Doar Acasă:
  /// Profilul (ascuns în spate) listează și el problemele utilizatorului.
  Finder inAcasa(String text) => find.descendant(
    of: find.byType(HomeScreen, skipOffstage: false),
    matching: find.text(text, skipOffstage: false),
  );

  Problema problema({
    String titlu = 'Robinetul picură',
    String autor = 'elena@exemplu.md',
    StareProblema stare = StareProblema.publicata,
  }) => Problema(
    id: '',
    titlu: titlu,
    descriere: 'Picură toată noaptea, chiar și strâns tare.',
    idCategorie: 'instalatii_sanitare',
    urgenta: NivelUrgenta.ridicat,
    stare: stare,
    idAutor: autor,
    dataPublicarii: DateTime(2026, 12, 1),
  );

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

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  /// Pornește aplicația cu [probleme] salvate și deschide prima din Acasă.
  Future<void> deschideDinAcasa(
    WidgetTester tester,
    List<Problema> probleme,
  ) async {
    final auth = await autentificare(tester);
    await tester.runAsync(() async {
      for (final p in probleme) {
        await ProblemeRepository().adauga(p);
      }
    });
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    await aratainAcasa(tester, find.text(probleme.first.titlu));
    await tester.tap(find.text(probleme.first.titlu));
    await asteapta(tester);
    expect(find.byType(ProblemDetailScreen), findsOneWidget);
  }

  Future<void> actiune(WidgetTester tester, String text) async {
    await tester.tap(find.byTooltip('Acțiuni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await asteapta(tester);
  }

  Future<Problema> salvata(WidgetTester tester) async =>
      (await tester.runAsync(() => ProblemeRepository().toate()))!.single;

  testWidgets('cardul din Acasă deschide detaliile complete', (tester) async {
    await deschideDinAcasa(tester, [problema()]);
    expect(find.text('Robinetul picură'), findsOneWidget);
    expect(
      find.text('Picură toată noaptea, chiar și strâns tare.'),
      findsOneWidget,
    );
    expect(find.text('Instalații sanitare'), findsOneWidget);
    expect(find.text('Publicată'), findsOneWidget);
    expect(find.text('Urgență ridicată'), findsOneWidget);
    expect(find.text('Elena Rusu'), findsOneWidget);
    expect(find.text('Publicată pe 1 decembrie 2026'), findsOneWidget);
    expect(find.byTooltip('Acțiuni'), findsOneWidget);
  });

  testWidgets('alt utilizator vede doar detaliile, fără meniu', (tester) async {
    await deschideDinAcasa(tester, [problema(autor: 'ion@exemplu.md')]);
    expect(find.text('Robinetul picură'), findsOneWidget);
    expect(
      find.text('ion@exemplu.md'),
      findsOneWidget,
    ); // cont necunoscut local
    expect(find.byTooltip('Acțiuni'), findsNothing);
  });

  testWidgets('marchează ca rezolvată: eticheta verde, apoi mesaj „deja”', (
    tester,
  ) async {
    await deschideDinAcasa(tester, [problema()]);
    await actiune(tester, 'Marchează ca rezolvată');
    expect(find.text('Problema a fost marcată ca rezolvată.'), findsOneWidget);
    final eticheta = tester.widget<Text>(find.text('Soluționată'));
    expect(eticheta.style?.color, cVerde);
    expect((await salvata(tester)).stare, StareProblema.rezolvata);

    await actiune(tester, 'Marchează ca rezolvată');
    expect(
      find.text('Problema este deja marcată ca rezolvată.'),
      findsOneWidget,
    );

    await tester.tap(find.byType(BackButton).last);
    await asteapta(tester);
    await aratainAcasa(tester, find.text('Soluționată'));
    expect(find.text('Soluționată'), findsOneWidget); // și pe cardul din Acasă
  });

  testWidgets(
    'șterge: Anulează nu schimbă nimic; confirmat = ștergere logică',
    (tester) async {
      await deschideDinAcasa(tester, [problema()]);
      await actiune(tester, 'Șterge');
      expect(find.text('Ștergi problema?'), findsOneWidget);
      await tester.tap(find.text('Anulează'));
      await asteapta(tester);
      expect(find.byType(ProblemDetailScreen), findsOneWidget);
      expect((await salvata(tester)).stare, StareProblema.publicata);

      await actiune(tester, 'Șterge');
      await tester.tap(find.widgetWithText(FilledButton, 'Șterge'));
      await asteapta(tester);
      expect(find.byType(ProblemDetailScreen), findsNothing);
      expect(find.text('Problema a fost ștearsă.'), findsOneWidget);
      expect(inAcasa('Robinetul picură'), findsNothing);
      final p = await salvata(tester); // datele rămân
      expect(p.stare, StareProblema.eliminata);
      expect(p.titlu, 'Robinetul picură');
    },
  );

  testWidgets(
    'modifică: formular completat, apoi „în completare”, apoi publică din nou',
    (tester) async {
      await deschideDinAcasa(tester, [problema()]);
      await actiune(tester, 'Modifică');
      expect(find.widgetWithText(AppBar, 'Modifică problema'), findsOneWidget);
      expect(find.text('Robinetul picură'), findsOneWidget);
      expect(
        find.text('Picură toată noaptea, chiar și strâns tare.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('titlu')),
        'Robinetul din baie picură',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final salveaza = find.text('Salvează modificările');
      await tester.scrollUntilVisible(
        salveaza,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(salveaza);
      await asteapta(tester);

      expect(find.byType(ProblemDetailScreen), findsOneWidget);
      expect(
        find.text(
          'Modificările au fost salvate. Problema este acum în completare.',
        ),
        findsOneWidget,
      );
      expect(find.text('Robinetul din baie picură'), findsOneWidget);
      expect(find.text('În completare'), findsOneWidget);
      var p = await salvata(tester);
      expect(p.stare, StareProblema.inCompletare);
      expect(p.dataPublicarii, DateTime(2026, 12, 1));
      expect(p.urgenta, NivelUrgenta.ridicat);

      // Din „în completare” nu se poate marca rezolvată.
      await actiune(tester, 'Marchează ca rezolvată');
      expect(
        find.text('Poți marca drept rezolvată doar o problemă publicată.'),
        findsOneWidget,
      );

      await actiune(tester, 'Publică din nou');
      expect(find.text('Problema a fost publicată din nou.'), findsOneWidget);
      p = await salvata(tester);
      expect(p.stare, StareProblema.publicata);
    },
  );

  testWidgets('fotografiile se văd și se deschid mărite', (tester) async {
    final auth = await autentificare(tester);
    final tmp = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('detalii'),
    ))!;
    addTearDown(() => tmp.deleteSync(recursive: true));
    final repo = ProblemeRepository(folderAplicatie: () async => tmp);
    final p = (await tester.runAsync(() async {
      final a = File('${tmp.path}/a.png')..writeAsBytesSync(pngMic);
      final b = File('${tmp.path}/b.png')..writeAsBytesSync(pngMic);
      return repo.adauga(problema(), fotografii: [a.path, b.path]);
    }))!;

    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          home: ProblemDetailScreen(problema: p, probleme: repo),
        ),
      ),
    );
    await asteapta(tester);
    expect(find.text('Fotografii'), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // bulina cu numărul

    await tester.tap(find.bySemanticsLabel('Mărește fotografia 2'));
    await asteapta(tester);
    expect(find.byType(GalerieFotografii), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsWidgets);
    expect(find.text('2 din 2'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(400, 0), 1000);
    await asteapta(tester);
    expect(find.text('1 din 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Închide'));
    await asteapta(tester);
    expect(find.byType(GalerieFotografii), findsNothing);
  });
}
