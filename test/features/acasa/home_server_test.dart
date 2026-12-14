import '../../helpers/auth_fals.dart';
import '../../helpers/probleme_fals.dart';

import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository_supabase.dart';
import 'package:asistenta_casnica/features/acasa/home_screen.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Acasă cu un repository fals în locul bazei de date (fără internet).
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Problema problema(String titlu, StareProblema stare, {String autor = 'b'}) =>
      Problema(
        id: titlu,
        titlu: titlu,
        descriere: 'Descriere suficient de lungă.',
        idCategorie: 'electricitate',
        urgenta: NivelUrgenta.mediu,
        stare: stare,
        idAutor: autor,
        dataPublicarii: DateTime(2026, 12, 1),
        numeAutor: 'Ion',
      );

  final probleme = [
    problema('Publicată', StareProblema.publicata),
    problema('Rezolvată', StareProblema.rezolvata),
    problema('Ascunsă', StareProblema.ascunsa),
    problema('Eliminată', StareProblema.eliminata),
    problema('Ciorna altcuiva', StareProblema.inCompletare),
  ];

  Future<void> porneste(WidgetTester tester, ProblemeRepository repo) async {
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(() async {
      await auth.init();
      await auth.register(
        nume: 'Ana',
        email: 'a@exemplu.md',
        parola: 'secret1',
      );
    });
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          home: Scaffold(body: HomeScreen(probleme: repo)),
        ),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Finder text(String t) => find.text(t, skipOffstage: false);

  testWidgets(
    'utilizatorul obișnuit nu vede problemele ascunse sau eliminate',
    (tester) async {
      await porneste(
        tester,
        ProblemeFals(probleme, idUtilizator: 'a@exemplu.md'),
      );
      expect(text('Publicată'), findsOneWidget);
      expect(text('Rezolvată'), findsOneWidget);
      expect(text('Ascunsă'), findsNothing);
      expect(text('Eliminată'), findsNothing);
      expect(text('Ciorna altcuiva'), findsNothing);
    },
  );

  testWidgets('administratorul le primește, dar Acasă arată doar publicatele', (
    tester,
  ) async {
    final repo = ProblemeFals(
      probleme,
      idUtilizator: 'a@exemplu.md',
      esteAdmin: true,
    );
    expect((await repo.toate()).length, probleme.length);
    await porneste(tester, repo);
    expect(text('Publicată'), findsOneWidget);
    expect(text('Ascunsă'), findsNothing);
  });

  testWidgets('fără internet: mesaj în română', (tester) async {
    await porneste(
      tester,
      ProblemeFals(
        probleme,
        eroare: const ProblemeException(MesajeProbleme.faraInternet),
      ),
    );
    expect(
      text('${MesajeProbleme.faraInternet} Trage în jos ca să reîncerci.'),
      findsOneWidget,
    );
  });
}
