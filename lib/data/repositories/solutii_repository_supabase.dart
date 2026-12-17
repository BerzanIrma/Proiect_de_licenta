import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/data/models/comentariu.dart';
import 'package:asistenta_casnica/data/models/evaluare.dart';
import 'package:asistenta_casnica/data/models/recompensa.dart';
import 'package:asistenta_casnica/data/models/solutie.dart';
import 'package:asistenta_casnica/data/models/vot.dart';
import 'package:asistenta_casnica/data/repositories/recompense_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Mesajele de eroare pentru soluții, comentarii și evaluări.
abstract final class MesajeSolutii {
  static String get faraInternet => tx.eroareFaraInternet;
  static String get neautentificat => tx.eroareNeautentificat;
  static String get sesiuneExpirata => tx.eroareSesiuneExpirata;
  static String get faraDrept => tx.eroareFaraDreptActiune;
  static String get textInvalid => tx.eroareTextSolutie;
  static String get legaturaLipsa => tx.eroareLegaturaSolutie;
  static String get serverNepregatit => tx.eroareSolutiiNepregatit;
  static String get server => tx.eroareServer;
  static String get necunoscuta => tx.eroareNecunoscuta;
}

/// Cât așteptăm un răspuns de la server înainte să spunem că nu e conexiune.
const limitaAsteptare = Duration(seconds: 15);

// ---- Conversii (fără rețea, ca să poată fi testate) ----

/// Coloanele citite pentru o soluție, cu numele autorului din „profiluri”.
const coloaneSolutie =
    'id, id_problema, id_autor, descriere, data_adaugare, stearsa_la, '
    'profiluri(nume)';

/// Coloanele citite pentru un comentariu, cu numele autorului.
const coloaneComentariu =
    'id, id_solutie, id_autor, text, data_adaugare, stearsa_la, '
    'profiluri(nume)';

/// Coloanele citite pentru o recompensă; problema unei soluții evaluate vine
/// din „solutii”, pentru că trigger-ul nu completează `id_problema`.
const coloaneRecompensa =
    'id, tip, puncte, data_acordare, id_problema, id_solutie, '
    'solutii(id_problema)';

DateTime _data(Object? v) => DateTime.parse(v as String).toLocal();

String? _numeAutor(Map<String, dynamic> r) =>
    (r['profiluri'] as Map?)?['nume'] as String?;

/// O soluție din rândul citit din tabelul „solutii” (cu [coloaneSolutie]).
Solutie solutieDinRand(Map<String, dynamic> r) => Solutie(
  id: '${r['id']}',
  idProblema: '${r['id_problema']}',
  idAutor: r['id_autor'] as String,
  text: r['descriere'] as String,
  data: _data(r['data_adaugare']),
  stearsa: r['stearsa_la'] != null,
  numeAutor: _numeAutor(r),
);

/// Un comentariu din rândul citit din „comentarii” (cu [coloaneComentariu]).
Comentariu comentariuDinRand(Map<String, dynamic> r) => Comentariu(
  id: '${r['id']}',
  idSolutie: '${r['id_solutie']}',
  idAutor: r['id_autor'] as String,
  text: r['text'] as String,
  data: _data(r['data_adaugare']),
  sters: r['stearsa_la'] != null,
  numeAutor: _numeAutor(r),
);

/// O recompensă din rândul citit din „recompense” (cu [coloaneRecompensa]).
Recompensa recompensaDinRand(Map<String, dynamic> r) {
  final idProblema = r['id_problema'] ?? (r['solutii'] as Map?)?['id_problema'];
  return Recompensa(
    id: '${r['id']}',
    tip: switch (r['tip']) {
      'solutie_utila' => TipRecompensa.evaluareBuna,
      'problema_rezolvata' => TipRecompensa.problemaRezolvata,
      final t => throw FormatException('Tip de recompensă necunoscut: $t'),
    },
    idUtilizator: r['id_utilizator'] as String? ?? '',
    puncte: (r['puncte'] as num).toInt(),
    data: _data(r['data_acordare']),
    idProblema: idProblema == null ? '' : '$idProblema',
    idSolutie: r['id_solutie'] == null ? null : '${r['id_solutie']}',
  );
}

