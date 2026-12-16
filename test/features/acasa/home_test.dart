import '../../helpers/auth_fals.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/features/acasa/home_screen.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Textul în lista din Acasă, inclusiv sub marginea ecranului. Doar Acasă:
  /// Profilul (ascuns în spate) listează și el problemele utilizatorului.
  Finder inAcasa(String text) => find.descendant(
    of: find.byType(HomeScreen, skipOffstage: false),
    matching: find.text(text, skipOffstage: false),
  );

  Future<void> porneste(
    WidgetTester tester, {
    List<Problema> probleme = const [],
  }) async {
    // Ecran înalt: testele verifică lista, nu derularea pe sub cardul de sus.
    tester.view.physicalSize = const Size(1170, 4800);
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
      final repo = ProblemeRepository();
      for (final p in probleme) {
        await repo.adauga(p);
      }
    });
    await tester.pumpWidget(App(auth: auth));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  /// Apasă un filtru din linia de categorii (derulând până la el).
  Future<void> alegeFiltru(
    WidgetTester tester,
    String nume, {
    double pas = 100,
  }) async {
    final linie = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
    );
    final chip = find.descendant(of: linie, matching: find.text(nume));
    await tester.scrollUntilVisible(chip, pas, scrollable: linie);
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Problema problema(
    String titlu,
    String idCategorie,
    StareProblema stare, {
    NivelUrgenta urgenta = NivelUrgenta.ridicat,
    DateTime? data,
    String autor = 'elena@exemplu.md',
  }) => Problema(
    id: '',
    titlu: titlu,
    descriere: 'Descriere',
    idCategorie: idCategorie,
    urgenta: urgenta,
    stare: stare,
    idAutor: autor,
    dataPublicarii: data ?? DateTime(2026, 12, 1),
  );

  testWidgets('fără probleme: titlu, salut și mesaj gol', (tester) async {
    await porneste(tester);
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);
    expect(find.text('Bună ziua, Elena!'), findsOneWidget);
    expect(
      find.text('Nicio problemă încă. Apasă + ca să publici prima.'),
      findsOneWidget,
    );
  });

  testWidgets('arată doar publicate/rezolvate și filtrează pe categorii', (
    tester,
  ) async {
    await porneste(
      tester,
      probleme: [
        problema(
          'Robinetul picură',
          'instalatii_sanitare',
          StareProblema.publicata,
        ),
        problema('Priza nu merge', 'electricitate', StareProblema.rezolvata),
        problema(
          'Ciornă',
          'electricitate',
          StareProblema.inCompletare,
          autor: 'alt@exemplu.md',
        ),
        problema('Ascunsă', 'electrocasnice', StareProblema.ascunsa),
      ],
    );

    expect(find.text('Robinetul picură'), findsOneWidget);
    expect(find.text('Priza nu merge'), findsOneWidget);
    // skipOffstage: false - altfel un card sub marginea ecranului ar trece drept absent.
    expect(inAcasa('Ciornă'), findsNothing);
    expect(inAcasa('Ascunsă'), findsNothing);
    expect(find.text('● Urgență ridicată'), findsNWidgets(2));
    expect(find.text('Nicio soluție'), findsNWidgets(2));
    expect(find.text('Soluționată'), findsOneWidget); // doar pe cea rezolvată

    await alegeFiltru(tester, 'Electricitate');
    expect(find.text('Priza nu merge'), findsOneWidget);
    expect(find.text('Robinetul picură'), findsNothing);

    await alegeFiltru(tester, 'Curățenie și igienă');
    expect(
      find.text('Nu există probleme în această categorie.'),
      findsOneWidget,
    );

    await alegeFiltru(tester, 'Toate', pas: -100);
    expect(find.text('Robinetul picură'), findsOneWidget);
  });

  testWidgets('antet: notificări, RO/RU, căutarea deschide ecranul Căutare', (
    tester,
  ) async {
    await porneste(tester);
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
    expect(find.text('RO'), findsOneWidget);
    // Comutatorul schimbă limba interfeței, apoi revenim la română.
    await tester.tap(find.text('RU'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Что сломалось сегодня?'), findsOneWidget);
    await tester.tap(find.text('RO'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);

    await tester.tap(find.text('Caută o problemă…'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Căutare'), findsOneWidget);
  });

  testWidgets('sortare: cele mai noi (implicit) și cele mai urgente', (
    tester,
  ) async {
    await porneste(
      tester,
      probleme: [
        problema(
          'Veche urgentă',
          'electricitate',
          StareProblema.publicata,
          urgenta: NivelUrgenta.ridicat,
          data: DateTime(2026, 11, 1),
        ),
        problema(
          'Nouă puțin urgentă',
          'electricitate',
          StareProblema.publicata,
          urgenta: NivelUrgenta.scazut,
          data: DateTime(2026, 12, 1),
        ),
      ],
    );
    double y(String t) => tester.getTopLeft(find.text(t)).dy;

    expect(y('Nouă puțin urgentă'), lessThan(y('Veche urgentă')));
    await tester.tap(find.text('Cele mai urgente'));
    await tester.pumpAndSettle();
    expect(y('Veche urgentă'), lessThan(y('Nouă puțin urgentă')));
    await tester.tap(find.text('Cele mai noi'));
    await tester.pumpAndSettle();
    expect(y('Nouă puțin urgentă'), lessThan(y('Veche urgentă')));
  });

  testWidgets('tragerea în jos reîncarcă lista', (tester) async {
    await porneste(tester);
    expect(
      find.text('Nicio problemă încă. Apasă + ca să publici prima.'),
      findsOneWidget,
    );

    await tester.runAsync(
      () => ProblemeRepository().adauga(
        problema(
          'Adăugată între timp',
          'electricitate',
          StareProblema.publicata,
        ),
      ),
    );
    await tester.fling(
      find.text('Ce s-a stricat azi?'),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Adăugată între timp'), findsOneWidget);
  });

  testWidgets('problemele în completare le vede doar autorul, cu etichetă', (
    tester,
  ) async {
    await porneste(
      tester,
      probleme: [
        problema('Ciorna mea', 'electricitate', StareProblema.inCompletare),
        problema(
          'Ciorna altcuiva',
          'electricitate',
          StareProblema.inCompletare,
          autor: 'alt@exemplu.md',
        ),
        problema('Ștearsă de mine', 'electricitate', StareProblema.eliminata),
      ],
    );
    expect(find.text('Ciorna mea'), findsOneWidget);
    expect(find.text('În completare'), findsOneWidget);
    expect(inAcasa('Ciorna altcuiva'), findsNothing);
    expect(inAcasa('Ștearsă de mine'), findsNothing);
  });
}
