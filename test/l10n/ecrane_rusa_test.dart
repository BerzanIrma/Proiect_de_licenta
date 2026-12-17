import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/auth_fals.dart';

/// Diacriticele românești: în interfața în rusă nu trebuie să apară în
/// niciun text fix. Conținutul de test e scris fără diacritice, ca să nu
/// fie confundat cu interfața.
final _romana = RegExp('[ăâîșțĂÂÎȘȚ]');

/// Numele limbii române, scris în română în selectorul „Limba / Язык”, și
/// numele românești ale categoriilor, pe care Управление → Категории le arată
/// intenționat sub cele rusești (administratorul le îngrijește pe amândouă).
final _permise = {'Română', for (final c in categoriiImplicite) c.denumire};

/// Toate textele vizibile acum: Text, RichText, sugestii, tooltipuri.
List<String> _texteVizibile(WidgetTester tester) => [
  for (final e in find.byType(Text).evaluate())
    (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '',
  for (final e in find.byType(RichText).evaluate())
    (e.widget as RichText).text.toPlainText(),
  for (final e in find.byType(Tooltip).evaluate())
    (e.widget as Tooltip).message ?? '',
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => limbaCurenta = Limba.ro);

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();
  }

  void faraRomana(WidgetTester tester, String ecran) {
    final ramase = _texteVizibile(tester)
        .where(_romana.hasMatch)
        .toSet()
        .difference(_permise)
        .toList();
    expect(ramase, isEmpty, reason: 'Texte în română pe $ecran: $ramase');
  }

  Future<AuthService> porneste(
    WidgetTester tester, {
    bool administrator = false,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(() async {
      await auth.init();
      await auth.schimbaLimba(Limba.ru);
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
      if (administrator) {
        await AuthFals.seteazaRol(
          'elena@exemplu.md',
          RolUtilizator.administrator,
        );
        await auth.logout();
        await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
      }
      final p = await ProblemeRepositoryLocal().adauga(
        Problema(
          id: '',
          titlu: 'Robinetul picura',
          descriere: 'Picura toata noaptea, chiar si strans tare.',
          idCategorie: 'instalatii_sanitare',
          urgenta: NivelUrgenta.ridicat,
          stare: StareProblema.publicata,
          idAutor: 'ion@exemplu.md',
          dataPublicarii: DateTime(2026, 12, 1),
        ),
      );
      final solutii = SolutiiRepositoryLocal();
      final s = await solutii.adaugaSolutie(
        idProblema: p.id,
        idAutor: 'ion@exemplu.md',
        text: 'Strange garnitura cu o cheie.',
      );
      final c = await solutii.adaugaComentariu(
        idSolutie: s.id,
        idAutor: 'ana@exemplu.md',
        text: 'A mers la mine.',
      );
      await ProblemeRepositoryLocal().raporteaza(
        tip: TipContinut.comentariu,
        idContinut: c.id,
        idUtilizator: 'ion@exemplu.md',
        motiv: MotivRaportare.ofensator,
      );
    });
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    return auth;
  }

  testWidgets('utilizator: Главная, Поиск, Сохранённые, Профиль, проблема, '
      'новая проблема', (tester) async {
    await porneste(tester);
    faraRomana(tester, 'Главная');

    for (final fila in ['Поиск', 'Сохранённые', 'Профиль']) {
      await tester.tap(find.text(fila).last);
      await asteapta(tester);
      faraRomana(tester, fila);
    }

    await tester.tap(find.text('Главная').last);
    await asteapta(tester);
    await tester.tap(find.text('Robinetul picura'));
    await asteapta(tester);
    faraRomana(tester, 'проблема');
    await tester.tap(find.byType(BackButton).last);
    await asteapta(tester);

    await tester.tap(find.byTooltip('Новая проблема'));
    await asteapta(tester);
    faraRomana(tester, 'новая проблема');
  });

  testWidgets('администратор: Жалобы, Контент, Управление, Профиль, решение', (
    tester,
  ) async {
    await porneste(tester, administrator: true);
    faraRomana(tester, 'Жалобы');
    for (final fila in ['Контент', 'Управление', 'Профиль']) {
      await tester.tap(find.text(fila).last);
      await asteapta(tester);
      faraRomana(tester, fila);
    }
    await tester.tap(find.text('Жалобы').last);
    await asteapta(tester);
    await tester.tap(find.text('Комментарий'));
    await asteapta(tester);
    faraRomana(tester, 'решение по жалобе');
  });
}
