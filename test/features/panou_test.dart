import 'dart:async';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/models/statistici_admin.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository_supabase.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/administrare/panou_screen.dart';
import 'package:asistenta_casnica/features/administrare/widgets/grafic_zile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rezultatul complet al statistici_admin(), ca din baza de date.
Map<String, dynamic> jsonComplet() => {
  'utilizatori_total': 42,
  'utilizatori_7_zile': 3,
  'probleme_total': 1234,
  'probleme_publicate': 900,
  'probleme_rezolvate': 250,
  'probleme_ascunse_eliminate': 50,
  'probleme_sterse_autor': 34,
  'probleme_7_zile': 12,
  'solutii': 700,
  'comentarii': 1500,
  'evaluari': 320,
  'raportari_nerezolvate': 5,
  'raportari_restante': 2,
  'probleme_pe_zile': [
    for (var i = 0; i < 14; i++)
      {'zi': '2026-12-${(4 + i).toString().padLeft(2, '0')}', 'numar': i % 4},
  ],
  'probleme_pe_categorii': [
    {
      'id': 2,
      'cod': 'instalatii_sanitare',
      'denumire': 'Instalații sanitare',
      'denumire_ru': 'Сантехника',
      'activa': true,
      'numar': 600,
    },
    {
      'id': 9,
      'cod': null,
      'denumire': 'Grădină',
      'denumire_ru': 'Сад',
      'activa': false,
      'numar': 4,
    },
  ],
  'traduceri': {'caractere_folosite': 612000, 'plafon': 800000},
  'calculat_la': '2026-12-17T13:05:00Z',
};

