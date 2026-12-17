import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/models/statistici_admin.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/fotografii_supabase.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository_supabase.dart';
import 'package:asistenta_casnica/data/repositories/raportari_conversii.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository_supabase.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Mesajele de eroare pentru administrare.
abstract final class MesajeAdministrare {
  static String get faraInternet => tx.eroareFaraInternet;
  static String get faraDrept => tx.eroareDoarAdmin;
  static String get sesiuneExpirata => tx.eroareSesiuneExpirata;
  static String get serverNepregatit => tx.eroareAdminNepregatit;
  static String get server => tx.eroareServer;
  static String get necunoscuta => tx.eroareNecunoscuta;
}

const limitaAdministrare = Duration(seconds: 20);

/// Transformă o eroare de la Supabase sau de rețea într-o
/// [AdministrareException] cu mesaj în română.
AdministrareException mesajPentruEroareAdministrare(Object e) {
  if (e is AdministrareException) return e;
  if (e is SocketException ||
      e is TimeoutException ||
      e.toString().contains('ClientException') ||
      e.toString().contains('Failed host lookup')) {
    return AdministrareException(MesajeAdministrare.faraInternet);
  }
  if (e is sb.PostgrestException) {
    final mesaj = switch (e.code) {
      '42501' => MesajeAdministrare.faraDrept,
      // Mesajele funcțiilor din administrare.sql sunt deja în română.
      'P0001' => e.message,
      'PGRST301' || 'PGRST303' => MesajeAdministrare.sesiuneExpirata,
      // Funcția sau tabelul lipsește: fișierul SQL nu a fost rulat.
      '42P01' ||
      '42883' ||
      'PGRST202' ||
      'PGRST205' ||
      '42703' => MesajeAdministrare.serverNepregatit,
      _ => null,
    };
    if (mesaj != null) return AdministrareException(mesaj);
    debugPrint(
      'Eroare Supabase necunoscută (administrare): ${e.code} ${e.message}',
    );
    return AdministrareException(MesajeAdministrare.server);
  }
  debugPrint('Eroare necunoscută (administrare): $e');
  return AdministrareException(MesajeAdministrare.necunoscuta);
}

/// O problemă din rândul „probleme”, cu starea reală (nu „eliminată” pentru
/// o problemă ștearsă de autor) și semnul ștergerii de către autor.
ProblemaAdmin problemaAdminDinRand(Map<String, dynamic> r) => ProblemaAdmin(
  problemaDinRand(r).copyWith(stare: stareDinServer(r['stare'] as String)),
  stearsaDeAutor: r['stearsa_la'] != null,
);

/// Un rând din „jurnal_admin”, cu numele administratorului din „profiluri”.
IntrareJurnal intrareJurnalDinRand(Map<String, dynamic> r) => IntrareJurnal(
  id: '${r['id']}',
  actiune: r['actiune'] as String,
  detalii: r['detalii'] as String?,
  data: DateTime.parse(r['data_actiunii'] as String).toLocal(),
  numeAdmin: (r['profiluri'] as Map?)?['nume'] as String?,
);

/// Administrarea pe server. Citirile merg direct pe tabele (RLS lasă
/// administratorul să vadă tot); deciziile trec prin funcțiile
/// `modereaza_raportare` și `restaureaza_problema`, care refuză pe oricine
/// nu e administrator.
class AdministrareRepositorySupabase implements AdministrareRepository {
  final sb.SupabaseClient? _clientDat;
  AdministrareRepositorySupabase({sb.SupabaseClient? client})
    : _clientDat = client;

  sb.SupabaseClient get _client => _clientDat ?? sb.Supabase.instance.client;

  Future<T> _ruleaza<T>(Future<T> Function() operatie) async {
    try {
      return await operatie().timeout(limitaAdministrare);
    } catch (e) {
      throw mesajPentruEroareAdministrare(e);
    }
  }

  static int _id(String id) =>
      int.tryParse(id) ?? (throw AdministrareException(tx.eroareContinutLipsa));

  static String _verificaMotiv(String motiv) {
    final eroare = MotivDecizie.valideaza(motiv);
    if (eroare != null) throw AdministrareException(eroare);
    return motiv.trim();
  }

  @override
  Future<List<Raportare>> raportari() => _ruleaza(() async {
    final randuri = await _client.from('raportari').select(coloaneRaportare);
    return ordoneazaRaportari(randuri.map(raportareDinRand));
  });

  Future<int> _idProblema(TipContinut tip, String idContinut) async {
    switch (tip) {
      case TipContinut.problema:
        return _id(idContinut);
      case TipContinut.solutie:
        final r = await _client
            .from('solutii')
            .select('id_problema')
            .eq('id', _id(idContinut))
            .maybeSingle();
        if (r == null) {
          throw AdministrareException(tx.eroareSolutieLipsa);
        }
        return (r['id_problema'] as num).toInt();
      case TipContinut.comentariu:
        final r = await _client
            .from('comentarii')
            .select('solutii(id_problema)')
            .eq('id', _id(idContinut))
            .maybeSingle();
        final id = (r?['solutii'] as Map?)?['id_problema'] as num?;
        if (id == null) {
          throw AdministrareException(tx.eroareComentariuLipsa);
        }
        return id.toInt();
    }
  }