/// Media, numărul evaluărilor și nota lui [idUtilizator] pentru fiecare
/// soluție din [ids], din rândurile citite din „evaluari”
/// (`id_solutie, id_utilizator, valoare`).
Map<String, RezumatEvaluari> rezumatEvaluari(
  Iterable<String> ids,
  List<Map<String, dynamic>> randuri,
  String? idUtilizator,
) {
  final note = <String, List<int>>{};
  final aleMele = <String, int>{};
  for (final r in randuri) {
    final id = '${r['id_solutie']}';
    final nota = (r['valoare'] as num).toInt();
    (note[id] ??= []).add(nota);
    if (idUtilizator != null && r['id_utilizator'] == idUtilizator) {
      aleMele[id] = nota;
    }
  }
  return {
    for (final id in ids.toSet())
      id: RezumatEvaluari(
        medie: (note[id]?.isEmpty ?? true)
            ? 0
            : note[id]!.reduce((a, b) => a + b) / note[id]!.length,
        numar: note[id]?.length ?? 0,
        notaMea: aleMele[id],
      ),
  };
}

/// Transformă o eroare de la Supabase sau de rețea într-o excepție cu mesaj în
/// română. Excepțiile aplicației trec neschimbate.
Exception mesajPentruEroareSolutii(Object e) {
  if (e is SolutiiException ||
      e is TextInvalidException ||
      e is ElementNegasitException ||
      e is VotPropriuException ||
      e is EvaluareExistentaException) {
    return e as Exception;
  }
  if (e is SocketException ||
      e is TimeoutException ||
      e.toString().contains('ClientException') ||
      e.toString().contains('Failed host lookup')) {
    return SolutiiException(MesajeSolutii.faraInternet);
  }
  if (e is sb.PostgrestException) {
    // Singura constrângere „unique” atinsă din aplicație: o evaluare pe
    // utilizator și soluție.
    if (e.code == '23505') return const EvaluareExistentaException();
    final mesaj = switch (e.code) {
      // Rândul nu trece de politicile RLS sau lipsesc drepturile pe tabel.
      '42501' => MesajeSolutii.faraDrept,
      // Mesajele trigger-elor (schema.sql, solutii_acces.sql) sunt în română.
      'P0001' => e.message,
      '23514' => MesajeSolutii.textInvalid,
      '23503' => MesajeSolutii.legaturaLipsa,
      'PGRST301' || 'PGRST303' => MesajeSolutii.sesiuneExpirata,
      '42P01' ||
      'PGRST205' ||
      '42703' ||
      'PGRST200' ||
      'PGRST202' => MesajeSolutii.serverNepregatit,
      _ => null,
    };
    if (mesaj != null) return SolutiiException(mesaj);
    debugPrint('Eroare Supabase necunoscută (soluții): ${e.code} ${e.message}');
    return SolutiiException(MesajeSolutii.server);
  }
  debugPrint('Eroare necunoscută (soluții): $e');
  return SolutiiException(MesajeSolutii.necunoscuta);
}

/// Id-ul numeric din baza de date pentru un id din aplicație, sau null
/// (ex. un id al unei soluții salvate local înainte de trecerea la server).
int? idNumeric(String id) => int.tryParse(id);

/// Soluțiile, comentariile și evaluările stau în Supabase (tabelele
/// „solutii”, „comentarii”, „evaluari”). Voturile like/dislike la comentarii
/// nu au tabel în schemă și rămân pe dispozitiv, prin [SolutiiRepositoryLocal].
///
/// Autorul a tot ce se adaugă este utilizatorul conectat (uuid-ul din
/// Supabase). Punctele le acordă trigger-ul `puncte_solutie_utila`;
/// aplicația doar le citește.
class SolutiiRepositorySupabase implements SolutiiRepository {
  final sb.SupabaseClient? _clientDat;
  final SolutiiRepositoryLocal _peDispozitiv;

  SolutiiRepositorySupabase({
    required SolutiiRepositoryLocal local,
    sb.SupabaseClient? client,
  }) : _peDispozitiv = local,
       _clientDat = client;

  sb.SupabaseClient get _client => _clientDat ?? sb.Supabase.instance.client;

  sb.SupabaseQueryBuilder get _solutii => _client.from('solutii');
  sb.SupabaseQueryBuilder get _comentarii => _client.from('comentarii');
  sb.SupabaseQueryBuilder get _evaluari => _client.from('evaluari');

