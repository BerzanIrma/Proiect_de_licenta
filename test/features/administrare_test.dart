import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/models/statistici_admin.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository_supabase.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/raportari_conversii.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/administrare/admin_navigation.dart';
import 'package:asistenta_casnica/features/administrare/continut_screen.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../helpers/auth_fals.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => AuthFals.profilIndisponibil = false);

  // ---- Conversii și reguli (fără interfață) ----

  group('raportări în baza de date', () {
    test('motivul: cod și detalii într-o singură coloană', () {
      expect(motivPentruServer(MotivRaportare.spam, '  '), 'spam');
      expect(
        motivPentruServer(MotivRaportare.periculos, ' Curent: 220 V '),
        'periculos: Curent: 220 V',
      );
      expect(motivDinServer('periculos: Curent: 220 V'), (
        MotivRaportare.periculos,
        'Curent: 220 V',
      ));
      expect(motivDinServer('spam'), (MotivRaportare.spam, null));
      expect(motivDinServer('Scris de mână'), (
        MotivRaportare.altul,
        'Scris de mână',
      ));
    });

    test('rândul „raportari”', () {
      final r = raportareDinRand({
        'id': 9,
        'id_utilizator': 'uuid-elena',
        'tip_continut': 'comentariu',
        'id_problema': null,
        'id_solutie': null,
        'id_comentariu': 31,
        'motiv': 'ofensator: Jignește.',
        'stare': 'acceptata',
        'data_raportare': '2026-12-01T10:00:00Z',
        'decizie': 'ascunsa',
        'motiv_decizie': 'Limbaj ofensator.',
        'data_decizie': '2026-12-02T10:00:00Z',
      });
      expect(r.id, '9');
      expect(r.tip, TipContinut.comentariu);
      expect(r.idContinut, '31');
      expect(r.motiv, MotivRaportare.ofensator);
      expect(r.text, 'Jignește.');
      expect(r.stare, StareRaportare.acceptata);
      expect(r.decizie, DecizieModerare.ascunsa);
      expect(r.motivDecizie, 'Limbaj ofensator.');
    });

    test('ordinea: nerezolvate de la cea mai veche, apoi rezolvate', () {
      Raportare r(String id, int zi, {StareRaportare? stare}) => Raportare(
        id: id,
        tip: TipContinut.problema,
        idContinut: 'p',
        idUtilizator: 'u',
        motiv: MotivRaportare.spam,
        data: DateTime(2026, 12, zi),
        stare: stare ?? StareRaportare.inAsteptare,
        dataDecizie: stare == null ? null : DateTime(2026, 12, 20 + zi),
      );
      final ordine = ordoneazaRaportari([
        r('noua', 5),
        r('rezolvata-veche', 1, stare: StareRaportare.respinsa),
        r('veche', 2),
        r('rezolvata-noua', 3, stare: StareRaportare.acceptata),
      ]).map((x) => x.id);
      expect(ordine, ['veche', 'noua', 'rezolvata-noua', 'rezolvata-veche']);
    });

    test('peste 48 de ore și nerezolvată = restantă', () {
      final r = Raportare(
        id: '1',
        tip: TipContinut.problema,
        idContinut: 'p',
        idUtilizator: 'u',
        motiv: MotivRaportare.spam,
        data: DateTime(2026, 12, 1, 10),
      );
      expect(r.restanta(DateTime(2026, 12, 3, 9)), isFalse);
      expect(r.restanta(DateTime(2026, 12, 3, 11)), isTrue);
      expect(
        r
            .copyWith(stare: StareRaportare.respinsa)
            .restanta(DateTime(2026, 12, 9)),
        isFalse,
      );
    });

    test('motivul deciziei e obligatoriu', () {
      expect(MotivDecizie.valideaza(''), 'Scrie motivul deciziei.');
      expect(MotivDecizie.valideaza('ok'), isNotNull);
      expect(MotivDecizie.valideaza('Spam evident.'), isNull);
    });
  });

  group('erori de administrare în română', () {
    String mesaj(Object e) => mesajPentruEroareAdministrare(e).mesaj;
    PostgrestException pg(String code, [String m = 'x']) =>
        PostgrestException(message: m, code: code);

    test('utilizatorul obișnuit refuzat de funcții (42501)', () {
      expect(
        mesaj(pg('42501', 'Doar administratorul poate face această acțiune.')),
        MesajeAdministrare.faraDrept,
      );
    });

    test('mesajele funcțiilor, fără internet, server nepregătit', () {
      expect(
        mesaj(pg('P0001', 'Raportarea a fost deja rezolvată.')),
        'Raportarea a fost deja rezolvată.',
      );
      expect(
        mesaj(const SocketException('Failed host lookup')),
        MesajeAdministrare.faraInternet,
      );
      expect(mesaj(pg('PGRST202')), MesajeAdministrare.serverNepregatit);
      expect(mesaj(pg('42883')), MesajeAdministrare.serverNepregatit);
      expect(mesaj(pg('XX000')), MesajeAdministrare.server);
    });
  });

  test('căutarea administratorului vede toate stările', () {
    ProblemaAdmin p(String titlu, StareProblema s, {bool stearsa = false}) =>
        ProblemaAdmin(
          Problema(
            id: titlu,
            titlu: titlu,
            descriere: 'O descriere suficient de lungă.',
            idCategorie: 'electricitate',
            urgenta: NivelUrgenta.mediu,
            stare: s,
            idAutor: 'u',
          ),
          stearsaDeAutor: stearsa,
        );
    final toate = [
      p('Priza scânteiază', StareProblema.ascunsa),
      p('Priza nu merge', StareProblema.publicata),
      p('Priza arsă', StareProblema.publicata, stearsa: true),
      p('Robinet', StareProblema.eliminata),
    ];
    expect(cautaAdmin(toate, text: 'priza'), hasLength(3));
    expect(
      cautaAdmin(toate, filtru: FiltruContinut.ascunse).single.problema.titlu,
      'Priza scânteiază',
    );
    expect(
      cautaAdmin(
        toate,
        filtru: FiltruContinut.sterseDeAutor,
      ).single.problema.titlu,
      'Priza arsă',
    );
    expect(cautaAdmin(toate, filtru: FiltruContinut.vizibile), hasLength(1));
    expect(toate[0].sePoateRestaura, isTrue);
    expect(toate[1].sePoateRestaura, isFalse);
    expect(toate[2].sePoateRestaura, isTrue);
  });

  // ---- Interfața ----

  Finder titlu(String t) =>
      find.descendant(of: find.byType(AntetAdmin), matching: find.text(t));

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();
  }

  /// Pornește aplicația ca Elena; [administrator] = rolul din „baza de date”.
  /// Administratorul pornește pe Panou; cu [laRaportari] (implicit) testul
  /// trece direct la fila Raportări.
  Future<AuthService> porneste(
    WidgetTester tester, {
    bool administrator = false,
    bool laRaportari = true,
    Future<void> Function()? pregateste,
  }) async {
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
      if (administrator) {
        await AuthFals.seteazaRol(
          'elena@exemplu.md',
          RolUtilizator.administrator,
        );
        await auth.logout();
        await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
      }
      await pregateste?.call();
    });
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    if (administrator && laRaportari) {
      await tester.tap(find.text('Raportări').last);
      await asteapta(tester);
    }
    return auth;
  }

  Problema problema({String titlu = 'Robinetul picură'}) => Problema(
    id: '',
    titlu: titlu,
    descriere: 'Picură toată noaptea, chiar și strâns tare.',
    idCategorie: 'instalatii_sanitare',
    urgenta: NivelUrgenta.ridicat,
    stare: StareProblema.publicata,
    idAutor: 'ion@exemplu.md',
    dataPublicarii: DateTime(2026, 12, 1),
  );

  /// Scrie raportările direct, cu datele dorite (ex. de acum 3 zile).
  Future<void> scrieRaportari(List<Raportare> r) async =>
      (await SharedPreferences.getInstance()).setString(
        'raportari',
        jsonEncode(r.map((x) => x.toJson()).toList()),
      );

  testWidgets('Panou: cardul raportărilor deschide fila Raportări', (
    tester,
  ) async {
    await porneste(
      tester,
      administrator: true,
      laRaportari: false,
      pregateste: () async {
        final p = await ProblemeRepositoryLocal().adauga(problema());
        await ProblemeRepositoryLocal().raporteaza(
          tip: TipContinut.problema,
          idContinut: p.id,
          idUtilizator: 'ana@exemplu.md',
          motiv: MotivRaportare.spam,
        );
      },
    );
    expect(titlu('Panou'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('panou_nerezolvate'))).data,
      '1',
    );
    await tester.tap(find.byKey(const Key('card_raportari')));
    await asteapta(tester);
    expect(titlu('Raportări'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('numar_nerezolvate'))).data,
      '1',
    );
  });

  testWidgets('administratorul are doar cele 5 pagini ale lui', (tester) async {
    await porneste(tester, administrator: true, laRaportari: false);
    expect(find.byType(AdminNavigation), findsOneWidget);
    // Pagina principală: Panou.
    expect(titlu('Panou'), findsOneWidget);
    // Nimic din interfața utilizatorului.
    expect(find.byTooltip('Problemă nouă'), findsNothing);
    for (final t in ['Acasă', 'Salvate', 'Căutare']) {
      expect(find.text(t, skipOffstage: false), findsNothing);
    }
    expect(find.byKey(const Key('puncte'), skipOffstage: false), findsNothing);
    expect(find.text('Recompense', skipOffstage: false), findsNothing);

    for (final titlu in [
      'Raportări',
      'Conținut',
      'Gestionare',
      'Profil',
      'Panou',
    ]) {
      await tester.tap(find.text(titlu).last);
      await asteapta(tester);
      expect(
        find.descendant(
          of: find.byType(AntetAdmin),
          matching: find.text(titlu),
        ),
        findsOneWidget,
      );
    }

    await tester.tap(find.text('Profil').last);
    await asteapta(tester);
    expect(find.text('Elena Rusu'), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('Bronze', skipOffstage: false), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('iesire_admin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('iesire_admin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirma_iesire_admin')));
    await asteapta(tester);
    expect(find.byType(AdminNavigation), findsNothing);
  });

  testWidgets('utilizatorul obișnuit nu vede nimic din administrare', (
    tester,
  ) async {
    await porneste(tester);
    expect(find.byType(AdminNavigation), findsNothing);
    expect(find.byTooltip('Problemă nouă'), findsOneWidget);
    for (final t in ['Raportări', 'Conținut', 'Gestionare', 'Administrare']) {
      expect(find.text(t, skipOffstage: false), findsNothing);
    }
  });

  testWidgets('rolul neconfirmat: nicio interfață până la „Reîncearcă”', (
    tester,
  ) async {
    await porneste(
      tester,
      administrator: true,
      pregateste: () async {
        AuthFals.profilIndisponibil = true;
      },
    );
    // Sesiunea e deja în AuthService; o reluăm ca la o pornire nouă.
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(auth.init);
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    expect(find.text('Nu am putut verifica tipul contului.'), findsOneWidget);
    expect(find.byType(AdminNavigation), findsNothing);
    expect(find.byTooltip('Problemă nouă'), findsNothing);

    AuthFals.profilIndisponibil = false;
    await tester.tap(find.byKey(const Key('reincearca_rol')));
    await asteapta(tester);
    expect(find.byType(AdminNavigation), findsOneWidget);
  });

  testWidgets(
    'Raportări: de la cea mai veche, peste 48 h evidențiate, decizia cu motiv',
    (tester) async {
      late Problema p;
      final acum = DateTime.now();
      await porneste(
        tester,
        administrator: true,
        pregateste: () async {
          p = await ProblemeRepositoryLocal().adauga(problema());
          Raportare r(String id, String cine, Duration vechime, String? t) =>
              Raportare(
                id: id,
                tip: TipContinut.problema,
                idContinut: p.id,
                idUtilizator: cine,
                motiv: MotivRaportare.periculos,
                text: t,
                data: acum.subtract(vechime),
              );
          await scrieRaportari([
            r('r-noua', 'ana@x.md', const Duration(hours: 2), 'Recentă.'),
            r('r-veche', 'ion@x.md', const Duration(days: 3), 'Veche.'),
          ]);
        },
      );

      expect(
        tester.widget<Text>(find.byKey(const Key('numar_nerezolvate'))).data,
        '2',
      );
      expect(find.text('1 așteaptă de peste 48 de ore'), findsOneWidget);
      expect(find.byKey(const ValueKey('restanta-r-veche')), findsOneWidget);
      expect(find.byKey(const ValueKey('restanta-r-noua')), findsNothing);
      // Cea mai veche e prima.
      final yVeche = tester.getTopLeft(find.text('Veche.')).dy;
      final yNoua = tester.getTopLeft(find.text('Recentă.')).dy;
      expect(yVeche, lessThan(yNoua));

      await tester.tap(find.text('Veche.'));
      await asteapta(tester);
      expect(titlu('Conținut raportat'), findsOneWidget);
      expect(find.byKey(const Key('evidentiat')), findsOneWidget);
      // Doar citire: fără acțiunile utilizatorului.
      expect(find.text('Evaluează:'), findsNothing);
      expect(find.textContaining('Propune'), findsNothing);
      expect(find.byKey(const Key('comentariu')), findsNothing);

      // Fără motiv, decizia nu pleacă.
      await tester.tap(find.byKey(const Key('ascunde')));
      await asteapta(tester);
      expect(find.text('Scrie motivul deciziei.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('motiv_decizie')),
        'Instrucțiuni periculoase.',
      );
      await tester.tap(find.byKey(const Key('ascunde')));
      await asteapta(tester);
      // Ascunderea cere confirmare; „Anulează” nu schimbă nimic.
      expect(find.text('Ascunzi conținutul?'), findsOneWidget);
      await tester.tap(find.text('Anulează'));
      await asteapta(tester);
      expect(
        (await tester.runAsync(() => ProblemeRepositoryLocal().raportari()))!
            .every((r) => r.decizie == null),
        isTrue,
      );
      await tester.tap(find.byKey(const Key('ascunde')));
      await asteapta(tester);
      await tester.tap(find.byKey(const Key('confirma_admin')));
      await asteapta(tester);
      expect(find.text('Conținutul a fost ascuns.'), findsOneWidget);

      // Ambele raportări ale problemei sunt rezolvate.
      expect(
        tester.widget<Text>(find.byKey(const Key('numar_nerezolvate'))).data,
        '0',
      );
      final dupa = (await tester.runAsync(
        () => ProblemeRepositoryLocal().raportari(),
      ))!;
      expect(dupa.every((r) => r.decizie == DecizieModerare.ascunsa), isTrue);
      final stare = (await tester.runAsync(
        () => ProblemeRepositoryLocal().toate(),
      ))!.single.stare;
      expect(stare, StareProblema.ascunsa);

      // Jurnalul din „Gestionare”.
      await tester.tap(find.text('Gestionare').last);
      await asteapta(tester);
      expect(find.byKey(const Key('sectiune_categorii')), findsOneWidget);
      await tester.tap(find.textContaining('Jurnal ·'));
      await asteapta(tester);
      expect(find.text('Conținut ascuns'), findsOneWidget);
      expect(find.textContaining('Instrucțiuni periculoase.'), findsOneWidget);
    },
  );

  testWidgets('comentariul raportat: evidențiat și eliminat', (tester) async {
    late String idComentariu;
    await porneste(
      tester,
      administrator: true,
      pregateste: () async {
        final p = await ProblemeRepositoryLocal().adauga(problema());
        final solutii = SolutiiRepositoryLocal();
        final s = await solutii.adaugaSolutie(
          idProblema: p.id,
          idAutor: 'ion@exemplu.md',
          text: 'Strânge garnitura cu o cheie.',
        );
        idComentariu = (await solutii.adaugaComentariu(
          idSolutie: s.id,
          idAutor: 'ana@exemplu.md',
          text: 'Comentariu jignitor.',
        )).id;
        await ProblemeRepositoryLocal().raporteaza(
          tip: TipContinut.comentariu,
          idContinut: idComentariu,
          idUtilizator: 'ion@exemplu.md',
          motiv: MotivRaportare.ofensator,
        );
      },
    );
    await tester.tap(find.text('Comentariu'));
    await asteapta(tester);
    expect(find.text('Comentariu jignitor.'), findsOneWidget);
    expect(find.text('Strânge garnitura cu o cheie.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('motiv_decizie')),
      'Limbaj ofensator.',
    );
    await tester.tap(find.byKey(const Key('elimina')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Elimină').last);
    await asteapta(tester);
    expect(find.text('Conținutul a fost eliminat.'), findsOneWidget);
    final c = (await tester.runAsync(
      () => SolutiiRepositoryLocal().comentariuDupaId(idComentariu),
    ))!;
    expect(c.sters, isTrue);
  });

  testWidgets('Conținut: găsește problema ascunsă și o restaurează', (
    tester,
  ) async {
    await porneste(
      tester,
      administrator: true,
      pregateste: () async {
        final repo = ProblemeRepositoryLocal();
        final p = await repo.adauga(problema(titlu: 'Priza scânteiază'));
        await repo.modifica(p.copyWith(stare: StareProblema.ascunsa));
        await repo.adauga(problema(titlu: 'Ușa scârțâie'));
      },
    );
    await tester.tap(find.text('Conținut').last);
    await asteapta(tester);
    await tester.enterText(find.byKey(const Key('cautare_admin')), 'priza');
    await tester.pumpAndSettle();
    expect(find.text('Priza scânteiază'), findsOneWidget);
    expect(find.text('Ușa scârțâie'), findsNothing);
    expect(find.text('Ascunsă'), findsOneWidget);

    await tester.tap(find.text('Priza scânteiază'));
    await asteapta(tester);
    await tester.enterText(
      find.byKey(const Key('motiv_decizie')),
      'Raportare greșită.',
    );
    await tester.tap(find.byKey(const Key('restaureaza')));
    await asteapta(tester);
    expect(find.text('Restaurezi problema?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirma_admin')));
    await asteapta(tester);
    expect(find.text('Problema a fost restaurată.'), findsOneWidget);
    expect(find.text('Publicată'), findsOneWidget);
    final p = (await tester.runAsync(() => ProblemeRepositoryLocal().toate()))!
        .firstWhere((x) => x.titlu == 'Priza scânteiază');
    expect(p.stare, StareProblema.publicata);
  });

  testWidgets('fără internet: mesaj în română, fără blocare', (tester) async {
    await porneste(tester, administrator: true);
    await tester.pumpWidget(
      AuthScope(
        auth: AuthService(backend: AuthFals()),
        child: MaterialApp(
          home: AdminNavigation(repo: _AdministrareFaraInternet()),
        ),
      ),
    );
    await asteapta(tester);
    // Panoul (prima filă), apoi Raportări: același mesaj, cu „Reîncearcă”.
    expect(find.text(MesajeAdministrare.faraInternet), findsOneWidget);
    expect(find.byKey(const Key('reincearca_admin')), findsOneWidget);
    await tester.tap(find.text('Raportări').last);
    await asteapta(tester);
    expect(find.text(MesajeAdministrare.faraInternet), findsOneWidget);
    expect(find.text('Trage în jos ca să reîncerci.'), findsOneWidget);
    expect(find.byKey(const Key('reincearca_admin')), findsOneWidget);
  });
}

/// Orice cerere eșuează ca fără internet.
class _AdministrareFaraInternet extends AdministrareRepositoryLocal {
  static Never _fara() => throw mesajPentruEroareAdministrare(
    const SocketException('Network is unreachable'),
  );

  @override
  Future<List<Raportare>> raportari() async => _fara();
  @override
  Future<List<ProblemaAdmin>> toateProblemele() async => _fara();
  @override
  Future<List<IntrareJurnal>> jurnal() async => _fara();
  @override
  Future<StatisticiAdmin> statistici() async => _fara();
}
