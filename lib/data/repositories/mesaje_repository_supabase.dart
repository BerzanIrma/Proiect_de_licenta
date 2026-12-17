import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/data/models/mesaj.dart';
import 'package:asistenta_casnica/data/repositories/mesaje_repository.dart';

/// Cât așteptăm un răspuns de la server.
const limitaMesaje = Duration(seconds: 15);

/// Câte mesaje se arată (cele mai noi); cele vechi le poate curăța
/// funcția curata_mesaje.
const maxMesaje = 100;

/// Mesajele din tabelul „mesaje”. RLS lasă utilizatorul să-și vadă doar
/// mesajele lui și să schimbe doar data citirii (pe care o pune serverul).
class MesajeRepositorySupabase implements MesajeRepository {
  final sb.SupabaseClient? _clientDat;
  MesajeRepositorySupabase({sb.SupabaseClient? client}) : _clientDat = client;

  sb.SupabaseClient get _client => _clientDat ?? sb.Supabase.instance.client;

  /// Coloanele citite de [Mesaj.dinRand]. Toate trebuie să existe în baza
  /// de date (mesaje_sistem.sql, mesaje_notificari.sql,
  /// mesaje_destinatie.sql), altfel citirea eșuează.
  static const coloane =
      'id, tip, tip_continut, titlu_problema, id_problema, id_solutie, '
      'id_comentariu, nume_autor, stele, puncte, total_puncte, nivel, '
      'motiv, creat_la, citit_la';

  @override
  Future<List<Mesaj>> mesaje(String idUtilizator) async {
    final randuri = await _client
        .from('mesaje')
        .select(coloane)
        .eq('id_destinatar', idUtilizator)
        .order('creat_la', ascending: false)
        .limit(maxMesaje)
        .timeout(limitaMesaje);
    return [for (final r in randuri) ?Mesaj.dinRand(r)];
  }

  @override
  Future<int> necitite(String idUtilizator) async {
    final r = await _client
        .from('mesaje')
        .select('id')
        .eq('id_destinatar', idUtilizator)
        .isFilter('citit_la', null)
        .count(sb.CountOption.exact)
        .timeout(limitaMesaje);
    return r.count;
  }

  @override
  Future<void> marcheazaCitite(
    String idUtilizator,
    Iterable<String> ids,
  ) async {
    final numere = [for (final id in ids) ?int.tryParse(id)];
    if (numere.isEmpty) return;
    // Data trimisă e înlocuită de server cu ora lui (trigger-ul
    // mesaje_data_citirii).
    await _client
        .from('mesaje')
        .update({'citit_la': DateTime.now().toUtc().toIso8601String()})
        .eq('id_destinatar', idUtilizator)
        .inFilter('id', numere)
        .isFilter('citit_la', null)
        .timeout(limitaMesaje);
  }
}
