import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/auth_fals.dart';
import '../helpers/contrast.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    temaAplicatie.reseteaza();
    paleta = paletaLuminoasa;
    limbaCurenta = Limba.ro;
  });

  group('paletele', () {
    for (final p in [paletaLuminoasa, paletaIntunecata]) {
      final nume = p.intunecata ? 'întunecată' : 'luminoasă';
      test('textul are contrast AA (4,5:1) în tema $nume', () {
        final perechi = {
          'text pe fundal': (p.text, p.fundal),
          'text pe card': (p.text, p.suprafata),
          'text pe card ridicat': (p.text, p.suprafataRidicata),
          'text secundar pe card': (p.textFin, p.suprafata),
          'text secundar pe fundal': (p.textFin, p.fundal),
          'link pe card': (p.primar, p.suprafata),
          'buton plin': (p.pePrimar, p.primar),
          'etichetă aurie': (p.primarInchis, p.primarFin),
          'text pe etichetă aurie': (p.text, p.primarFin),
          'Soluționată': (p.verde, p.verdeFundal),
          'Ascunsă / risc': (p.risc, p.riscFundal),
          'În verificare': (p.atentie, p.atentieFundal),
          'roșu pe card': (p.risc, p.suprafata),
          'verde pe card': (p.verde, p.suprafata),
          'chihlimbar pe card': (p.atentie, p.suprafata),
          'text pe gradientul auriu': (p.peGradient, p.accentCald),
          'text pe auriul deschis': (p.peGradient, p.accentCaldDeschis),
          'antetul administratorului': (Colors.white, p.antetAdmin.last),
        };
        for (final MapEntry(key: ce, value: (a, b)) in perechi.entries) {
          expect(
            contrast(a, b),
            greaterThanOrEqualTo(4.5),
            reason: '$ce: ${contrast(a, b).toStringAsFixed(2)}',
          );
        }
      });
    }

    test('tema Material urmează paleta', () {
      final luminoasa = buildTheme(paletaLuminoasa);
      final intunecata = buildTheme(paletaIntunecata);
      expect(luminoasa.brightness, Brightness.light);
      expect(intunecata.brightness, Brightness.dark);
      expect(intunecata.colorScheme.primary, paletaIntunecata.primar);
      expect(intunecata.colorScheme.onPrimary, paletaIntunecata.pePrimar);
      expect(
        intunecata.dialogTheme.backgroundColor,
        paletaIntunecata.suprafataRidicata,
      );
      expect(luminoasa.colorScheme.primary, paletaLuminoasa.primar);
    });
  });

  group('alegerea', () {
    test('implicit „Ca sistemul”, urmând telefonul', () async {
      final c = ControlerTema();
      await c.incarca();
      expect(c.mod, ModTema.sistem);
      expect(c.paletaPentru(Brightness.light), same(paletaLuminoasa));
      expect(c.paletaPentru(Brightness.dark), same(paletaIntunecata));
    });

    test('se păstrează după repornire, pentru fiecare opțiune', () async {
      for (final m in ModTema.values) {
        expect(await ControlerTema().schimba(m), isTrue);
        final dupaRepornire = ControlerTema();
        await dupaRepornire.incarca();
        expect(dupaRepornire.mod, m);
      }
      final c = ControlerTema();
      await c.schimba(ModTema.luminos);
      expect(c.paletaPentru(Brightness.dark), same(paletaLuminoasa));
      await c.schimba(ModTema.intunecat);
      expect(c.paletaPentru(Brightness.light), same(paletaIntunecata));
    });

    test('o valoare necunoscută salvată: „Ca sistemul”', () async {
      SharedPreferences.setMockInitialValues({ControlerTema.cheie: 'violet'});
      final c = ControlerTema();
      await c.incarca();
      expect(c.mod, ModTema.sistem);
    });
  });

  // ---- În aplicație ----

  Future<AuthService> porneste(
    WidgetTester tester, {
    bool administrator = false,
    Limba limba = Limba.ro,
    Size ecran = const Size(1170, 2532),
  }) async {
    tester.view.physicalSize = ecran;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(() async {
      await temaAplicatie.incarca();
      await auth.init();
      await auth.schimbaLimba(limba);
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
      await ProblemeRepositoryLocal().adauga(
        Problema(
          id: '',
          titlu: 'Robinetul picură',
          descriere: 'Picură toată noaptea, chiar și strâns tare.',
          idCategorie: 'instalatii_sanitare',
          urgenta: NivelUrgenta.mediu,
          stare: StareProblema.publicata,
          dataPublicarii: DateTime.now(),
          idAutor: 'elena@exemplu.md',
        ),
      );
    });
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    return auth;
  }

  Color fundalSelector(WidgetTester tester) =>
      ((tester.widget<Container>(find.byKey(const Key('selector_tema'))))
                  .decoration!
              as BoxDecoration)
          .color!;

  /// Profilul, derulat până la „Aspect” (e la sfârșitul profilului).
  Future<void> laProfil(WidgetTester tester) async {
    await tester.tap(find.text('Profil').last);
    await asteapta(tester);
    await laSelector(tester);
  }

  testWidgets('din Profil: tema se schimbă imediat și rămâne salvată', (
    tester,
  ) async {
    await porneste(tester);
    await laProfil(tester);
    expect(paleta, same(paletaLuminoasa));
    expect(find.text('Aspect'), findsOneWidget);
    expect(find.text('Ca sistemul'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tema_intunecat')));
    await asteapta(tester);
    expect(paleta, same(paletaIntunecata));
    expect(find.text('Întunecat'), findsOneWidget);
    // Ecranul deja deschis e redesenat în noile culori, pe loc.
    expect(fundalSelector(tester), paletaIntunecata.suprafata);
    final context = tester.element(find.byKey(const Key('selector_tema')));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(find.byKey(const Key('selector_limba')), findsOneWidget);

    // După repornire, aplicația pornește direct în tema întunecată.
    final dupaRepornire = ControlerTema();
    await tester.runAsync(dupaRepornire.incarca);
    expect(dupaRepornire.mod, ModTema.intunecat);

    await tester.tap(find.byKey(const ValueKey('tema_luminos')));
    await asteapta(tester);
    expect(paleta, same(paletaLuminoasa));
    expect(fundalSelector(tester), paletaLuminoasa.suprafata);
  });

  testWidgets('„Ca sistemul” urmează telefonul, fără repornire', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await porneste(tester);
    expect(paleta, same(paletaLuminoasa));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await asteapta(tester);
    expect(paleta, same(paletaIntunecata));

    // „Luminos” ales explicit nu mai ascultă de telefon.
    await laProfil(tester);
    await tester.tap(find.byKey(const ValueKey('tema_luminos')));
    await asteapta(tester);
    expect(paleta, same(paletaLuminoasa));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await asteapta(tester);
    expect(paleta, same(paletaLuminoasa));
  });

  testWidgets('schimbarea temei păstrează ecranul și textul scris', (
    tester,
  ) async {
    await porneste(tester);
    await tester.tap(find.text('Căutare').last);
    await asteapta(tester);
    await tester.enterText(find.byType(TextField).first, 'robinet');
    await asteapta(tester);

    await tester.runAsync(() => temaAplicatie.schimba(ModTema.intunecat));
    await asteapta(tester);
    expect(paleta, same(paletaIntunecata));
    expect(find.widgetWithText(AppBar, 'Căutare'), findsOneWidget);
    expect(find.text('robinet'), findsOneWidget);
  });

  // Ecranele principale, pe 360 × 640, în ambele teme și limbi: fără
  // depășiri și fără erori (orice depășire face testul să pice).
  for (final mod in [ModTema.luminos, ModTema.intunecat]) {
    for (final limba in Limba.values) {
      final eticheta = '${mod.name}, ${limba.name}';

      testWidgets('utilizator, 360 × 640: $eticheta', (tester) async {
        SharedPreferences.setMockInitialValues({ControlerTema.cheie: mod.name});
        await porneste(tester, limba: limba, ecran: const Size(1080, 1920));
        final t = lookupTexte(limba.locale);
        expect(paleta.intunecata, mod == ModTema.intunecat);
        vizibil(tester, 'Acasă');

        // Pe 360 × 640 cardul e sub antet: îl aducem întâi în ecran.
        await tester.scrollUntilVisible(
          find.text('Robinetul picură'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        vizibil(tester, 'Acasă, cardurile');
        await tester.tap(find.text('Robinetul picură').first);
        await asteapta(tester);
        expect(find.byType(ProblemDetailScreen), findsOneWidget);
        vizibil(tester, 'detaliile problemei');
        tester.state<NavigatorState>(find.byType(Navigator).last).pop();
        await asteapta(tester);

        await tester.tap(find.byTooltip(t.problemaNoua));
        await asteapta(tester);
        vizibil(tester, 'problemă nouă');
        await tester.tap(find.byType(BackButton).last);
        await asteapta(tester);

        await tester.tap(find.text(t.navCautare).last);
        await asteapta(tester);
        await tester.enterText(find.byType(TextField).first, 'robinet');
        await asteapta(tester);
        vizibil(tester, 'căutare, cu text scris');

        await tester.tap(find.text(t.navSalvate).last);
        await asteapta(tester);
        vizibil(tester, 'salvate');

        await tester.tap(find.text(t.navProfil).last);
        await asteapta(tester);
        vizibil(tester, 'profil, sus');
        await laSelector(tester);
        vizibil(tester, 'profil, limba și aspectul');

        await tester.tap(find.text(t.navAcasa).last);
        await asteapta(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('administrator, 360 × 640: $eticheta', (tester) async {
        SharedPreferences.setMockInitialValues({ControlerTema.cheie: mod.name});
        await porneste(
          tester,
          administrator: true,
          limba: limba,
          ecran: const Size(1080, 1920),
        );
        final t = lookupTexte(limba.locale);
        expect(paleta.intunecata, mod == ModTema.intunecat);
        vizibil(tester, 'Panou');

        for (final fila in [
          t.adminRaportari,
          t.adminContinut,
          t.adminGestionare,
        ]) {
          await tester.tap(find.text(fila).last);
          await asteapta(tester);
          vizibil(tester, fila);
        }
        await tester.tap(find.textContaining(t.adminFilaJurnal).first);
        await asteapta(tester);
        vizibil(tester, 'jurnal');
        await tester.tap(find.text(t.navProfil).last);
        await asteapta(tester);
        expect(find.byKey(const Key('selector_tema')), findsOneWidget);
        vizibil(tester, 'profil administrator');
        await tester.tap(find.text(t.adminPanou).last);
        await asteapta(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}

Future<void> asteapta(WidgetTester tester) async {
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
  await tester.pumpAndSettle();
}

Future<void> laSelector(WidgetTester tester) async {
  final f = find.byKey(const Key('selector_tema'));
  if (f.evaluate().isEmpty) {
    await tester.dragUntilVisible(
      f,
      find.byType(ListView).first,
      const Offset(0, -300),
    );
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
}

/// Niciun text și nicio iconiță „invizibilă” (contrast sub 3:1 cu fundalul).
void vizibil(WidgetTester tester, String ecran) {
  expect(
    textePrinVizibile(tester, fundalImplicit: paleta.fundal),
    isEmpty,
    reason: '$ecran (${paleta.intunecata ? 'întunecat' : 'luminos'})',
  );
}
