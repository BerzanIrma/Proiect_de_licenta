import 'dart:async';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository_supabase.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/features/administrare/gestionare_screen.dart';
import 'package:asistenta_casnica/features/administrare/raportari_screen.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/auth_fals.dart';

/// Aspectul consolei de administrare (redesign): stări de încărcare și de
/// eroare, grupele raportărilor, comutatorul și jurnalul din Gestionare,
/// confirmările și ecranele mici, în română și în rusă.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => limbaCurenta = Limba.ro);

  final acum = DateTime(2026, 12, 17, 15);

  Raportare raportare(String id, DateTime data) => Raportare(
    id: id,
    tip: TipContinut.problema,
    idContinut: 'p-$id',
    idUtilizator: 'u',
    motiv: MotivRaportare.spam,
    text: 'Raportarea $id',
    data: data,
  );

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> ecran(
    WidgetTester tester,
    Widget home, {
    Locale locale = const Locale('ro'),
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: Texte.localizationsDelegates,
        supportedLocales: Texte.supportedLocales,
        home: home,
      ),
    );
  }

  group('Raportări', () {
    testWidgets('schelet cât se încarcă, apoi lista', (tester) async {
      final repo = _RepoControlat();
      await ecran(tester, RaportariScreen(repo: repo, acum: () => acum));
      await tester.pump();
      expect(find.byKey(const Key('schelet_raportari')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      repo.raportariGata.complete([raportare('1', acum)]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('schelet_raportari')), findsNothing);
      expect(find.byKey(const ValueKey('raportare-1')), findsOneWidget);
    });

    testWidgets('eroare: „Reîncearcă” încarcă din nou', (tester) async {
      final repo = _RepoControlat(esueazaPrimaData: true);
      await ecran(tester, RaportariScreen(repo: repo, acum: () => acum));
      await asteapta(tester);
      expect(find.byKey(const Key('reincearca_admin')), findsOneWidget);
      expect(find.text(MesajeAdministrare.faraInternet), findsOneWidget);

      repo.raportariGata.complete([raportare('1', acum)]);
      await tester.tap(find.byKey(const Key('reincearca_admin')));
      await asteapta(tester);
      expect(repo.incercari, 2);
      expect(find.byKey(const Key('reincearca_admin')), findsNothing);
      expect(find.byKey(const ValueKey('raportare-1')), findsOneWidget);
    });

    testWidgets('restantele întâi, sub „Restante”, apoi „De rezolvat”', (
      tester,
    ) async {
      final repo = _RepoControlat()
        ..raportariGata.complete([
          raportare('noua', acum.subtract(const Duration(hours: 2))),
          raportare('veche', acum.subtract(const Duration(days: 3))),
          raportare('medie', acum.subtract(const Duration(hours: 50))),
        ]);
      await ecran(tester, RaportariScreen(repo: repo, acum: () => acum));
      await asteapta(tester);

      double y(Finder f) => tester.getTopLeft(f).dy;
      final restante = find.byKey(const Key('grup_restante'));
      final deRezolvat = find.byKey(const Key('grup_de_rezolvat'));
      await tester.scrollUntilVisible(
        deRezolvat,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('De rezolvat'), findsWidgets);
      final yNoua = y(find.byKey(const ValueKey('raportare-noua')));
      expect(y(deRezolvat), lessThan(yNoua));
      await tester.scrollUntilVisible(
        restante,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        y(restante),
        lessThan(y(find.byKey(const ValueKey('raportare-veche')))),
      );
      expect(
        y(find.byKey(const ValueKey('raportare-veche'))),
        lessThan(y(find.byKey(const ValueKey('raportare-medie')))),
      );
    });

    testWidgets('fără restante: fără grupe', (tester) async {
      final repo = _RepoControlat()
        ..raportariGata.complete([raportare('1', acum)]);
      await ecran(tester, RaportariScreen(repo: repo, acum: () => acum));
      await asteapta(tester);
      expect(find.byKey(const Key('grup_restante')), findsNothing);
      expect(find.byKey(const Key('grup_de_rezolvat')), findsNothing);
    });
  });

  group('Gestionare', () {
    List<IntrareJurnal> jurnal() => [
      IntrareJurnal(
        id: '1',
        actiune: 'moderare: ascunsa',
        detalii: 'Spam evident.',
        data: acum.subtract(const Duration(hours: 1)),
      ),
      IntrareJurnal(
        id: '2',
        actiune: 'categorie: adaugata',
        detalii: '#9 „Grădină”',
        data: acum.subtract(const Duration(hours: 3)),
      ),
      IntrareJurnal(
        id: '3',
        actiune: 'restaurare',
        data: acum.subtract(const Duration(days: 1)),
      ),
      IntrareJurnal(
        id: '4',
        actiune: 'categorie: ascunsa',
        data: DateTime(2026, 12, 2, 10),
      ),
    ];

    test('ziua din jurnal: Azi, Ieri, apoi data', () {
      expect(ziuaJurnal(acum.subtract(const Duration(hours: 14)), acum), 'Azi');
      expect(ziuaJurnal(DateTime(2026, 12, 16, 23, 59), acum), 'Ieri');
      expect(ziuaJurnal(DateTime(2026, 12, 2), acum), '2 decembrie 2026');
    });

    testWidgets('comutator, zile, filtre și statistici', (tester) async {
      final repo = _RepoControlat(jurnalFix: jurnal());
      await tester.runAsync(
        () => ProblemeRepositoryLocal().adauga(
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
        ),
      );
      await ecran(tester, GestionareScreen(repo: repo, acum: () => acum));
      await asteapta(tester);

      String stat(String cheie) =>
          tester.widget<Text>(find.byKey(Key(cheie))).data!;
      expect(stat('stat_probleme'), '1');
      expect(stat('stat_categorii'), '6');
      expect(stat('stat_7_zile'), '3');

      // Categoriile sunt fila implicită.
      expect(find.byKey(const Key('sectiune_categorii')), findsOneWidget);
      expect(find.byKey(const Key('sectiune_jurnal')), findsNothing);
      await tester.tap(find.text('Jurnal · 4'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sectiune_categorii')), findsNothing);

      // Grupat pe zile, de la cea mai nouă.
      expect(find.text('AZI'), findsOneWidget);
      expect(find.text('IERI'), findsOneWidget);
      expect(
        find.text('2 DECEMBRIE 2026', skipOffstage: false),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('AZI')).dy,
        lessThan(tester.getTopLeft(find.text('IERI')).dy),
      );

      // Filtrele: Moderare = moderare + restaurare; Categorii = categorie:*.
      await tester.tap(find.byKey(const ValueKey('filtru-jurnal-moderare')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('jurnal-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('jurnal-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('jurnal-2')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('filtru-jurnal-categorii')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filtru-jurnal-categorii')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('jurnal-1')), findsNothing);
      expect(find.byKey(const ValueKey('jurnal-2')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('jurnal-4'), skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('IERI'), findsNothing);
    });

    testWidgets('categoriile ascunse: grupă care se închide', (tester) async {
      final repo = AdministrareRepositoryLocal(numeAdmin: 'Admin');
      await tester.runAsync(
        () => repo.seteazaCategorieActiva('curatenie_igiena', false),
      );
      await ecran(tester, GestionareScreen(repo: repo, acum: () => acum));
      await asteapta(tester);
      final grup = find.byKey(const Key('grup_ascunse'));
      await tester.scrollUntilVisible(
        grup,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Ascunse (1)'), findsOneWidget);
      final card = find.byKey(
        const ValueKey('categorie-curatenie_igiena'),
        skipOffstage: false,
      );
      expect(card, findsOneWidget);
      await tester.tap(grup);
      await tester.pumpAndSettle();
      expect(card, findsNothing);
    });

    testWidgets('ascunderea unei categorii: „Anulează” nu schimbă nimic', (
      tester,
    ) async {
      final repo = AdministrareRepositoryLocal(numeAdmin: 'Admin');
      await ecran(tester, GestionareScreen(repo: repo, acum: () => acum));
      await asteapta(tester);
      await tester.tap(
        find.byKey(const ValueKey('actiuni-categorie-electrocasnice')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ascunde'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anulează'));
      await asteapta(tester);
      final lista = (await tester.runAsync(repo.categoriiAdmin))!;
      expect(lista.every((c) => c.categorie.activa), isTrue);
      expect(find.text('Ascunsă'), findsNothing);
    });
  });

  group('ecrane mici (360 × 640), fără depășiri', () {
    for (final ru in [false, true]) {
      testWidgets(ru ? 'în rusă' : 'în română', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final auth = AuthService(backend: AuthFals());
        await tester.runAsync(() async {
          await auth.init();
          if (ru) await auth.schimbaLimba(Limba.ru);
          await auth.register(
            nume: 'Elena Rusu',
            email: 'elena@exemplu.md',
            parola: 'secret1',
          );
          await AuthFals.seteazaRol(
            'elena@exemplu.md',
            RolUtilizator.administrator,
          );
          await auth.logout();
          await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
          final probleme = ProblemeRepositoryLocal();
          final p = await probleme.adauga(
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
          await probleme.raporteaza(
            tip: TipContinut.problema,
            idContinut: p.id,
            idUtilizator: 'ana@exemplu.md',
            motiv: MotivRaportare.periculos,
            text: 'Instructiuni periculoase pentru instalatie.',
          );
        });
        await tester.pumpWidget(App(auth: auth));
        await asteapta(tester);

        final file = ru
            ? ['Контент', 'Управление', 'Профиль']
            : ['Conținut', 'Gestionare', 'Profil'];
        for (final fila in file) {
          await tester.tap(find.text(fila).last);
          await asteapta(tester);
        }
        // Jurnalul din Gestionare și confirmarea ieșirii.
        await tester.tap(find.text(file[1]).last);
        await asteapta(tester);
        await tester.tap(find.textContaining(ru ? 'Журнал ·' : 'Jurnal ·'));
        await asteapta(tester);
        await tester.tap(find.text(file[2]).last);
        await asteapta(tester);
        await tester.ensureVisible(
          find.text(ru ? 'Выйти из аккаунта' : 'Ieși din cont'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(ru ? 'Выйти из аккаунта' : 'Ieși din cont'));
        await asteapta(tester);
        expect(find.byKey(const Key('confirma_iesire_admin')), findsOneWidget);
        await tester.tap(find.text(ru ? 'Отмена' : 'Anulează'));
        await asteapta(tester);

        // Raportarea deschisă, cu panoul de decizie.
        await tester.tap(find.text(ru ? 'Жалобы' : 'Raportări').last);
        await asteapta(tester);
        // Partea de sus a cardului: jos e bara de navigare.
        final card = find.byType(CardRaportare);
        await tester.tapAt(tester.getTopLeft(card) + const Offset(40, 30));
        await asteapta(tester);
        expect(find.byKey(const Key('motiv_decizie')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('motiv_decizie')),
          'Spam evident.',
        );
        await tester.tap(find.byKey(const Key('elimina')));
        await asteapta(tester);
        expect(find.byKey(const Key('confirma_admin')), findsOneWidget);
        await tester.tap(find.text(ru ? 'Отмена' : 'Anulează'));
        await asteapta(tester);
        final raportari = (await tester.runAsync(
          () => ProblemeRepositoryLocal().raportari(),
        ))!;
        expect(raportari.single.decizie, isNull);
      });
    }
  });
}

/// Un repository cu raportări controlate din test (încărcare lentă,
/// eroare la prima încercare) și un jurnal fix.
class _RepoControlat extends AdministrareRepositoryLocal {
  final bool esueazaPrimaData;
  final List<IntrareJurnal>? jurnalFix;
  _RepoControlat({this.esueazaPrimaData = false, this.jurnalFix});

  final raportariGata = Completer<List<Raportare>>();
  int incercari = 0;

  @override
  Future<List<Raportare>> raportari() async {
    incercari++;
    if (esueazaPrimaData && incercari == 1) {
      throw AdministrareException(MesajeAdministrare.faraInternet);
    }
    return raportariGata.future;
  }

  @override
  Future<List<IntrareJurnal>> jurnal() async => jurnalFix ?? super.jurnal();
}