  String get _idUtilizator {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw SolutiiException(MesajeSolutii.neautentificat);
    }
    return id;
  }

  /// Rulează [operatie] cu limită de timp și transformă erorile în mesaje pe înțeles.
  Future<T> _ruleaza<T>(Future<T> Function() operatie) async {
    try {
      return await operatie().timeout(limitaAsteptare);
    } on ArgumentError {
      rethrow;
    } catch (e) {
      throw mesajPentruEroareSolutii(e);
    }
  }

  static String _verifica(String text, String? Function(String?) regula) {
    final eroare = regula(text);
    if (eroare != null) throw TextInvalidException(eroare);
    return text.trim();
  }

  static int _id(String id) =>
      idNumeric(id) ?? (throw ElementNegasitException(id));

  /// Soluția nestearsă [id], sau [ElementNegasitException].
  Future<Solutie> _solutieActiva(String id) async {
    final r = await _solutii
        .select(coloaneSolutie)
        .eq('id', _id(id))
        .isFilter('stearsa_la', null)
        .maybeSingle();
    if (r == null) throw ElementNegasitException(id);
    return solutieDinRand(r);
  }

  /// Marchează rândul [id] ca modificat; [ElementNegasitException] dacă nu a
  /// fost modificat niciun rând (nu există, e deja șters sau nu e voie).
  Future<Map<String, dynamic>> _actualizeaza(
    sb.SupabaseQueryBuilder tabel,
    String id,
    Map<String, dynamic> campuri,
    String coloane,
  ) async {
    final r = await tabel
        .update(campuri)
        .eq('id', _id(id))
        .isFilter('stearsa_la', null)
        .select(coloane);
    if (r.isEmpty) throw ElementNegasitException(id);
    return r.first;
  }

  static String get _acum => DateTime.now().toUtc().toIso8601String();

  // ---- Soluții ----

  @override
  Future<Map<String, int>> numarPeProbleme() => _ruleaza(() async {
    final randuri = await _solutii
        .select('id_problema')
        .isFilter('stearsa_la', null);
    final numar = <String, int>{};
    for (final r in randuri) {
      final id = '${r['id_problema']}';
      numar[id] = (numar[id] ?? 0) + 1;
    }
    return numar;
  });

  @override
  Future<List<Solutie>> solutiiPentru(String idProblema) => _ruleaza(() async {
    final id = idNumeric(idProblema);
    if (id == null) return const <Solutie>[];
    final randuri = await _solutii
        .select(coloaneSolutie)
        .eq('id_problema', id)
        .isFilter('stearsa_la', null)
        .order('data_adaugare');
    return randuri.map(solutieDinRand).toList();
  });

  @override
  Future<Solutie?> solutieDupaId(String id) => _ruleaza(() async {
    final n = idNumeric(id);
    if (n == null) return null;
    final r = await _solutii.select(coloaneSolutie).eq('id', n).maybeSingle();
    return r == null ? null : solutieDinRand(r);
  });

  @override
  Future<Solutie> adaugaSolutie({
    required String idProblema,
    required String idAutor,
    required String text,
  }) => _ruleaza(() async {
    final curat = _verifica(text, ValidariSolutie.solutie);
    final r = await _solutii
        .insert({
          'id_problema': _id(idProblema),
          'id_autor': _idUtilizator,
          'descriere': curat,
        })
        .select(coloaneSolutie)
        .single();
    return solutieDinRand(r);
  });

  @override
  Future<Solutie> modificaSolutie(String id, String text) => _ruleaza(() async {
    final curat = _verifica(text, ValidariSolutie.solutie);
    return solutieDinRand(
      await _actualizeaza(_solutii, id, {'descriere': curat}, coloaneSolutie),
    );
  });

  @override
  Future<void> stergeSolutie(String id) =>
      _ruleaza(() => _actualizeaza(_solutii, id, {'stearsa_la': _acum}, 'id'));

  @override
  Future<List<Solutie>> solutiileAutorului(String idAutor) =>
      _ruleaza(() async {
        final randuri = await _solutii
            .select(coloaneSolutie)
            .eq('id_autor', idAutor)
            .isFilter('stearsa_la', null)
            .order('data_adaugare', ascending: false);
        return randuri.map(solutieDinRand).toList();
      });

  // ---- Comentarii ----

  @override
  Future<List<Comentariu>> comentariiPentru(String idSolutie) =>
      _ruleaza(() async {
        final id = idNumeric(idSolutie);
        if (id == null) return const <Comentariu>[];
        final randuri = await _comentarii
            .select(coloaneComentariu)
            .eq('id_solutie', id)
            .isFilter('stearsa_la', null)
            .order('data_adaugare');
        return randuri.map(comentariuDinRand).toList();
      });

  @override
  Future<Comentariu?> comentariuDupaId(String id) => _ruleaza(() async {
    final n = idNumeric(id);
    if (n == null) return null;
    final r = await _comentarii
        .select(coloaneComentariu)
        .eq('id', n)
        .maybeSingle();
    return r == null ? null : comentariuDinRand(r);
  });

  @override
  Future<Comentariu> adaugaComentariu({
    required String idSolutie,
    required String idAutor,
    required String text,
  }) => _ruleaza(() async {
    final curat = _verifica(text, ValidariSolutie.comentariu);
    final idAutorServer = _idUtilizator;
    await _solutieActiva(idSolutie);
    final r = await _comentarii
        .insert({
          'id_solutie': _id(idSolutie),
          'id_autor': idAutorServer,
          'text': curat,
        })
        .select(coloaneComentariu)
        .single();
    return comentariuDinRand(r);
  });

  @override
  Future<void> stergeComentariu(String id) => _ruleaza(
    () => _actualizeaza(_comentarii, id, {'stearsa_la': _acum}, 'id'),
  );

  // ---- Voturi la comentarii (pe server) ----

  /// Votul la un comentariu trece prin funcția `voteaza_comentariu`
  /// (voturi_comentarii.sql): adaugă, retrage (același buton) sau schimbă
  /// votul și întoarce votul de după apăsare. Serverul creează sau șterge
  /// notificarea autorului. Like-urile la soluții nu mai există în
  /// aplicație; dacă ar fi cerute, rămân pe dispozitiv.
  @override
  Future<bool?> voteaza({
    required TipTinta tip,
    required String idTinta,
    required String idUtilizator,
    required bool like,
  }) => _ruleaza(() async {
    final r = await _client
        .from(tip == TipTinta.solutie ? 'solutii' : 'comentarii')
        .select('id_autor')
        .eq('id', _id(idTinta))
        .isFilter('stearsa_la', null)
        .maybeSingle();
    if (r == null) throw ElementNegasitException(idTinta);
    final idAutor = r['id_autor'] as String;
    if (tip == TipTinta.solutie) {
      return _peDispozitiv.salveazaVot(
        tip: tip,
        idTinta: idTinta,
        idUtilizator: idUtilizator,
        idAutor: idAutor,
        like: like,
      );
    }
    // Serverul refuză oricum votul propriu; aici doar evităm o cerere.
    if (idAutor == _idUtilizator) throw const VotPropriuException();
    final rezultat = await _client.rpc(
      'voteaza_comentariu',
      params: {'p_id_comentariu': _id(idTinta), 'p_like': like},
    );
    return rezultat as bool?;
  });

  /// Numerele vin din `rezumat_voturi_comentarii`: like-uri, dislike-uri
  /// și votul celui conectat, fără cine a votat.
  @override
  Future<Map<String, RezumatVoturi>> voturiPentru(
    TipTinta tip,
    Iterable<String> ids,
    String? idUtilizator,
  ) {
    if (tip == TipTinta.solutie) {
      return _peDispozitiv.voturiPentru(tip, ids, idUtilizator);
    }
    final cautate = ids.toSet();
    final numere = [for (final id in cautate) ?idNumeric(id)];
    if (numere.isEmpty) return Future.value(const {});
    return _ruleaza(() async {
      final randuri = await _client.rpc(
        'rezumat_voturi_comentarii',
        params: {'p_ids': numere},
      );
      return rezumatVoturiDinRanduri(
        cautate,
        (randuri as List).cast<Map<String, dynamic>>(),
      );
    });
  }

  // ---- Evaluări ----

  /// Evaluarea e definitivă: tabelul „evaluari” are o singură evaluare pe
  /// utilizator și soluție și nu are politică de modificare.
  @override
  Future<void> evalueaza({
    required String idSolutie,
    required String idEvaluator,
    required int nota,
  }) async {
    if (nota < 1 || nota > 5) {
      throw ArgumentError.value(nota, 'nota', 'trebuie să fie 1–5');
    }
    await _ruleaza(() async {
      final evaluator = _idUtilizator;
      final solutie = await _solutieActiva(idSolutie);
      // Serverul verifică și el (trigger-ul fara_autoevaluare); aici doar
      // evităm o cerere inutilă.
      if (solutie.idAutor == evaluator) throw const VotPropriuException();
      await _evaluari.insert({
        'id_solutie': _id(idSolutie),
        'id_utilizator': evaluator,
        'valoare': nota,
      });
    });
  }

  @override
  Future<Map<String, RezumatEvaluari>> evaluariPentru(
    Iterable<String> ids,
    String? idUtilizator,
  ) => _ruleaza(() async {
    final numerice = ids.map(idNumeric).whereType<int>().toSet().toList();
    if (numerice.isEmpty) return rezumatEvaluari(ids, const [], idUtilizator);
    final randuri = await _evaluari
        .select('id_solutie, id_utilizator, valoare')
        .inFilter('id_solutie', numerice);
    return rezumatEvaluari(ids, randuri, idUtilizator);
  });
}

