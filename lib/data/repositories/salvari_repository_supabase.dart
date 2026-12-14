import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/data/repositories/salvari_repository.dart';

/// Mesajele de eroare pentru salvări.
abstract final class MesajeSalvari {
  static const faraInternet =
      'Nu există conexiune la internet. Verifică rețeaua și încearcă din nou.';
  static const neautentificat =
      'Trebuie să fii autentificat ca să salvezi probleme. Conectează-te din nou.';
  static const sesiuneExpirata =
      'Sesiunea a expirat. Deconectează-te și autentifică-te din nou.';
  static const faraDrept =
      'Nu poți salva această problemă. Poate a fost ascunsă sau ștearsă.';
  static const problemaLipsa = 'Problema nu mai există.';
  static const serverNepregatit =
      'Baza de date nu este pregătită pentru salvări. Încearcă mai târziu.';
  static const server =
      'Serverul nu a putut procesa cererea. Încearcă din nou.';
  static const necunoscuta = 'A apărut o eroare. Încearcă din nou.';
}

/// Cât așteptăm un răspuns de la server.
const limitaSalvari = Duration(seconds: 15);

/// Id-urile problemelor din rândurile „salvari” (`id_problema, data_salvare`),
/// de la cea salvată cel mai recent.
List<String> problemeSalvateDinRanduri(List<Map<String, dynamic>> randuri) {
  final l = List.of(randuri)
    ..sort(
      (a, b) =>
          (b['data_salvare'] as String).compareTo(a['data_salvare'] as String),
    );
  return [for (final r in l) '${r['id_problema']}'];
}

/// Traduce o eroare de la Supabase sau de rețea într-o [SalvariException].
SalvariException traduceEroareaSalvari(Object e) {
  if (e is SalvariException) return e;
  if (e is SocketException ||
      e is TimeoutException ||
      e.toString().contains('ClientException') ||
      e.toString().contains('Failed host lookup')) {
    return const SalvariException(MesajeSalvari.faraInternet);
  }
  if (e is sb.PostgrestException) {
    final mesaj = switch (e.code) {
      // RLS: problema nu e vizibilă (salveaza_doar_vizibile) sau lipsesc
      // drepturile pe tabel.
      '42501' => MesajeSalvari.faraDrept,
      '23503' => MesajeSalvari.problemaLipsa,
      'PGRST301' || 'PGRST303' => MesajeSalvari.sesiuneExpirata,
      '42P01' || 'PGRST205' || '42703' => MesajeSalvari.serverNepregatit,
      _ => null,
    };
    if (mesaj != null) return SalvariException(mesaj);
    debugPrint('Eroare Supabase netradusă (salvări): ${e.code} ${e.message}');
    return const SalvariException(MesajeSalvari.server);
  }
  debugPrint('Eroare netradusă (salvări): $e');
  return const SalvariException(MesajeSalvari.necunoscuta);
}

/// Salvările din tabelul „salvari”. Politicile din schema.sql
/// (salvarile_mele, salveaza, elimina_salvare) lasă fiecare utilizator să-și
/// vadă și să-și schimbe doar salvările lui; utilizatorul e cel conectat.
class SalvariRepositorySupabase implements SalvariRepository {
  final sb.SupabaseClient? _clientDat;

  SalvariRepositorySupabase({sb.SupabaseClient? client}) : _clientDat = client;

  sb.SupabaseClient get _client => _clientDat ?? sb.Supabase.instance.client;
  sb.SupabaseQueryBuilder get _tabel => _client.from('salvari');

  String get _idUtilizator {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const SalvariException(MesajeSalvari.neautentificat);
    }
    return id;
  }

  Future<T> _ruleaza<T>(Future<T> Function() operatie) async {
    try {
      return await operatie().timeout(limitaSalvari);
    } catch (e) {
      throw traduceEroareaSalvari(e);
    }
  }

  /// Problemele de pe server au id numeric; altele (locale) nu pot fi salvate.
  static int? _id(String idProblema) => int.tryParse(idProblema);

  @override
  Future<bool> esteSalvata(String idUtilizator, String idProblema) =>
      _ruleaza(() async {
        final id = _id(idProblema);
        if (id == null) return false;
        final r = await _tabel
            .select('id')
            .eq('id_utilizator', _idUtilizator)
            .eq('id_problema', id)
            .maybeSingle();
        return r != null;
      });

  @override
  Future<List<String>> salvate(String idUtilizator) => _ruleaza(() async {
    final randuri = await _tabel
        .select('id_problema, data_salvare')
        .eq('id_utilizator', _idUtilizator);
    return problemeSalvateDinRanduri(randuri);
  });

  @override
  Future<void> salveaza(String idUtilizator, String idProblema) =>
      _ruleaza(() async {
        final id = _id(idProblema);
        if (id == null) {
          throw const SalvariException(MesajeSalvari.problemaLipsa);
        }
        try {
          await _tabel.insert({
            'id_utilizator': _idUtilizator,
            'id_problema': id,
          });
        } on sb.PostgrestException catch (e) {
          // unique (id_utilizator, id_problema): e deja salvată.
          if (e.code != '23505') rethrow;
        }
      });

  @override
  Future<void> elimina(String idUtilizator, String idProblema) =>
      _ruleaza(() async {
        final id = _id(idProblema);
        if (id == null) return;
        await _tabel
            .delete()
            .eq('id_utilizator', _idUtilizator)
            .eq('id_problema', id);
      });

  @override
  Future<bool> comuta(String idUtilizator, String idProblema) async {
    if (await esteSalvata(idUtilizator, idProblema)) {
      await elimina(idUtilizator, idProblema);
      return false;
    }
    await salveaza(idUtilizator, idProblema);
    return true;
  }
}
