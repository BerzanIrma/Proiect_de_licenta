import 'dart:async';
import 'dart:io';

import 'package:asistenta_casnica/core/config/puncte.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/recompensa.dart';
import 'package:asistenta_casnica/data/repositories/recompense_repository.dart';
import 'package:asistenta_casnica/data/repositories/salvari_repository.dart';
import 'package:asistenta_casnica/data/repositories/salvari_repository_supabase.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository_supabase.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/profil/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../helpers/auth_fals.dart';

/// Punctele și regulile vin „de pe server”; recompensele lipsesc.
class RecompenseServerFals implements RecompenseRepository {
  final int puncteServer;
  final ReguliPuncte reguli;
  final Object? eroare;
  RecompenseServerFals(this.puncteServer, this.reguli, {this.eroare});

  @override
  Future<List<Recompensa>> alUtilizatorului(String idUtilizator) async {
    if (eroare case final e?) throw e;
    return const [];
  }

  @override
  Future<int> puncte(String idUtilizator) async => puncteServer;

  @override
  Future<ReguliPuncte> reguliPuncte() async => reguli;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('fără Supabase conectat se folosește varianta locală', () {
    expect(SalvariRepository(), isA<SalvariRepositoryLocal>());
  });

  test('salvările, de la cea mai recentă', () {
    expect(
      problemeSalvateDinRanduri([
        {'id_problema': 1, 'data_salvare': '2026-12-01T10:00:00+00:00'},
        {'id_problema': 3, 'data_salvare': '2026-12-03T10:00:00+00:00'},
        {'id_problema': 2, 'data_salvare': '2026-12-02T10:00:00+00:00'},
      ]),
      ['3', '2', '1'],
    );
  });

  group('erori în română', () {
    String mesaj(Object e) => traduceEroareaSalvari(e).mesaj;
    PostgrestException pg(String code) =>
        PostgrestException(message: 'x', code: code);

    test('fără internet', () {
      expect(
        mesaj(const SocketException('Failed host lookup')),
        MesajeSalvari.faraInternet,
      );
      expect(mesaj(TimeoutException('lent')), MesajeSalvari.faraInternet);
    });

    test('problemă ascunsă, ștearsă sau lipsă de drepturi', () {
      expect(mesaj(pg('42501')), MesajeSalvari.faraDrept);
      expect(mesaj(pg('23503')), MesajeSalvari.problemaLipsa);
      expect(mesaj(pg('PGRST303')), MesajeSalvari.sesiuneExpirata);
      expect(mesaj(pg('42P01')), MesajeSalvari.serverNepregatit);
      expect(mesaj(pg('XX000')), MesajeSalvari.server);
    });

    test('mesajul pentru ecrane', () {
      expect(
        mesajSalvari(const SalvariException('Mesaj.'), 'implicit'),
        'Mesaj.',
      );
      expect(mesajSalvari(StateError('?'), 'implicit'), 'implicit');
    });
  });

  group('puncte și niveluri', () {
    test('pragurile din aplicație sunt cele din nivel_reputatie', () {
      final schema = File('supabase/schema.sql').readAsStringSync();
      final m = RegExp(
        r"p >= (\d+) then 'Gold' when p >= (\d+) then 'Silver' else 'Bronze'",
      ).firstMatch(schema);
      expect(m, isNotNull, reason: 'nivel_reputatie nu a fost găsită');
      expect(Nivel.gold.prag, int.parse(m!.group(1)!));
      expect(Nivel.silver.prag, int.parse(m.group(2)!));
      expect(nivelPentru(499), Nivel.bronze);
      expect(nivelPentru(500), Nivel.silver);
      expect(nivelPentru(1499), Nivel.silver);
      expect(nivelPentru(1500), Nivel.gold);
    });

    test('regulile din „reguli_puncte”; tipul lipsă rămâne implicit', () {
      final r = ReguliPuncte.dinRanduri([
        {'tip': 'solutie_utila', 'puncte': 12},
      ]);
      expect(r.solutieUtila, 12);
      expect(r.problemaRezolvata, puncteProblemaRezolvata);
    });
  });

  Future<void> deschideProfil(
    WidgetTester tester,
    RecompenseRepository recompense,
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
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          theme: buildTheme(),
          home: ProfileScreen(recompense: recompense),
        ),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('profilul: punctele de pe server, nivelul și regulile', (
    tester,
  ) async {
    await deschideProfil(
      tester,
      RecompenseServerFals(
        520,
        const ReguliPuncte(solutieUtila: 7, problemaRezolvata: 3),
      ),
    );
    expect(tester.widget<Text>(find.byKey(const Key('puncte'))).data, '520');
    expect(find.text('Silver'), findsWidgets);
    expect(find.textContaining('Primești 7 puncte'), findsOneWidget);
    expect(find.textContaining('și 3 puncte'), findsOneWidget);
  });

  testWidgets('profilul fără internet: mesaj în română', (tester) async {
    await deschideProfil(
      tester,
      RecompenseServerFals(
        0,
        ReguliPuncte.implicite,
        eroare: const SolutiiException(MesajeSolutii.faraInternet),
      ),
    );
    expect(
      find.text('${MesajeSolutii.faraInternet} Trage în jos ca să reîncerci.'),
      findsOneWidget,
    );
  });
}