/// Recompensele din tabelul „recompense”, scrise doar de trigger-ele din
/// schema.sql. Politica `recompensele_mele` arată fiecăruia doar ale lui.
class RecompenseRepositorySupabase implements RecompenseRepository {
  final sb.SupabaseClient? _clientDat;

  RecompenseRepositorySupabase({sb.SupabaseClient? client})
    : _clientDat = client;

  sb.SupabaseClient get _client => _clientDat ?? sb.Supabase.instance.client;

  @override
  Future<List<Recompensa>> alUtilizatorului(String idUtilizator) async {
    try {
      final randuri = await _client
          .from('recompense')
          .select('$coloaneRecompensa, id_utilizator')
          .eq('id_utilizator', idUtilizator)
          .order('data_acordare', ascending: false)
          .timeout(limitaAsteptare);
      return randuri.map(recompensaDinRand).toList();
    } catch (e) {
      throw mesajPentruEroareSolutii(e);
    }
  }

  /// Punctele acordate de trigger-e, din `profiluri.puncte`.
  @override
  Future<int> puncte(String idUtilizator) async {
    try {
      final r = await _client
          .from('profiluri')
          .select('puncte')
          .eq('id', idUtilizator)
          .maybeSingle()
          .timeout(limitaAsteptare);
      return (r?['puncte'] as num?)?.toInt() ?? 0;
    } catch (e) {
      throw mesajPentruEroareSolutii(e);
    }
  }

