import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/solutie.dart';

/// Citește soluțiile salvate local (pe dispozitiv), în SharedPreferences.
/// Deocamdată doar numără soluțiile; adăugarea vine într-un pas următor.
/// Când trecem la Supabase, înlocuim doar această clasă, cu aceleași metode.
class SolutiiRepository {
  static const _kSolutii = 'solutii';

  /// Numărul de soluții pentru fiecare problemă: id problemă -> număr.
  /// Problemele fără soluții lipsesc din rezultat.
  Future<Map<String, int>> numarPeProbleme() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kSolutii);
    if (raw == null) return {};
    final numar = <String, int>{};
    for (final e in jsonDecode(raw) as List) {
      final s = Solutie.fromJson(Map<String, dynamic>.from(e as Map));
      numar[s.idProblema] = (numar[s.idProblema] ?? 0) + 1;
    }
    return numar;
  }
}
