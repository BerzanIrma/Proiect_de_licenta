import '../helpers/auth_fals.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('după autentificare: bara de jos, patru ecrane și butonul +', (
    tester,
  ) async {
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
    await tester.pumpAndSettle();

    // Primul ecran după autentificare este Acasă.
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);

    // Fiecare buton din bară deschide ecranul lui.
    for (final titlu in ['Căutare', 'Salvate', 'Profil']) {
      await tester.tap(find.text(titlu).last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, titlu), findsOneWidget);
    }
    await tester.tap(find.text('Acasă').last);
    await tester.pumpAndSettle();
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);

    // Butonul + deschide ecranul „Problemă nouă”, iar săgeata ne întoarce.
    await tester.tap(find.byTooltip('Problemă nouă'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Problemă nouă'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);
  });
}