Problema problema(
  String titlu, {
  StareProblema stare = StareProblema.publicata,
  DateTime? data,
  String categorie = 'instalatii_sanitare',
  String autor = 'ion@exemplu.md',
}) => Problema(
  id: '',
  titlu: titlu,
  descriere: 'O descriere suficient de lungă pentru test.',
  idCategorie: categorie,
  urgenta: NivelUrgenta.mediu,
  stare: stare,
  idAutor: autor,
  dataPublicarii: data,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    reseteazaCategorii();
  });
  tearDown(() {
    reseteazaCategorii();
    limbaCurenta = Limba.ro;
  });

  group('modelul', () {
    test('din rezultatul complet', () {
      final s = StatisticiAdmin.fromJson(jsonComplet());
      expect(s.utilizatoriTotal, 42);
      expect(s.problemeTotal, 1234);
      expect(s.raportariRestante, 2);
      expect(s.peZile.length, 14);
      expect(s.peZile.first.zi, DateTime(2026, 12, 4));
      expect(s.peZile[3].numar, 3);
      expect(s.peCategorii.last.activa, isFalse);
      expect(s.peCategorii.last.cod, isNull);
      expect(s.traduceri!.folosite, 612000);
      expect(s.calculatLa, DateTime.utc(2026, 12, 17, 13, 5));
    });

    test('chei lipsă și traduceri null: null, fără erori', () {
      final s = StatisticiAdmin.fromJson({
        'probleme_total': 3,
        'traduceri': null,
        'probleme_pe_zile': [
          {'zi': 'nu-e-data', 'numar': 1},
        ],
      });
      expect(s.problemeTotal, 3);
      expect(s.utilizatoriTotal, isNull);
      expect(s.traduceri, isNull);
      expect(s.peZile, isEmpty);
      expect(s.peCategorii, isEmpty);
    });

    test('traducerile: procent și nivel', () {
      TraduceriStatistica t(int f) =>
          TraduceriStatistica(folosite: f, plafon: 800000);
      expect((t(0).procent, t(0).nivel), (0, NivelTraduceri.normal));
      expect(
        (t(608000).procent, t(608000).nivel),
        (76, NivelTraduceri.atentie),
      );
      expect((t(760000).procent, t(760000).nivel), (95, NivelTraduceri.risc));
      expect(t(900000).proportie, 1);
      expect(
        const TraduceriStatistica(folosite: 0, plafon: 0).nivel,
        NivelTraduceri.risc,
      );
    });

    test('cifrele grupate câte trei', () {
      expect(cuMii(0), '0');
      expect(cuMii(999), '999');
      expect(cuMii(1234), '1 234');
      expect(cuMii(800000), '800 000');
    });
  });

  group('graficul', () {
    test('înălțimile: proporționale, zilele cu 0 fără bară', () {
      expect(inaltimiBare([0, 2, 4], 100), [0, 50, 100]);
      // O zi cu o problemă se vede, chiar lângă un maxim mare.
      expect(inaltimiBare([1, 100], 100), [4, 100]);
      expect(inaltimiBare([0, 0, 0], 100), [0, 0, 0]);
      expect(inaltimiBare([], 100), isEmpty);
    });

    test('rezumatul pentru cititorul de ecran', () {
      final zile = [
        ZiStatistica(DateTime(2026, 12, 14), 1),
        ZiStatistica(DateTime(2026, 12, 15), 3),
        ZiStatistica(DateTime(2026, 12, 16), 0),
      ];
      expect(
        rezumatGrafic(zile),
        '14 zile, total 4, maxim 3 pe 15 decembrie 2026.',
      );
      expect(
        rezumatGrafic([ZiStatistica(DateTime(2026, 12, 16), 0)]),
        'Nicio problemă nouă în ultimele 14 zile.',
      );
    });
  });

  group('varianta locală', () {
    test('aceleași reguli ca statistici_admin()', () async {
      final acum = DateTime(2026, 12, 17, 15);
      final probleme = ProblemeRepositoryLocal();
      final p1 = await probleme.adauga(
        problema('Azi', data: DateTime(2026, 12, 17, 9)),
      );
      await probleme.adauga(
        problema(
          'Rezolvata',
          stare: StareProblema.rezolvata,
          data: DateTime(2026, 12, 15, 10),
          autor: 'ana@exemplu.md',
        ),
      );
      await probleme.adauga(
        problema(
          'Ascunsa',
          stare: StareProblema.ascunsa,
          data: DateTime(2026, 11, 1),
          categorie: 'electricitate',
        ),
      );
      await probleme.adauga(
        problema(
          'Eliminata',
          stare: StareProblema.eliminata,
          data: DateTime(2026, 12, 15, 20),
        ),
      );
      final solutii = SolutiiRepositoryLocal(probleme: probleme);
      final s1 = await solutii.adaugaSolutie(
        idProblema: p1.id,
        idAutor: 'ana@exemplu.md',
        text: 'Strânge garnitura cu o cheie.',
      );
      final s2 = await solutii.adaugaSolutie(
        idProblema: p1.id,
        idAutor: 'mihai@exemplu.md',
        text: 'Schimbă robinetul cu unul nou.',
      );
      await solutii.stergeSolutie(s2.id);
      final c = await solutii.adaugaComentariu(
        idSolutie: s1.id,
        idAutor: 'ion@exemplu.md',
        text: 'Mulțumesc!',
      );
      await solutii.adaugaComentariu(
        idSolutie: s1.id,
        idAutor: 'ion@exemplu.md',
        text: 'A mers.',
      );
      await solutii.stergeComentariu(c.id);
      await solutii.evalueaza(
        idSolutie: s1.id,
        idEvaluator: 'ion@exemplu.md',
        nota: 5,
      );
      await probleme.raporteaza(
        tip: TipContinut.problema,
        idContinut: p1.id,
        idUtilizator: 'ana@exemplu.md',
        motiv: MotivRaportare.spam,
      );

      // Raportarea are ora de acum: e restantă pentru un „acum” peste 3 zile.
      final repo = AdministrareRepositoryLocal(
        probleme: probleme,
        solutii: solutii,
        acum: () => acum,
      );
      await repo.seteazaCategorieActiva('electricitate', false);
      final s = await repo.statistici();
      expect(s.problemeTotal, 4);
      expect(s.problemePublicate, 1);
      expect(s.problemeRezolvate, 1);
      expect(s.problemeAscunseEliminate, 2);
      expect(s.problemeSterseAutor, 0);
      expect(s.probleme7Zile, 3);
      expect(s.solutii, 1);
      expect(s.comentarii, 1);
      expect(s.evaluari, 1);
      expect(s.raportariNerezolvate, 1);
      expect(s.utilizatoriTotal, 3); // ion, ana, mihai: autori distincți
      expect(s.utilizatori7Zile, isNull);
      expect(s.traduceri, isNull);

      expect(s.peZile.length, 14);
      expect(s.peZile.first.zi, DateTime(2026, 12, 4));
      expect(s.peZile.last.zi, DateTime(2026, 12, 17));
      expect(s.peZile.last.numar, 1);
      expect(s.peZile[11].numar, 2); // 15 decembrie
      expect(s.peZile.where((z) => z.numar == 0).length, 12);

      expect(s.peCategorii.first.cod, 'instalatii_sanitare');
      expect(s.peCategorii.first.numar, 3);
      final ascunsa = s.peCategorii.firstWhere((c) => c.cod == 'electricitate');
      expect((ascunsa.activa, ascunsa.numar), (false, 1));
      expect(
        s.peCategorii.fold<int>(0, (t, c) => t + c.numar),
        s.problemeTotal,
      );

      final peste3Zile = await AdministrareRepositoryLocal(
        probleme: probleme,
        solutii: solutii,
        acum: () => DateTime.now().add(const Duration(days: 3)),
      ).statistici();
      expect(peste3Zile.raportariRestante, 1);
      expect(s.raportariRestante, 0);
    });
  });

  group('ecranul', () {
    Future<void> deschide(
      WidgetTester tester,
      AdministrareRepository repo, {
      Locale locale = const Locale('ro'),
      VoidCallback? onRaportari,
    }) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: Texte.localizationsDelegates,
          supportedLocales: Texte.supportedLocales,
          home: PanouScreen(repo: repo, onDeschideRaportari: onRaportari),
        ),
      );
    }

    Future<void> asteapta(WidgetTester tester) async {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('schelet, apoi cifrele; cardul deschide Raportări', (
      tester,
    ) async {
      final repo = _RepoPanou();
      var deschis = 0;
      await deschide(tester, repo, onRaportari: () => deschis++);
      await tester.pump();
      expect(find.byKey(const Key('schelet_panou')), findsOneWidget);

      repo.gata.complete(StatisticiAdmin.fromJson(jsonComplet()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('schelet_panou')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('panou_probleme'))).data,
        '1 234',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('panou_nerezolvate'))).data,
        '5',
      );
      expect(find.text('Peste 48 h: 2'), findsOneWidget);
      expect(find.textContaining('Actualizat la'), findsOneWidget);

      await tester.tap(find.byKey(const Key('card_raportari')));
      expect(deschis, 1);

      final grafic = find.byKey(const Key('grafic_zile'), skipOffstage: false);
      expect(grafic, findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('traduceri')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('77%'), findsOneWidget);
      expect(find.text('612 000 din 800 000 caractere (77%)'), findsOneWidget);
      expect(find.text('Grădină'), findsOneWidget);
      expect(find.text('Ascunsă'), findsOneWidget);
    });

    testWidgets('ecran îngust: activitatea și titlurile întregi', (
      tester,
    ) async {
      final repo = _RepoPanou()
        ..gata.complete(StatisticiAdmin.fromJson(jsonComplet()));
      await deschide(tester, repo);
      tester.view.physicalSize = const Size(1080, 1920); // 360 × 640
      await asteapta(tester);

      expect(
        tester.widget<Text>(find.byKey(const Key('panou_noi_7_zile'))).data,
        '+12',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('panou_utilizatori_noi')))
            .data,
        '+3',
      );
      final probleme = find.byKey(const Key('panou_probleme_stari'));
      await tester.scrollUntilVisible(
        probleme,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      for (final t in ['900', '250', '50', '34', '1 234']) {
        expect(
          find.descendant(of: probleme, matching: find.text(t)),
          findsOneWidget,
        );
      }
      final interactiuni = find.byKey(const Key('panou_interactiuni'));
      await tester.scrollUntilVisible(
        interactiuni,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      for (final t in ['700', '1 500', '320']) {
        expect(
          find.descendant(of: interactiuni, matching: find.text(t)),
          findsOneWidget,
        );
      }

      // Titlul graficului nu mai e tăiat cu „…”.
      final titlu = find.text('Probleme noi în ultimele 14 zile');
      await tester.scrollUntilVisible(
        titlu,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.renderObject<RenderParagraph>(titlu).didExceedMaxLines,
        isFalse,
      );
    });

    testWidgets('eroare: „Reîncearcă” încarcă din nou', (tester) async {
      final repo = _RepoPanou(esueazaPrimaData: true);
      await deschide(tester, repo);
      await asteapta(tester);
      expect(find.byKey(const Key('reincearca_admin')), findsOneWidget);
      expect(find.text(MesajeAdministrare.serverNepregatit), findsOneWidget);
      repo.gata.complete(StatisticiAdmin.fromJson(jsonComplet()));
      await tester.tap(find.byKey(const Key('reincearca_admin')));
      await asteapta(tester);
      expect(repo.incercari, 2);
      expect(find.byKey(const Key('card_raportari')), findsOneWidget);
    });

    testWidgets('fără traduceri și fără probleme noi: texte clare', (
      tester,
    ) async {
      final repo = _RepoPanou()
        ..gata.complete(
          StatisticiAdmin.fromJson({
            ...jsonComplet(),
            'traduceri': null,
            'raportari_nerezolvate': 0,
            'raportari_restante': 0,
            'probleme_pe_zile': [
              for (var i = 0; i < 14; i++)
                {
                  'zi': '2026-12-${(4 + i).toString().padLeft(2, '0')}',
                  'numar': 0,
                },
            ],
          }),
        );
      await deschide(tester, repo);
      await asteapta(tester);
      expect(find.text('Nicio raportare în așteptare.'), findsOneWidget);
      expect(
        find.byKey(const Key('grafic_gol'), skipOffstage: false),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('traduceri_indisponibil')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Indisponibil'), findsOneWidget);
    });

    testWidgets('în rusă: texte și numele rusești ale categoriilor', (
      tester,
    ) async {
      limbaCurenta = Limba.ru;
      final repo = _RepoPanou()
        ..gata.complete(StatisticiAdmin.fromJson(jsonComplet()));
      await deschide(tester, repo, locale: const Locale('ru'));
      await asteapta(tester);
      expect(find.text('Панель'), findsOneWidget);
      expect(find.text('Жалобы к рассмотрению'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Сад'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Сантехника'), findsOneWidget);
      expect(find.text('Grădină'), findsNothing);
    });

    testWidgets('în rusă, pe 360 × 640: toate titlurile întregi', (
      tester,
    ) async {
      limbaCurenta = Limba.ru;
      final repo = _RepoPanou()
        ..gata.complete(StatisticiAdmin.fromJson(jsonComplet()));
      await deschide(tester, repo, locale: const Locale('ru'));
      tester.view.physicalSize = const Size(1080, 1920);
      await asteapta(tester);
      for (final titlu in [
        'Активность',
        'Новые проблемы за 14 дней',
        'Проблемы по категориям',
        'Переводы (DeepL)',
      ]) {
        final f = find.text(titlu);
        await tester.scrollUntilVisible(
          f,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          tester.renderObject<RenderParagraph>(f).didExceedMaxLines,
          isFalse,
          reason: titlu,
        );
      }
      // Etichetele din „Активность” nu sunt tăiate nici ele.
      for (final eticheta in [
        'Новые проблемы',
        'Новые пользователи',
        'Скрыты / удалены',
        'Удалены автором',
      ]) {
        final f = find.text(eticheta, skipOffstage: false);
        expect(
          tester.renderObject<RenderParagraph>(f).didExceedMaxLines,
          isFalse,
          reason: eticheta,
        );
      }
    });
  });
}

/// Statistici controlate din test: încărcare lentă, eroare la prima
/// încercare.
class _RepoPanou extends AdministrareRepositoryLocal {
  final bool esueazaPrimaData;
  _RepoPanou({this.esueazaPrimaData = false});

  final gata = Completer<StatisticiAdmin>();
  int incercari = 0;

  @override
  Future<StatisticiAdmin> statistici() async {
    incercari++;
    if (esueazaPrimaData && incercari == 1) {
      throw AdministrareException(MesajeAdministrare.serverNepregatit);
    }
    return gata.future;
  }
}