  /// Valorile din „reguli_puncte”; fără ele (ex. fără drept de citire)
  /// rămân cele implicite, ca profilul să se poată afișa.
  @override
  Future<ReguliPuncte> reguliPuncte() async {
    try {
      final randuri = await _client
          .from('reguli_puncte')
          .select('tip, puncte')
          .timeout(limitaAsteptare);
      return ReguliPuncte.dinRanduri(randuri);
    } catch (e) {
      debugPrint('Regulile de puncte nu au putut fi citite: $e');
      return ReguliPuncte.implicite;
    }
  }
}

/// Rezumatul voturilor pentru fiecare comentariu din [ids], din rândurile
/// funcției `rezumat_voturi_comentarii` (id_comentariu, likes, dislikes,
/// votul_meu). Comentariile fără voturi nu au rând: primesc
/// [RezumatVoturi.gol].
Map<String, RezumatVoturi> rezumatVoturiDinRanduri(
  Iterable<String> ids,
  List<Map<String, dynamic>> randuri,
) {
  final dupaId = {for (final r in randuri) '${r['id_comentariu']}': r};
  return {
    for (final id in ids)
      id: switch (dupaId[id]) {
        final r? => RezumatVoturi(
          likes: (r['likes'] as num?)?.toInt() ?? 0,
          dislikes: (r['dislikes'] as num?)?.toInt() ?? 0,
          votulMeu: r['votul_meu'] as bool?,
        ),
        null => RezumatVoturi.gol,
      },
  };
}