  @override
  Future<ContinutAdmin> continutPentru(TipContinut tip, String idContinut) =>
      _ruleaza(() async {
        final idProblema = await _idProblema(tip, idContinut);
        final p = await _client
            .from('probleme')
            .select(coloaneProblema)
            .eq('id', idProblema)
            .maybeSingle();
        if (p == null) {
          throw AdministrareException(tx.eroareProblemaLipsa);
        }
        final solutii =
            (await _client
                    .from('solutii')
                    .select(coloaneSolutie)
                    .eq('id_problema', idProblema)
                    .order('data_adaugare'))
                .map(solutieDinRand)
                .toList();
        final comentarii = solutii.isEmpty
            ? const <Map<String, dynamic>>[]
            : await _client
                  .from('comentarii')
                  .select(coloaneComentariu)
                  .inFilter('id_solutie', [
                    for (final s in solutii) int.parse(s.id),
                  ])
                  .order('data_adaugare');
        final dupaSolutie = <String, List<Map<String, dynamic>>>{};
        for (final c in comentarii) {
          (dupaSolutie['${c['id_solutie']}'] ??= []).add(c);
        }
        return ContinutAdmin(problemaAdminDinRand(p), [
          for (final s in solutii)
            SolutieCuComentarii(s, [
              for (final c in dupaSolutie[s.id] ?? const [])
                comentariuDinRand(c),
            ]),
        ]);
      });

  @override
  Future<void> modereaza(
    String idRaportare,
    DecizieModerare decizie,
    String motiv,
  ) => _ruleaza(() async {
    await _client.rpc(
      'modereaza_raportare',
      params: {
        'p_raportare': _id(idRaportare),
        'p_decizie': decizie.name,
        'p_motiv': _verificaMotiv(motiv),
      },
    );
  });

  @override
  Future<List<ProblemaAdmin>> toateProblemele() => _ruleaza(() async {
    final randuri = await _client
        .from('probleme')
        .select(coloaneProblemaFaraImagini)
        .order('creata_la', ascending: false);
    return randuri.map(problemaAdminDinRand).toList();
  });

  @override
  Future<void> restaureaza(String idProblema, String motiv) =>
      _ruleaza(() async {
        await _client.rpc(
          'restaureaza_problema',
          params: {
            'p_problema': _id(idProblema),
            'p_motiv': _verificaMotiv(motiv),
          },
        );
      });

  @override
  Future<List<IntrareJurnal>> jurnal() => _ruleaza(() async {
    final randuri = await _client
        .from('jurnal_admin')
        .select('id, actiune, detalii, data_actiunii, profiluri(nume)')
        .order('data_actiunii', ascending: false)
        .limit(200);
    return randuri.map(intrareJurnalDinRand).toList();
  });

  @override
  Future<String> sursaFotografie(String cale) async => esteCaleDinStorage(cale)
      ? FotografiiSupabase(client: _clientDat).adresa(cale)
      : cale;

  // ---- Categorii: citire directă (administratorul le vede pe toate),
  //      scriere doar prin funcțiile din categorii_administrare.sql. ----

  int _idCategorie(String id) =>
      idServerCategorie(id) ??
      (throw AdministrareException(tx.adminCategorieLipsa));

  @override
  Future<List<CategorieAdmin>> categoriiAdmin() => _ruleaza(() async {
    final randuri = await _client
        .from('categorii')
        .select(coloaneCategorie)
        .order('id');
    final cuvinte = await _client
        .from('categorie_cuvinte')
        .select('categorie_id, limba, cuvant');
    final probleme = await _client.from('probleme').select('id_categorie');
    // Și ecranele (formular, filtre, sugestie) văd imediat schimbările.
    actualizeazaCategorii(randuri);
    actualizeazaCuvinte(cuvinte);
    final numar = <int, int>{};
    for (final p in probleme) {
      final id = (p['id_categorie'] as num?)?.toInt();
      if (id != null) numar[id] = (numar[id] ?? 0) + 1;
    }
    return [
      for (final c in categorii)
        CategorieAdmin(
          c,
          cuvinte: cuvinteCategorie(c.id),
          numarProbleme: numar[idServerCategorie(c.id)] ?? 0,
        ),
    ];
  });

  @override
  Future<void> adaugaCategorie(DateCategorie date) => _ruleaza(() async {
    final d = date.verificata();
    await _client.rpc(
      'adauga_categorie',
      params: {
        'p_ro': d.ro,
        'p_ru': d.ru,
        'p_cuvinte_ro': d.cuvinteRo,
        'p_cuvinte_ru': d.cuvinteRu,
      },
    );
  });

  @override
  Future<void> modificaCategorie(String idCategorie, DateCategorie date) =>
      _ruleaza(() async {
        final d = date.verificata();
        await _client.rpc(
          'redenumeste_categorie',
          params: {
            'p_categorie': _idCategorie(idCategorie),
            'p_ro': d.ro,
            'p_ru': d.ru,
            'p_cuvinte_ro': d.cuvinteRo,
            'p_cuvinte_ru': d.cuvinteRu,
          },
        );
      });

  @override
  Future<void> seteazaCategorieActiva(String idCategorie, bool activa) =>
      _ruleaza(() async {
        await _client.rpc(
          'seteaza_categorie_activa',
          params: {
            'p_categorie': _idCategorie(idCategorie),
            'p_activa': activa,
          },
        );
      });

  // ---- Panou: doar prin statistici_admin() (statistici_admin.sql). ----

  @override
  Future<StatisticiAdmin> statistici() => _ruleaza(() async {
    final r = await _client.rpc('statistici_admin');
    return StatisticiAdmin.fromJson(
      r is Map ? Map<String, dynamic>.from(r) : const {},
    );
  });
}
