import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/servicii/traducator.dart';
import 'package:asistenta_casnica/features/administrare/continut_admin_screen.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/auth_fals.dart';

/// Serviciu fals în locul funcției „rapid-api” (DeepL): nu iese în rețea.
/// Traduce în „Это перевод” / „Aceasta e traducerea”, sau în ce scrie în
/// [raspunsuri]; aruncă [esec] dacă e setat. Ține minte cererile.
class TraducatorFals implements Traducator {
  final cereri = <(String, Limba)>[];
  final raspunsuri = <String, String>{};
  MotivEsecTraducere? esec;

  @override
  Future<String> traduce(String text, {required Limba tinta}) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (esec case final m?) throw TraducereException(m);
    cereri.add((text, tinta));
    return raspunsuri[text] ??
        switch (tinta) {
          Limba.ru => 'Это перевод',
          Limba.ro => 'Aceasta e traducerea',
        };
  }
}

void main() {
  late TraducatorFals fals;
  final initial = traducatorImplicit;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    fals = TraducatorFals();
    traducatorImplicit = fals;
  });
  tearDown(() {
    traducatorImplicit = initial;
    limbaCurenta = Limba.ro;
  });

  group('limba după alfabet', () {
    test('latin = română, chirilic = rusă, fără litere = necunoscută', () {
      expect(limbaDupaAlfabet('Cheama mester 098'), Limba.ro);
      expect(limbaDupaAlfabet('Picură de ieri, dar azi e mai tare.'), Limba.ro);
      expect(limbaDupaAlfabet('Кран на кухне течёт всю ночь.'), Limba.ru);
      // Predominant: o marcă latină într-un text rusesc rămâne rusă.
      expect(limbaDupaAlfabet('Котёл Bosch не включается'), Limba.ru);
      expect(limbaDupaAlfabet('098 765 432'), isNull);
      expect(limbaDupaAlfabet('👍 !!!'), isNull);
    });
  });

  group('împărțirea în bucăți de cel mult 1000 de caractere', () {
    String lipeste(List<Bucata> b) =>
        b.map((x) => '${x.text}${x.separator}').join();

    test('textul scurt rămâne o singură bucată', () {
      final b = imparteText('Robinetul picură.');
      expect(b, [(text: 'Robinetul picură.', separator: '')]);
    });

    test('paragrafele (titlul și descrierea) sunt bucăți separate', () {
      final b = imparteText('Robinet stricat\n\nPicură toată noaptea.');
      expect(b.map((x) => x.text), [
        'Robinet stricat',
        'Picură toată noaptea.',
      ]);
      expect(lipeste(b), 'Robinet stricat\n\nPicură toată noaptea.');
    });

    test('un text de 2000 de caractere se taie la sfârșit de propoziție', () {
      const propozitie = 'Garnitura robinetului s-a uzat complet. ';
      final text = (propozitie * 50).trim(); // ~2000 de caractere
      final b = imparteText(text);
      expect(b.length, greaterThan(1));
      for (final x in b) {
        expect(x.text.length, lessThanOrEqualTo(limitaBucata));
        expect(x.text, endsWith('complet.'));
      }
      expect(lipeste(b), text);
    });

    test('o propoziție uriașă se taie între cuvinte, apoi pe caractere', () {
      final cuvinte = List.filled(400, 'robinet').join(' '); // ~3200
      final b = imparteText(cuvinte);
      expect(b.every((x) => x.text.length <= limitaBucata), isTrue);
      expect(lipeste(b), cuvinte);

      final faraSpatii = 'a' * 2500;
      final c = imparteText(faraSpatii);
      expect(c.map((x) => x.text.length), [1000, 1000, 500]);
      expect(lipeste(c), faraSpatii);
    });
  });

  test('răspunsurile funcției „rapid-api”: 429 cu motiv → limită; altfel '
      'indisponibil', () {
    expect(
      motivDinRaspuns(429, {'eroare': 'limita_zilnica'}),
      MotivEsecTraducere.limitaZilnica,
    );
    expect(
      motivDinRaspuns(429, {'eroare': 'plafon'}),
      MotivEsecTraducere.plafon,
    );
    for (final (status, corp) in <(int, Object?)>[
      (401, {'eroare': 'neautentificat'}),
      (502, {'eroare': 'indisponibil'}),
      (500, 'text'),
      (429, null),
    ]) {
      expect(motivDinRaspuns(status, corp), MotivEsecTraducere.indisponibil);
    }
  });

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();
  }

  /// Aduce [f] în mijlocul ecranului (nu acoperit de bara de jos) și îl apasă.
  Future<void> apasa(WidgetTester tester, Finder f) async {
    await tester.runAsync(
      () => Scrollable.ensureVisible(tester.element(f), alignment: 0.5),
    );
    await tester.pumpAndSettle();
    await tester.tap(f);
  }

  Problema problema({
    String titlu = 'Robinetul picura',
    String descriere = 'Picura toata noaptea, chiar si strans tare.',
  }) => Problema(
    id: 'p1',
    titlu: titlu,
    descriere: descriere,
    idCategorie: 'instalatii_sanitare',
    urgenta: NivelUrgenta.ridicat,
    stare: StareProblema.publicata,
    idAutor: 'ion@exemplu.md',
    dataPublicarii: DateTime(2026, 12, 1),
  );

  Problema problemaRusa() => problema(
    titlu: 'Кран течёт',
    descriere: 'Течёт всю ночь, даже закрытый.',
  );

  /// Pagina problemei, cu interfața în [limba]; conectată ca Elena, dacă
  /// nu e [vizitator].
  Future<void> deschide(
    WidgetTester tester, {
    required Limba limba,
    Problema? p,
    bool vizitator = false,
    Future<void> Function()? pregateste,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(() async {
      await auth.init();
      await auth.schimbaLimba(limba);
      if (!vizitator) {
        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
      }
      await pregateste?.call();
    });
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          theme: buildTheme(),
          locale: limba.locale,
          supportedLocales: Texte.supportedLocales,
          localizationsDelegates: Texte.localizationsDelegates,
          home: ProblemDetailScreen(problema: p ?? problema()),
        ),
      ),
    );
    await asteapta(tester);
  }

  final link = find.byKey(const Key('arata_traducerea'));
  final caseta = find.byKey(const Key('traducere_automata'));

  group('când apare linkul', () {
    testWidgets('text în română, interfață în rusă: „Показать перевод”', (
      tester,
    ) async {
      await deschide(tester, limba: Limba.ru);
      expect(link, findsOneWidget);
      expect(find.text('Показать перевод'), findsOneWidget);
      // Decizia e locală: nimic trimis până la apăsare.
      expect(fals.cereri, isEmpty);
    });

    testWidgets('aceeași limbă: fără link', (tester) async {
      await deschide(tester, limba: Limba.ro);
      expect(link, findsNothing);
    });

    testWidgets('text în rusă, interfață în română: „Arată traducerea”', (
      tester,
    ) async {
      await deschide(tester, limba: Limba.ro, p: problemaRusa());
      expect(find.text('Arată traducerea'), findsOneWidget);
    });

    testWidgets('fără litere: fără link', (tester) async {
      await deschide(
        tester,
        limba: Limba.ru,
        p: problema(titlu: '098 765 432', descriere: '12345 67890 !!! 000 111'),
      );
      expect(link, findsNothing);
    });

    testWidgets('vizitator (neconectat): fără link', (tester) async {
      await deschide(tester, limba: Limba.ru, vizitator: true);
      expect(link, findsNothing);
    });
  });

  group('la apăsare', () {
    testWidgets('arată traducerea (DeepL); „Показать оригинал” o ascunde; a '
        'doua oară vine din memoria ecranului', (tester) async {
      await deschide(tester, limba: Limba.ru);
      await tester.tap(link);
      await tester.pump();
      expect(find.byKey(const Key('traducere_se_incarca')), findsOneWidget);
      expect(find.text('Перевод…'), findsOneWidget);
      await asteapta(tester);

      expect(caseta, findsOneWidget);
      expect(find.text('Автоматический перевод (DeepL)'), findsOneWidget);
      expect(find.text('Это перевод\n\nЭто перевод'), findsOneWidget);
      // Originalul rămâne afișat deasupra.
      expect(find.text('Robinetul picura'), findsOneWidget);
      // Titlul și descrierea, separat, spre rusă.
      expect(fals.cereri, [
        ('Robinetul picura', Limba.ru),
        ('Picura toata noaptea, chiar si strans tare.', Limba.ru),
      ]);

      await tester.tap(find.byKey(const Key('arata_originalul')));
      await tester.pumpAndSettle();
      expect(caseta, findsNothing);
      expect(link, findsOneWidget);

      await tester.tap(link);
      await asteapta(tester);
      expect(caseta, findsOneWidget);
      expect(fals.cereri, hasLength(2));
    });

    testWidgets('în română: „Traducere automată (DeepL)”', (tester) async {
      await deschide(tester, limba: Limba.ro, p: problemaRusa());
      await tester.tap(link);
      await asteapta(tester);
      expect(find.text('Traducere automată (DeepL)'), findsOneWidget);
      expect(
        find.text('Aceasta e traducerea\n\nAceasta e traducerea'),
        findsOneWidget,
      );
    });

    testWidgets('o descriere lungă se trimite în bucăți de cel mult 1000', (
      tester,
    ) async {
      final lunga = ('Garnitura robinetului s-a uzat complet. ' * 45).trim();
      await deschide(
        tester,
        limba: Limba.ru,
        p: problema(descriere: lunga),
      );
      await apasa(tester, link);
      await asteapta(tester);
      expect(fals.cereri.length, greaterThanOrEqualTo(3));
      expect(fals.cereri.every((c) => c.$1.length <= limitaBucata), isTrue);
      expect(caseta, findsOneWidget);
    });

    for (final (motiv, ro, ru) in [
      (
        MotivEsecTraducere.indisponibil,
        'Traducerea nu este disponibilă acum.',
        'Перевод сейчас недоступен.',
      ),
      (
        MotivEsecTraducere.limitaZilnica,
        'Ai atins limita de traduceri pentru azi. Încearcă mâine.',
        'Вы достигли лимита переводов на сегодня. Попробуйте завтра.',
      ),
      (
        MotivEsecTraducere.plafon,
        'Traducerile automate nu mai sunt disponibile în aplicație.',
        'Автоматические переводы в приложении больше недоступны.',
      ),
    ]) {
      testWidgets('eroare ${motiv.name}: mesaj clar în rusă, fără casetă', (
        tester,
      ) async {
        fals.esec = motiv;
        await deschide(tester, limba: Limba.ru);
        await tester.tap(link);
        await asteapta(tester);
        expect(find.text(ru), findsOneWidget);
        expect(caseta, findsNothing);
        expect(tester.takeException(), isNull);
        // Linkul rămâne, pentru o nouă încercare.
        expect(link, findsOneWidget);
      });

      testWidgets('eroare ${motiv.name}: mesaj clar în română', (tester) async {
        fals.esec = motiv;
        await deschide(tester, limba: Limba.ro, p: problemaRusa());
        await tester.tap(link);
        await asteapta(tester);
        expect(find.text(ro), findsOneWidget);
        expect(caseta, findsNothing);
      });
    }

    testWidgets('fără internet, apoi cu internet: a doua încercare reușește', (
      tester,
    ) async {
      fals.esec = MotivEsecTraducere.indisponibil;
      await deschide(tester, limba: Limba.ru);
      await tester.tap(link);
      await asteapta(tester);
      expect(find.text('Перевод сейчас недоступен.'), findsOneWidget);

      fals.esec = null;
      await tester.tap(link);
      await asteapta(tester);
      expect(caseta, findsOneWidget);
      expect(find.text('Перевод сейчас недоступен.'), findsNothing);
    });
  });

  testWidgets('soluțiile și comentariile au propriul link; aplicația nu '
      'salvează traducerea', (tester) async {
    late String idSolutie;
    await deschide(
      tester,
      limba: Limba.ru,
      p: problema(titlu: '098', descriere: '12345 67890 000 111 222'),
      pregateste: () async {
        final r = SolutiiRepositoryLocal();
        final s = await r.adaugaSolutie(
          idProblema: 'p1',
          idAutor: 'ion@exemplu.md',
          text: 'Strange garnitura cu o cheie.',
        );
        idSolutie = s.id;
        await r.adaugaComentariu(
          idSolutie: s.id,
          idAutor: 'ana@exemplu.md',
          text: 'Daca apar intrebari, apeleaza.',
        );
      },
    );
    final prefsInainte = (await tester.runAsync(SharedPreferences.getInstance))!
        .getKeys()
        .toSet();

    final linkSolutie = find.descendant(
      of: find.byKey(ValueKey('traducere-solutie-$idSolutie')),
      matching: link,
    );
    await tester.ensureVisible(linkSolutie);
    await tester.tap(linkSolutie);
    await asteapta(tester);
    expect(find.text('Это перевод'), findsOneWidget);

    await tester.ensureVisible(find.text('1 комментарий'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 комментарий'));
    await asteapta(tester);
    final linkComentariu = find.descendant(
      of: find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'traducere-comentariu-',
            ),
      ),
      matching: link,
    );
    await apasa(tester, linkComentariu);
    await asteapta(tester);
    expect(
      fals.cereri.map((c) => c.$1),
      contains('Daca apar intrebari, apeleaza.'),
    );

    // Nimic nou în preferințe, iar soluția salvată are tot textul original.
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(prefs.getKeys().toSet(), prefsInainte);
    final solutie = (await tester.runAsync(
      () => SolutiiRepositoryLocal().solutiiPentru('p1'),
    ))!.single;
    expect(solutie.text, 'Strange garnitura cu o cheie.');
  });

  testWidgets('administratorul: link pentru conținutul raportat, nu pentru '
      'motivele rapide', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: AuthFals());
    late Raportare r;
    await tester.runAsync(() async {
      await auth.init();
      await auth.schimbaLimba(Limba.ru);
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
      final p = await ProblemeRepositoryLocal().adauga(problema());
      final s = await SolutiiRepositoryLocal().adaugaSolutie(
        idProblema: p.id,
        idAutor: 'ion@exemplu.md',
        text: 'Strange garnitura cu o cheie.',
      );
      r = await ProblemeRepositoryLocal().raporteaza(
        tip: TipContinut.solutie,
        idContinut: s.id,
        idUtilizator: 'ana@exemplu.md',
        motiv: MotivRaportare.spam,
      );
    });
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: Texte.supportedLocales,
          localizationsDelegates: Texte.localizationsDelegates,
          home: ContinutAdminScreen.pentruRaportare(
            AdministrareRepositoryLocal(),
            r,
          ),
        ),
      ),
    );
    await asteapta(tester);
    // Problema și soluția raportată; motivul rapid („Спам или реклама”)
    // e text al interfeței și nu primește link.
    expect(link, findsNWidgets(2));
  });
}
