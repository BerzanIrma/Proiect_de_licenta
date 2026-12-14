import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:asistenta_casnica/core/config/puncte.dart';
import 'package:asistenta_casnica/data/models/recompensa.dart';
import 'package:asistenta_casnica/core/utils/id_nou.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository_supabase.dart';
import 'package:asistenta_casnica/data/servicii/supabase_conexiune.dart';

/// Recompensele (punctele) unui utilizator, doar pentru citire.
///
/// `RecompenseRepository()` alege varianta: [RecompenseRepositorySupabase]
/// când Supabase e conectat (punctele le acordă trigger-ele din schema.sql),
/// altfel [RecompenseRepositoryLocal] (și în teste).
abstract class RecompenseRepository {
  factory RecompenseRepository() => supabaseInitializat
      ? RecompenseRepositorySupabase()
      : RecompenseRepositoryLocal();

  /// Recompensele unui utilizator, de la cea mai nouă.
  Future<List<Recompensa>> alUtilizatorului(String idUtilizator);

  /// Punctele unui utilizator (pe server: `profiluri.puncte`).
  Future<int> puncte(String idUtilizator);

  /// Câte puncte aduce fiecare tip de recompensă.
  Future<ReguliPuncte> reguliPuncte();
}

/// Câte puncte aduce fiecare tip de recompensă (tabelul „reguli_puncte”).
class ReguliPuncte {
  final int solutieUtila;
  final int problemaRezolvata;
  const ReguliPuncte({
    required this.solutieUtila,
    required this.problemaRezolvata,
  });

  /// Valorile din aplicație, aceleași ca în datele inițiale din schema.sql.
  static const implicite = ReguliPuncte(
    solutieUtila: puncteEvaluareBuna,
    problemaRezolvata: puncteProblemaRezolvata,
  );

  /// Din rândurile „reguli_puncte” (`tip, puncte`); un tip lipsă păstrează
  /// valoarea implicită.
  factory ReguliPuncte.dinRanduri(List<Map<String, dynamic>> randuri) {
    int? valoare(String tip) =>
        (randuri.where((r) => r['tip'] == tip).firstOrNull?['puncte'] as num?)
            ?.toInt();
    return ReguliPuncte(
      solutieUtila: valoare('solutie_utila') ?? implicite.solutieUtila,
      problemaRezolvata:
          valoare('problema_rezolvata') ?? implicite.problemaRezolvata,
    );
  }
}

/// Păstrează recompensele local, în SharedPreferences. Regulile „o singură
/// dată” sunt aici, ca să nu depindă de ecranul din care vine acțiunea.
class RecompenseRepositoryLocal implements RecompenseRepository {
  static const _kRecompense = 'recompense';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Recompensa>> _toate() async {
    final raw = (await _prefs).getString(_kRecompense);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Recompensa.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Recompensa> _adauga(List<Recompensa> toate, Recompensa r) async {
    await (await _prefs).setString(
      _kRecompense,
      jsonEncode([...toate, r].map((x) => x.toJson()).toList()),
    );
    return r;
  }

  @override
  Future<List<Recompensa>> alUtilizatorului(String idUtilizator) async =>
      (await _toate()).where((r) => r.idUtilizator == idUtilizator).toList()
        ..sort((a, b) => b.data.compareTo(a.data));

  @override
  Future<ReguliPuncte> reguliPuncte() async => ReguliPuncte.implicite;

  @override
  Future<int> puncte(String idUtilizator) async =>
      (await alUtilizatorului(idUtilizator))
          .fold<int>(0, (s, r) => s + r.puncte);

  /// +[puncteEvaluareBuna] pentru [autorSolutiei], dacă [nota] e cel puțin
  /// [notaMinimaPentruPuncte] și evaluatorul nu a mai adus puncte acestei
  /// soluții. Întoarce recompensa sau null dacă nu s-a acordat.
  Future<Recompensa?> pentruEvaluare({
    required String autorSolutiei,
    required String idSolutie,
    required String idProblema,
    required String idEvaluator,
    required int nota,
  }) async {
    if (nota < notaMinimaPentruPuncte) return null;
    final toate = await _toate();
    final dejaDat = toate.any(
      (r) =>
          r.tip == TipRecompensa.evaluareBuna &&
          r.idSolutie == idSolutie &&
          r.idEvaluator == idEvaluator,
    );
    if (dejaDat) return null;
    return _adauga(
      toate,
      Recompensa(
        id: idNou(),
        tip: TipRecompensa.evaluareBuna,
        idUtilizator: autorSolutiei,
        puncte: puncteEvaluareBuna,
        data: DateTime.now(),
        idProblema: idProblema,
        idSolutie: idSolutie,
        idEvaluator: idEvaluator,
        nota: nota,
      ),
    );
  }

  /// +[puncteProblemaRezolvata] pentru autorul problemei, o singură dată pe
  /// problemă. Întoarce recompensa sau null dacă fusese deja acordată.
  Future<Recompensa?> pentruProblemaRezolvata({
    required String autorProblemei,
    required String idProblema,
  }) async {
    final toate = await _toate();
    if (toate.any(
      (r) =>
          r.tip == TipRecompensa.problemaRezolvata &&
          r.idProblema == idProblema,
    )) {
      return null;
    }
    return _adauga(
      toate,
      Recompensa(
        id: idNou(),
        tip: TipRecompensa.problemaRezolvata,
        idUtilizator: autorProblemei,
        puncte: puncteProblemaRezolvata,
        data: DateTime.now(),
        idProblema: idProblema,
      ),
    );
  }
}
