import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/categorie.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/features/administrare/gestionare_screen.dart';
import 'package:asistenta_casnica/features/probleme/logica/sugestie_categorie.dart';
import 'package:asistenta_casnica/features/probleme/new_problem_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rândurile „categorii” după categorii_administrare.sql.
List<Map<String, dynamic>> randuriNoi({bool gradinaActiva = true}) => [
  {
    'id': 1,
    'cod': 'electrocasnice',
    'denumire': 'Electrocasnice',
    'denumire_ru': 'Бытовая техника',
    'activa': true,
  },
  {
    'id': 2,
    'cod': 'instalatii_sanitare',
    'denumire': 'Instalații sanitare',
    'denumire_ru': 'Сантехника',
    'activa': true,
  },
  {
    'id': 3,
    'cod': 'electricitate',
    // redenumită de administrator: recunoscută tot după cod
    'denumire': 'Electricitate și iluminat',
    'denumire_ru': 'Электрика и свет',
    'activa': true,
  },
  {
    'id': 9,
    'cod': null,
    'denumire': 'Grădină',
    'denumire_ru': 'Сад',
    'activa': gradinaActiva,
  },
];

Problema problema({String categorie = 'electricitate'}) => Problema(
  id: 'p1',
  titlu: 'Titlu de test',
  descriere: 'O descriere suficient de lungă pentru test.',
  idCategorie: categorie,
  urgenta: NivelUrgenta.mediu,
  stare: StareProblema.publicata,
  idAutor: 'elena@exemplu.md',
  dataPublicarii: DateTime(2026, 12, 1),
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

  group('potrivirea cuvintelor-cheie', () {
    test('română: terminații diferite, fără diacritice', () {
      expect(cuvantulApare('chiuvetă', 'Chiuveta s-a înfundat'), isTrue);
      expect(cuvantulApare('chiuvetă', 'scurgerea chiuvetei'), isTrue);
      expect(cuvantulApare('robinet', 'Robinetul picură'), isTrue);
      expect(cuvantulApare('Ușă', 'usa nu se inchide'), isTrue);
      expect(cuvantulApare('centrală', 'centralei termice'), isTrue);
    });

    test('rusă: terminații diferite, ё = е', () {
      expect(cuvantulApare('раковина', 'Засорилась раковина'), isTrue);
      expect(cuvantulApare('раковина', 'слив раковины'), isTrue);
      expect(cuvantulApare('холодильник', 'Холодильник не морозит'), isTrue);
      expect(cuvantulApare('холодильник', 'в холодильнике'), isTrue);
      expect(cuvantulApare('счётчик', 'Счетчик крутится'), isTrue);
      expect(cuvantulApare('розетк', 'Розетка искрит'), isTrue);
    });

    test('cuvintele de cel mult 4 litere trebuie să apară exact', () {
      expect(cuvantulApare('apa', 'Apăs butonul'), isFalse);
      expect(cuvantulApare('apa', 'curge apa'), isTrue);
      expect(cuvantulApare('кран', 'крана нет'), isFalse);
      expect(cuvantulApare('кран', 'течёт кран'), isTrue);
      expect(cuvantulApare('газ', 'газета'), isFalse);
    });

    test('expresiile trebuie să apară întocmai', () {
      expect(cuvantulApare('aer condiționat', 'Aerul conditionat'), isFalse);
      expect(
        cuvantulApare('aer condiționat', 'aer conditionat stricat'),
        isTrue,
      );
      expect(cuvantulApare('теплый пол', 'Тёплый пол не греет'), isTrue);
      expect(cuvantulApare('теплый пол', 'теплый, но пол'), isFalse);
    });

    test('textul rusesc nu mai e șters la normalizare', () {
      expect(normalizeazaText('Кран, течёт!'), 'кран течет');
      expect(normalizeazaText('Țeavă spartă'), 'teava sparta');
    });

    test('„priza” și „prize” se numără o singură dată', () {
      expect(
        scoruriCategorii('Priza de lângă robinet', '')['electricitate'],
        2,
      );
      expect(sugereazaCategorie('Priza de lângă robinet', ''), isNull);
    });
  });

  group('sugestia, din baza de date sau din rezervă', () {
    test('fără baza de date: rezerva în română și în rusă', () {
      expect(cuvinteDinServer, isFalse);
      expect(
        sugereazaCategorie('Течёт кран на кухне', ''),
        'instalatii_sanitare',
      );
      expect(sugereazaCategorie('Розетка искрит', ''), 'electricitate');
      expect(
        sugereazaCategorie('Плесень и грибок в углу', ''),
        'curatenie_igiena',
      );
      expect(sugereazaCategorie('Robinetul picură', ''), 'instalatii_sanitare');
    });

    test(
      'categorie nouă: sugerată doar după cuvintele ei din baza de date',
      () {
        actualizeazaCategorii(randuriNoi());
        actualizeazaCuvinte([
          {'categorie_id': 9, 'limba': 'ro', 'cuvant': 'gazon'},
          {'categorie_id': 9, 'limba': 'ru', 'cuvant': 'газон'},
          {'categorie_id': 2, 'limba': 'ro', 'cuvant': 'robinet'},
        ]);
        expect(cuvinteDinServer, isTrue);
        expect(sugereazaCategorie('Gazonul s-a uscat', ''), 'cat_9');
        expect(sugereazaCategorie('Газон пожелтел', ''), 'cat_9');
        expect(
          sugereazaCategorie('Robinetul picură', ''),
          'instalatii_sanitare',
        );
        // Cu cuvintele din baza de date, rezerva nu se mai folosește:
        // „frigider” nu e printre cuvintele din baza de date.
        expect(sugereazaCategorie('Frigiderul nu răcește', ''), isNull);
      },
    );

    test('categorie nouă fără cuvinte: nicio sugestie', () {
      actualizeazaCategorii(randuriNoi());
      actualizeazaCuvinte([]);
      expect(scoruriCategorii('Grădină', '')['cat_9'], 0);
      expect(
        sugereazaCategorie('Grădină', 'Grădina e plină de buruieni.'),
        isNull,
      );
    });

    test('categoria ascunsă nu e sugerată niciodată', () {
      actualizeazaCategorii(randuriNoi(gradinaActiva: false));
      actualizeazaCuvinte([
        {'categorie_id': 9, 'limba': 'ro', 'cuvant': 'gazon'},
      ]);
      expect(scoruriCategorii('Gazon', '').containsKey('cat_9'), isFalse);
      expect(sugereazaCategorie('Gazonul s-a uscat', ''), isNull);
    });

    test('rezerva din aplicație = seed-ul din categorii_administrare.sql', () {
      final sql = File('supabase/categorii_administrare.sql')
          .readAsStringSync();
      Map<String, List<String>> din(String limba) {
        final start = sql.indexOf("select c.id, '$limba', w");
        final sectiune = sql.substring(start, sql.indexOf('as l(cod', start));
        return {
          for (final m in RegExp(
            r"\('(\w+)', array\[(.*?)\]::text\[\]\)",
            dotAll: true,
          ).allMatches(sectiune))
            m[1]!: [
              for (final w in RegExp("'([^']*)'").allMatches(m[2]!)) w[1]!,
            ],
        };
      }

      expect(din('ro'), cuvinteRezervaRo);
      expect(din('ru'), cuvinteRezervaRu);
      expect(cuvinteRezervaRo.keys, categoriiImplicite.map((c) => c.id));
      expect(cuvinteRezervaRu.keys, categoriiImplicite.map((c) => c.id));
    });

    test('rezerva respectă regulile (2–30 caractere, cel mult 50)', () {
      for (final lista in [
        ...cuvinteRezervaRo.values,
        ...cuvinteRezervaRu.values,
      ]) {
        expect(ValidariCategorie.cuvinte(lista.join(', ')), isNull);
      }
    });
  });

  group('cuvintele-cheie scrise de administrator', () {
    test('despărțite prin virgulă, curățate, fără dubluri', () {
      expect(ValidariCategorie.desparte(' Gazon, gazon ,, IARBĂ, Газон '), [
        'gazon',
        'iarbă',
        'газон',
      ]);
      expect(ValidariCategorie.desparte(null), isEmpty);
      expect(ValidariCategorie.desparte(' , '), isEmpty);
    });

    test('reguli: lungime, caractere, număr', () {
      expect(ValidariCategorie.cuvinte(''), isNull);
      expect(
        ValidariCategorie.cuvinte('gazon, aer condiționat, теплый пол'),
        isNull,
      );
      expect(ValidariCategorie.cuvinte('a'), contains('2–30'));
      expect(ValidariCategorie.cuvinte('x' * 31), contains('2–30'));
      expect(ValidariCategorie.cuvinte('iarbă!'), contains('iarbă!'));
      expect(ValidariCategorie.cuvinte('-gazon'), isNotNull);
      expect(
        ValidariCategorie.cuvinte(
          List.generate(50, (i) => 'cuvant$i').join(','),
        ),
        isNull,
      );
      expect(
        ValidariCategorie.cuvinte(
          List.generate(51, (i) => 'cuvant$i').join(','),
        ),
        contains('50'),
      );
      expect(ValidariCategorie.nume(' A '), isNotNull);
      expect(ValidariCategorie.nume('Grădină'), isNull);
      expect(ValidariCategorie.nume('x' * 61), isNotNull);
    });

    test('datele invalide nu ajung la server', () {
      expect(
        () => const DateCategorie(ro: 'Grădină', ru: '').verificata(),
        throwsA(isA<AdministrareException>()),
      );
      final d = const DateCategorie(
        ro: ' Grădină ',
        ru: 'Сад',
        cuvinteRo: ['Gazon', 'gazon'],
      ).verificata();
      expect(d.ro, 'Grădină');
      expect(d.cuvinteRo, ['gazon']);
    });
  });

  group('categoriile din baza de date', () {
    test('recunoscute după cod, cu nume RU și stare', () {
      actualizeazaCategorii(randuriNoi(gradinaActiva: false));
      expect(categorii.map((c) => c.id), [
        'electrocasnice',
        'instalatii_sanitare',
        'electricitate',
        'cat_9',
      ]);
      expect(
        categoriaDupaId('electricitate')!.nume,
        'Electricitate și iluminat',
      );
      expect(categoriaDupaId('cat_9')!.activa, isFalse);
      expect(categoriiActive.map((c) => c.id), isNot(contains('cat_9')));
      expect(idServerCategorie('cat_9'), 9);

      limbaCurenta = Limba.ru;
      expect(categoriaDupaId('electricitate')!.nume, 'Электрика и свет');
      expect(categoriaDupaId('cat_9')!.nume, 'Сад');
    });

    test('fără nume RU: cele 6 inițiale din fișierele de limbă', () {
      limbaCurenta = Limba.ru;
      expect(categoriaDupaId('instalatii_sanitare')!.nume, 'Сантехника');
      const nou = Categorie(id: 'cat_5', denumire: 'Garaj');
      expect(nou.nume, 'Garaj');
    });

    test('baza de date veche (fără `cod`): după denumire, toate active', () {
      actualizeazaCategorii([
        {'id': 3, 'denumire': 'Electricitate'},
        {'id': 9, 'denumire': 'Grădină'},
      ]);
      expect(categorii.map((c) => c.id), ['electricitate', 'cat_9']);
      expect(categorii.every((c) => c.activa), isTrue);
    });

    test('formularul: active și categoria veche a problemei modificate', () {
      actualizeazaCategorii(randuriNoi(gradinaActiva: false));
      expect(
        categoriiPentruProblema(null).map((c) => c.id),
        isNot(contains('cat_9')),
      );
      expect(
        categoriiPentruProblema('cat_9').map((c) => c.id),
        contains('cat_9'),
      );
    });

    test('model: JSON', () {
      const c = Categorie(
        id: 'cat_9',
        denumire: 'Grădină',
        denumireRu: 'Сад',
        activa: false,
      );
      final j = Categorie.fromJson(jsonDecode(jsonEncode(c.toJson())));
      expect(
        (j.id, j.denumire, j.denumireRu, j.activa),
        ('cat_9', 'Grădină', 'Сад', false),
      );
      expect(Categorie.fromJson({'id': 'x', 'denumire': 'X'}).activa, isTrue);
    });
  });

  group('administrarea locală', () {
    test('adaugă, modifică, ascunde, reactivează — totul în jurnal', () async {
      final repo = AdministrareRepositoryLocal(numeAdmin: 'Admin');
      expect((await repo.categoriiAdmin()).length, 6);
      expect(cuvinteDinServer, isTrue);

      await repo.adaugaCategorie(
        const DateCategorie(
          ro: 'Grădină',
          ru: 'Сад',
          cuvinteRo: ['Gazon', 'gazon'],
          cuvinteRu: ['газон'],
        ),
      );
      var lista = await repo.categoriiAdmin();
      final g = lista.last;
      expect(g.categorie.denumire, 'Grădină');
      expect(g.cuvinte.ro, ['gazon']);
      expect(categoriaDupaId(g.categorie.id), isNotNull);
      expect(sugereazaCategorie('Gazonul s-a uscat', ''), g.categorie.id);

      await expectLater(
        repo.adaugaCategorie(const DateCategorie(ro: 'GRĂDINĂ', ru: 'Другое')),
        throwsA(isA<AdministrareException>()),
      );

      await repo.modificaCategorie(
        g.categorie.id,
        const DateCategorie(
          ro: 'Grădină și curte',
          ru: 'Сад',
          cuvinteRo: ['gazon'],
          cuvinteRu: ['газон'],
        ),
      );
      await repo.seteazaCategorieActiva(g.categorie.id, false);
      await repo.seteazaCategorieActiva(g.categorie.id, false); // fără efect
      lista = await repo.categoriiAdmin();
      expect(lista.last.categorie.activa, isFalse);
      expect(categoriiActive.map((c) => c.id), isNot(contains(g.categorie.id)));
      expect(sugereazaCategorie('Gazonul s-a uscat', ''), isNull);
      await repo.seteazaCategorieActiva(g.categorie.id, true);

      final jurnal = (await repo.jurnal()).map((j) => j.actiune).toList();
      expect(jurnal, [
        'categorie: reactivata',
        'categorie: ascunsa',
        'categorie: redenumita',
        'categorie: adaugata',
      ]);
    });

    test('numărul de probleme pe categorie', () async {
      await ProblemeRepositoryLocal().adauga(problema());
      final lista = await AdministrareRepositoryLocal().categoriiAdmin();
      expect(
        lista
            .firstWhere((c) => c.categorie.id == 'electricitate')
            .numarProbleme,
        1,
      );
    });
  });

  group('Gestionare → Categorii', () {
    Future<void> deschide(
      WidgetTester tester,
      AdministrareRepository repo, {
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
          home: GestionareScreen(repo: repo),
        ),
      );
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();
    }

    /// Derulează înapoi până la [tinta] (antetul, comutatorul).
    Future<void> urca(WidgetTester tester, Finder tinta) async {
      await tester.scrollUntilVisible(
        tinta,
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    Future<void> asteapta(WidgetTester tester) async {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('lista, adăugare cu cuvinte, ascundere cu confirmare', (
      tester,
    ) async {
      final repo = AdministrareRepositoryLocal(numeAdmin: 'Admin');
      await deschide(tester, repo);
      expect(find.text('Instalații sanitare'), findsOneWidget);
      expect(find.text('Сантехника'), findsOneWidget);
      expect(find.text('Nicio problemă'), findsNWidgets(6));
      expect(find.text('22 RO · 23 RU'), findsOneWidget); // electrocasnice
      expect(
        tester.widget<Text>(find.byKey(const Key('stat_categorii'))).data,
        '6',
      );

      // Adăugare: întâi un cuvânt invalid.
      await tester.tap(find.byKey(const Key('adauga_categorie')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Separate prin virgulă'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('categorie_ro')), 'Grădină');
      await tester.enterText(find.byKey(const Key('categorie_ru')), 'Сад');
      await tester.enterText(
        find.byKey(const Key('categorie_cuvinte_ro')),
        'gazon, iarbă!',
      );
      await tester.tap(find.byKey(const Key('salveaza_categorie')));
      await tester.pumpAndSettle();
      expect(find.textContaining('doar litere'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('categorie_cuvinte_ro')),
        'gazon, gard',
      );
      await tester.tap(find.byKey(const Key('salveaza_categorie')));
      await asteapta(tester);
      expect(find.text('Categoria a fost adăugată.'), findsOneWidget);
      expect(find.text('Grădină'), findsOneWidget);
      expect(find.text('2 RO · 0 RU'), findsOneWidget);

      // Un nume existent: eroarea rămâne în formular.
      await tester.tap(find.byKey(const Key('adauga_categorie')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('categorie_ro')), 'grădină');
      await tester.enterText(find.byKey(const Key('categorie_ru')), 'Другой');
      await tester.tap(find.byKey(const Key('salveaza_categorie')));
      await asteapta(tester);
      expect(find.byKey(const Key('categorie_eroare')), findsOneWidget);
      await tester.tap(find.text('Anulează'));
      await tester.pumpAndSettle();

      // Ascundere: cere confirmare.
      final id = categorii.last.id;
      await tester.ensureVisible(find.byKey(ValueKey('actiuni-categorie-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('actiuni-categorie-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ascunde'));
      await tester.pumpAndSettle();
      expect(find.text('Ascunzi categoria „Grădină”?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirma_ascundere')));
      await asteapta(tester);
      expect(find.text('Ascunsă'), findsOneWidget);
      expect(find.byKey(const Key('grup_ascunse')), findsOneWidget);
      expect(find.text('Ascunse (1)'), findsOneWidget);
      expect(categoriaDupaId(id)!.activa, isFalse);

      // Reactivare, fără confirmare.
      await tester.ensureVisible(find.byKey(ValueKey('actiuni-categorie-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('actiuni-categorie-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reactivează'));
      await asteapta(tester);
      expect(find.text('Ascunsă'), findsNothing);
      expect(find.byKey(const Key('grup_ascunse')), findsNothing);

      // 7 categorii, toate active din nou.
      await urca(tester, find.byKey(const Key('stat_categorii')));
      expect(
        tester.widget<Text>(find.byKey(const Key('stat_categorii'))).data,
        '7',
      );

      // Jurnalul, în fila lui: toate acțiunile, azi.
      await tester.tap(find.textContaining('Jurnal ·'));
      await tester.pumpAndSettle();
      expect(find.text('Categorie adăugată'), findsOneWidget);
      expect(find.text('Categorie ascunsă'), findsOneWidget);
      expect(find.text('Categorie reactivată'), findsOneWidget);
      expect(find.text('AZI'), findsOneWidget);
    });

    testWidgets('redenumire: valorile vechi în formular', (tester) async {
      final repo = AdministrareRepositoryLocal(numeAdmin: 'Admin');
      await deschide(tester, repo);
      await tester.ensureVisible(
        find.byKey(const ValueKey('actiuni-categorie-electricitate')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('actiuni-categorie-electricitate')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modifică'));
      await tester.pumpAndSettle();
      expect(find.text('Modifică categoria'), findsOneWidget);
      expect(find.text('Electricitate'), findsWidgets);
      await tester.enterText(
        find.byKey(const Key('categorie_ro')),
        'Electricitate și iluminat',
      );
      await tester.tap(find.byKey(const Key('salveaza_categorie')));
      await asteapta(tester);
      expect(find.text('Modificările au fost salvate.'), findsOneWidget);
      expect(find.text('Electricitate și iluminat'), findsOneWidget);
      await urca(tester, find.textContaining('Jurnal ·'));
      await tester.tap(find.textContaining('Jurnal ·'));
      await tester.pumpAndSettle();
      expect(find.text('Categorie redenumită'), findsOneWidget);
      expect(find.text('Cuvinte-cheie modificate'), findsNothing);
    });

    testWidgets('eroare la încărcare: mesaj și „trage în jos”', (tester) async {
      await deschide(tester, _RepoStricat());
      expect(find.byKey(const Key('categorii_eroare')), findsOneWidget);
      expect(find.textContaining('Trage în jos'), findsWidgets);
      expect(find.byKey(const Key('adauga_categorie')), findsNothing);
    });

    testWidgets('în rusă: numele rusesc întâi, texte în rusă', (tester) async {
      limbaCurenta = Limba.ru;
      await deschide(
        tester,
        AdministrareRepositoryLocal(numeAdmin: 'Admin'),
        locale: const Locale('ru'),
      );
      expect(find.text('Добавить категорию'), findsOneWidget);
      expect(find.text('Сантехника'), findsOneWidget);
      expect(find.text('Нет проблем'), findsNWidgets(6));
    });
  });

  group('formularul problemei', () {
    Future<void> deschide(WidgetTester tester, {Problema? p}) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ro'),
          localizationsDelegates: Texte.localizationsDelegates,
          supportedLocales: Texte.supportedLocales,
          home: NewProblemScreen(problema: p),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('problemă nouă: categoria ascunsă nu apare', (tester) async {
      actualizeazaCategorii(randuriNoi(gradinaActiva: false));
      await deschide(tester);
      expect(find.text('Grădină', skipOffstage: false), findsNothing);
      expect(
        find.text('Instalații sanitare', skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('modificare: categoria veche, ascunsă, rămâne aleasă', (
      tester,
    ) async {
      actualizeazaCategorii(randuriNoi(gradinaActiva: false));
      await deschide(tester, p: problema(categorie: 'cat_9'));
      expect(find.text('Grădină', skipOffstage: false), findsOneWidget);
    });
  });
}

/// Un repository a cărui listă de categorii nu se poate încărca.
class _RepoStricat extends AdministrareRepositoryLocal {
  @override
  Future<List<CategorieAdmin>> categoriiAdmin() async =>
      throw const SocketException('fără internet');
}
