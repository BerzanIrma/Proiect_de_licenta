import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/problema.dart';

class ProblemaNegasitaException implements Exception {
  final String id;
  const ProblemaNegasitaException(this.id);
  @override
  String toString() => 'Problema cu id-ul $id nu există.';
}

/// Păstrează problemele local (pe dispozitiv), în SharedPreferences, ca JSON.
/// Ecranele folosesc doar metodele de mai jos: adauga, toate, modifica, sterge.
/// Când trecem la Supabase, înlocuim doar această clasă, cu aceleași metode.
class ProblemeRepository {
  static const _kProbleme = 'probleme';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Problema>> _citeste() async {
    final raw = (await _prefs).getString(_kProbleme);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Problema.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _scrie(List<Problema> probleme) async {
    await (await _prefs)
        .setString(_kProbleme, jsonEncode(probleme.map((p) => p.toJson()).toList()));
  }

  static String _idNou() {
    final r = Random.secure();
    final aleator = List<int>.generate(8, (_) => r.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${DateTime.now().microsecondsSinceEpoch}-$aleator';
  }

  /// Salvează o problemă nouă. Id-ul primit este ignorat: repository-ul
  /// generează unul nou și întoarce problema așa cum a fost salvată.
  Future<Problema> adauga(Problema problema) async {
    final probleme = await _citeste();
    final noua = problema.copyWith(id: _idNou());
    probleme.add(noua);
    await _scrie(probleme);
    return noua;
  }

  /// Toate problemele salvate, în ordinea în care au fost adăugate.
  Future<List<Problema>> toate() => _citeste();

  /// Înlocuiește problema cu același id. Aruncă [ProblemaNegasitaException]
  /// dacă nu există.
  Future<void> modifica(Problema problema) async {
    final probleme = await _citeste();
    final i = probleme.indexWhere((p) => p.id == problema.id);
    if (i == -1) throw ProblemaNegasitaException(problema.id);
    probleme[i] = problema;
    await _scrie(probleme);
  }

  /// Șterge problema cu id-ul dat. Aruncă [ProblemaNegasitaException]
  /// dacă nu există.
  Future<void> sterge(String id) async {
    final probleme = await _citeste();
    final inainte = probleme.length;
    probleme.removeWhere((p) => p.id == id);
    if (probleme.length == inainte) throw ProblemaNegasitaException(id);
    await _scrie(probleme);
  }
}
