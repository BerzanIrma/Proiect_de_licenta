import '../../helpers/auth_fals.dart';

import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/servicii/selector_fotografii.dart';
import 'package:asistenta_casnica/features/probleme/new_problem_screen.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final pngMic = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Selector fals: în teste nu există cameră sau galerie.
class SelectorFals extends SelectorFotografii {
  Future<String?> Function() camera = () async => null;
  Future<List<String>> Function(int maxim) galerie = (_) async => [];
  final cereriGalerie = <int>[];

  @override
  Future<String?> faPoza() => camera();

  @override
  Future<List<String>> alegeDinGalerie(int maxim) {
    cereriGalerie.add(maxim);
    return galerie(maxim);
  }
}

void main() {
  late Directory tmp;
  late List<String> poze;
  late SelectorFals selector;
  late ProblemeRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('formular_foto');
    final aplicatie = await Directory('${tmp.path}/aplicatie').create();
    poze = [
      for (var i = 1; i <= 7; i++)
        (File('${tmp.path}/p$i.png')..writeAsBytesSync(pngMic)).path,
    ];
    selector = SelectorFals();
    repo = ProblemeRepository(folderAplicatie: () async => aplicatie);
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<void> deschide(WidgetTester tester) async {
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
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          theme: buildTheme(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).push(
                    MaterialPageRoute<bool>(
                      builder: (_) =>
                          NewProblemScreen(probleme: repo, selector: selector),
                    ),
                  ),
                  child: const Text('deschide'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('deschide'));
    await tester.pumpAndSettle();
  }

  Finder formular() => find
      .descendant(
        of: find.byType(NewProblemScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> apasa(WidgetTester tester, Finder tinta) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(tinta, 100, scrollable: formular());
    await tester.pumpAndSettle();
    await tester.tap(tinta);
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> adaugaDin(WidgetTester tester, String sursa) async {
    await apasa(tester, find.text('Adaugă'));
    await tester.tap(find.text(sursa));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }

  String contor(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('contor_fotografii'))).data!;

  Finder butoaneX() => find.byIcon(Icons.close);

  testWidgets('zona Fotografii: 0 din 5 și butonul Adaugă cu cele două surse', (
    tester,
  ) async {
    await deschide(tester);
    expect(find.text('Fotografii (opțional)'), findsOneWidget);
    expect(contor(tester), '0 din 5');
    await apasa(tester, find.text('Adaugă'));
    expect(find.text('Fă o poză'), findsOneWidget);
    expect(find.text('Alege din galerie'), findsOneWidget);
  });

  testWidgets(
    'cameră + galerie până la 5: contorul crește, Adaugă dispare, X elimină',
    (tester) async {
      await deschide(tester);
      selector.camera = () async => poze[0];
      await adaugaDin(tester, 'Fă o poză');
      expect(contor(tester), '1 din 5');
      expect(butoaneX(), findsOneWidget);

      selector.galerie = (maxim) async => poze.sublist(1, 1 + maxim);
      await adaugaDin(tester, 'Alege din galerie');
      expect(selector.cereriGalerie, [4]); // cere doar locurile libere
      expect(contor(tester), '5 din 5');
      expect(butoaneX(), findsNWidgets(5));
      expect(find.text('Adaugă'), findsNothing);

      await apasa(tester, find.byTooltip('Elimină fotografia 2'));
      expect(contor(tester), '4 din 5');
      expect(find.text('Adaugă'), findsOneWidget);
    },
  );

  testWidgets('galeria întoarce prea multe: păstrăm primele și explicăm', (
    tester,
  ) async {
    await deschide(tester);
    selector.galerie = (_) async => poze; // 7
    await adaugaDin(tester, 'Alege din galerie');
    expect(contor(tester), '5 din 5');
    expect(
      find.text('Poți atașa cel mult 5 fotografii. Am păstrat primele 5.'),
      findsOneWidget,
    );
  });

  testWidgets('camera refuzată: mesaj cu acțiunea „Alege din galerie”', (
    tester,
  ) async {
    await deschide(tester);
    selector.camera = () async =>
        throw const AccesRefuzatException(camera: true);
    selector.galerie = (_) async => [poze[0]];
    await adaugaDin(tester, 'Fă o poză');

    expect(
      find.text(
        'Aplicația nu are acces la cameră. Poți alege o fotografie din '
        'galerie sau poți permite accesul la cameră din Setări.',
      ),
      findsOneWidget,
    );
    expect(contor(tester), '0 din 5');
    await tester.tap(find.widgetWithText(SnackBarAction, 'Alege din galerie'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    expect(contor(tester), '1 din 5');
  });

  testWidgets('fișier care nu e imagine: mesaj clar, nimic adăugat', (
    tester,
  ) async {
    await deschide(tester);
    selector.galerie = (_) async => throw const NuEsteImagineException();
    await adaugaDin(tester, 'Alege din galerie');
    expect(
      find.text(
        'Fișierul ales nu este o imagine. Alege o fotografie (JPG, PNG sau HEIC).',
      ),
      findsOneWidget,
    );
    expect(contor(tester), '0 din 5');
  });

  testWidgets('publicarea cu fotografii le copiază și păstrează căile', (
    tester,
  ) async {
    await deschide(tester);
    await tester.enterText(
      find.byKey(const Key('titlu')),
      'Robinetul din baie picură',
    );
    await tester.enterText(
      find.byKey(const Key('descriere')),
      'Picură toată noaptea, chiar și strâns tare.',
    );
    await tester.pumpAndSettle();
    await apasa(tester, find.text('Ridicată'));
    selector.galerie = (_) async => [poze[0], poze[1]];
    await adaugaDin(tester, 'Alege din galerie');

    final publica = find.text('Publică problema');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(publica, 100, scrollable: formular());
    await tester.pumpAndSettle();
    await tester.tap(publica);
    // Copierea fișierelor e I/O real: așteptăm până se închide formularul.
    for (
      var i = 0;
      i < 50 && find.byType(NewProblemScreen).evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();

    final p = (await tester.runAsync(() => repo.toate()))!.single;
    expect(p.fotografii, hasLength(2));
    for (final rel in p.fotografii) {
      final f = (await tester.runAsync(() => repo.sursaFotografie(rel)))!;
      expect(File(f).existsSync(), isTrue);
    }
    expect(find.byType(NewProblemScreen), findsNothing);
  });
}
