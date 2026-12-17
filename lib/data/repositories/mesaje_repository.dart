import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:asistenta_casnica/core/utils/id_nou.dart';
import 'package:asistenta_casnica/data/models/mesaj.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/mesaje_repository_supabase.dart';
import 'package:asistenta_casnica/data/servicii/supabase_conexiune.dart';

/// Mesajele de sistem ale utilizatorului conectat (notificări în aplicație
/// după deciziile administratorului). Mesajele le creează doar deciziile de
/// moderare; aici doar se citesc și se marchează ca citite.
abstract class MesajeRepository {
  factory MesajeRepository() => supabaseInitializat
      ? MesajeRepositorySupabase()
      : MesajeRepositoryLocal();

  /// Mesajele lui [idUtilizator], de la cel mai nou.
  Future<List<Mesaj>> mesaje(String idUtilizator);

  /// Câte mesaje necitite are [idUtilizator].
  Future<int> necitite(String idUtilizator);

  /// Marchează ca citite mesajele [ids] ale lui [idUtilizator].
  Future<void> marcheazaCitite(String idUtilizator, Iterable<String> ids);
}

/// Varianta locală (fără Supabase, și în teste): mesajele în
/// SharedPreferences. Le scrie [AdministrareRepositoryLocal], la fel cum în
/// baza de date le scriu funcțiile de moderare.
class MesajeRepositoryLocal implements MesajeRepository {
  static const _kMesaje = 'mesaje_sistem';

  static Future<List<Map<String, dynamic>>> _randuri() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kMesaje);
    return [
      for (final r in jsonDecode(raw ?? '[]') as List)
        Map<String, dynamic>.from(r as Map),
    ];
  }

  static Future<void> _salveaza(List<Map<String, dynamic>> randuri) async =>
      (await SharedPreferences.getInstance()).setString(
        _kMesaje,
        jsonEncode(randuri),
      );

  /// Adaugă un mesaj (doar pentru varianta locală a deciziilor de
  /// moderare). Motivul se păstrează doar la mesajele pentru autor.
  static Future<void> adauga({
    required String idDestinatar,
    required TipMesaj tip,
    required TipContinut tipContinut,
    required String titluProblema,
    String? motiv,
    String? idProblema,
    String? idSolutie,
    String? idComentariu,
    DateTime? la,
  }) async {
    final randuri = await _randuri();
    randuri.add(
      Mesaj(
        id: idNou(),
        tip: tip,
        tipContinut: tipContinut,
        titluProblema: titluProblema,
        idProblema: idProblema,
        idSolutie: tip.cuSolutie ? idSolutie : null,
        idComentariu: tip.cuComentariu ? idComentariu : null,
        motiv: tip.pentruAutor ? motiv : null,
        creatLa: la ?? DateTime.now(),
      ).inRand(idDestinatar),
    );
    await _salveaza(randuri);
  }

  @override
  Future<List<Mesaj>> mesaje(String idUtilizator) async {
    final lista = [
      for (final r in await _randuri())
        if (r['id_destinatar'] == idUtilizator) ?Mesaj.dinRand(r),
    ]..sort((a, b) => b.creatLa.compareTo(a.creatLa));
    return lista;
  }

  @override
  Future<int> necitite(String idUtilizator) async =>
      (await mesaje(idUtilizator)).where((m) => m.necitit).length;

  @override
  Future<void> marcheazaCitite(
    String idUtilizator,
    Iterable<String> ids,
  ) async {
    final deMarcat = ids.toSet();
    final acum = DateTime.now().toUtc().toIso8601String();
    final randuri = await _randuri();
    for (final r in randuri) {
      if (r['id_destinatar'] == idUtilizator &&
          deMarcat.contains('${r['id']}') &&
          r['citit_la'] == null) {
        r['citit_la'] = acum;
      }
    }
    await _salveaza(randuri);
  }
}
