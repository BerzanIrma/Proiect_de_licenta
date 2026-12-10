import 'package:asistenta_casnica/features/acasa/home_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Derulează lista din Acasă până când [f] e vizibil. Cardul mare de sus
/// împinge problemele mai jos, deci pe un ecran de telefon trebuie derulat.
Future<void> aratainAcasa(WidgetTester tester, Finder f) async {
  final lista = find
      .descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(f, 200, scrollable: lista);
  await tester.pumpAndSettle();
}
