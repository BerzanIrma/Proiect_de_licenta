import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('cont nou, deconectare, parolă greșită, autentificare', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final auth = AuthService();
    await auth.init();
    await tester.pumpWidget(App(auth: auth));
    await tester.pumpAndSettle();
    expect(find.text('Autentificare'), findsOneWidget);

    // Cont nou
    await tester.tap(find.text('Creează unul'));
    await tester.pumpAndSettle();
    final campuri = find.byType(TextFormField);
    await tester.enterText(campuri.at(0), 'Elena Rusu');
    await tester.enterText(campuri.at(1), 'elena@exemplu.md');
    await tester.enterText(campuri.at(2), 'secret1');
    await tester.enterText(campuri.at(3), 'secret1');
    await tester.ensureVisible(find.text('Creează contul'));
    await tester.tap(find.text('Creează contul'));
    await tester.pumpAndSettle();
    expect(
      find.text('Trebuie să accepți regulile comunității.'),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Accept regulile'));
    await tester.tap(find.text('Creează contul'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);
    expect(auth.utilizator?.initiale, 'ER');

    // Deconectare (din Profil)
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Deconectare'));
    await tester.pumpAndSettle();
    expect(find.text('Autentificare'), findsOneWidget);

    // Parolă greșită
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Elena@Exemplu.md',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'gresit');
    await tester.tap(find.text('Autentificare'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Email sau parolă incorectă.'), findsOneWidget);

    // Parolă corectă
    await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
    await tester.tap(find.text('Autentificare'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);

    // Sesiunea rămâne salvată după repornire
    final auth2 = AuthService();
    await auth2.init();
    expect(auth2.utilizator?.email, 'elena@exemplu.md');
  });
}
