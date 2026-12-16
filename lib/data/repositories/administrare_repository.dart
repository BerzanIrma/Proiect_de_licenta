import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:asistenta_casnica/core/utils/id_nou.dart';
import 'package:asistenta_casnica/data/models/comentariu.dart';
import 'package:asistenta_casnica/data/models/mesaj.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/models/solutie.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository_supabase.dart';
import 'package:asistenta_casnica/data/repositories/mesaje_repository.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/raportari_conversii.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/servicii/supabase_conexiune.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// O operație de administrare a eșuat; [mesaj] e gata de afișat.
class AdministrareException implements Exception {
  final String mesaj;
  const AdministrareException(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Mesajul de afișat pentru o eroare de administrare.
String mesajAdministrare(Object e, String implicit) =>
    e is AdministrareException ? e.mesaj : implicit;

/// Regulile pentru motivul unei decizii (păstrare, ascundere, eliminare,
/// restaurare).
abstract final class MotivDecizie {
  static const minim = 3, maxim = 500;

  static String? valideaza(String? v) {
    final n = v?.trim().length ?? 0;
    if (n == 0) return tx.validareMotivGol;
    if (n < minim) return tx.validareMotivMin(minim);
    if (n > maxim) return tx.validareMotivMax(maxim);
    return null;
  }
}

/// O problemă văzută de administrator: starea reală din baza de date și
/// dacă autorul a șters-o (`stearsa_la`).
class ProblemaAdmin {
  final Problema problema;
  final bool stearsaDeAutor;
  const ProblemaAdmin(this.problema, {this.stearsaDeAutor = false});

  StareProblema get stare => problema.stare;

  /// Ascunsă, eliminată sau ștearsă de autor: se poate restaura.
  bool get sePoateRestaura =>
      stearsaDeAutor ||
      stare == StareProblema.ascunsa ||
      stare == StareProblema.eliminata;
}

class SolutieCuComentarii {
  final Solutie solutie;
  final List<Comentariu> comentarii;
  const SolutieCuComentarii(this.solutie, this.comentarii);
}

/// O problemă cu toate soluțiile și comentariile ei, inclusiv cele șterse.
class ContinutAdmin {
  final ProblemaAdmin problema;
  final List<SolutieCuComentarii> solutii;
  const ContinutAdmin(this.problema, this.solutii);
}

/// Un rând din jurnalul acțiunilor (`jurnal_admin`).
class IntrareJurnal {
  final String id;
  final String actiune;
  final String? detalii;
  final DateTime data;
  final String? numeAdmin;
  const IntrareJurnal({
    required this.id,
    required this.actiune,
    this.detalii,
    required this.data,
    this.numeAdmin,
  });
}

/// Operațiile administratorului. Pe server, deciziile trec doar prin
/// funcțiile din administrare.sql, care verifică rolul în baza de date.
///
/// `AdministrareRepository()` alege varianta: [AdministrareRepositorySupabase]
/// când Supabase e conectat, altfel [AdministrareRepositoryLocal].
abstract class AdministrareRepository {
  factory AdministrareRepository() => supabaseInitializat
      ? AdministrareRepositorySupabase()
      : AdministrareRepositoryLocal();

  /// Toate raportările, ordonate cu [ordoneazaRaportari].
  Future<List<Raportare>> raportari();

  /// Problema în care se află conținutul raportat, cu tot ce conține.
  Future<ContinutAdmin> continutPentru(TipContinut tip, String idContinut);

  /// Aplică decizia raportării [idRaportare] și tuturor raportărilor în
  /// examinare ale aceluiași conținut; scrie în jurnal.
  Future<void> modereaza(
    String idRaportare,
    DecizieModerare decizie,
    String motiv,
  );

  /// Toate problemele, inclusiv ascunse, eliminate sau șterse de autor.
  Future<List<ProblemaAdmin>> toateProblemele();

  /// Pune problema înapoi ca publicată; scrie în jurnal.
  Future<void> restaureaza(String idProblema, String motiv);

  /// Jurnalul acțiunilor, de la cea mai recentă.
  Future<List<IntrareJurnal>> jurnal();

  /// De unde se afișează o fotografie a unei probleme.
  Future<String> sursaFotografie(String cale);
}

/// Varianta locală (fără Supabase, și în teste): datele din
/// [ProblemeRepositoryLocal] și [SolutiiRepositoryLocal]; jurnalul în
/// SharedPreferences.
class AdministrareRepositoryLocal implements AdministrareRepository {
  static const _kJurnal = 'jurnal_admin';

  final ProblemeRepositoryLocal _probleme;
  final SolutiiRepositoryLocal _solutii;

  /// Cine apare în jurnal ca autor al acțiunilor.
  final String? numeAdmin;

  AdministrareRepositoryLocal({
    ProblemeRepositoryLocal? probleme,
    SolutiiRepositoryLocal? solutii,
    this.numeAdmin,
  }) : _probleme = probleme ?? ProblemeRepositoryLocal(),
       _solutii =
           solutii ??
           SolutiiRepositoryLocal(
             probleme: probleme ?? ProblemeRepositoryLocal(),
           );

  static String _verificaMotiv(String motiv) {
    final eroare = MotivDecizie.valideaza(motiv);
    if (eroare != null) throw AdministrareException(eroare);
    return motiv.trim();
  }

  Future<void> _scrieInJurnal(String actiune, String detalii) async {
    final prefs = await SharedPreferences.getInstance();
    final lista = (jsonDecode(prefs.getString(_kJurnal) ?? '[]') as List)
      ..add({
        'id': idNou(),
        'actiune': actiune,
        'detalii': detalii,
        'data': DateTime.now().toIso8601String(),
        'admin': numeAdmin,
      });
    await prefs.setString(_kJurnal, jsonEncode(lista));
  }

  /// Autorul conținutului și titlul problemei în care se află.
  Future<({String autor, String titlu})?> _autorSiTitlu(
    TipContinut tip,
    String idContinut,
  ) async {
    switch (tip) {
      case TipContinut.problema:
        final p = (await _probleme.toate())
            .where((p) => p.id == idContinut)
            .firstOrNull;
        return p == null ? null : (autor: p.idAutor, titlu: p.titlu);
      case TipContinut.solutie:
        final s = await _solutii.solutieDupaId(idContinut);
        if (s == null) return null;
        final p = (await _probleme.toate())
            .where((p) => p.id == s.idProblema)
            .firstOrNull;
        return p == null ? null : (autor: s.idAutor, titlu: p.titlu);
      case TipContinut.comentariu:
        final c = await _solutii.comentariuDupaId(idContinut);
        final s = c == null ? null : await _solutii.solutieDupaId(c.idSolutie);
        if (c == null || s == null) return null;
        final p = (await _probleme.toate())
            .where((p) => p.id == s.idProblema)
            .firstOrNull;
        return p == null ? null : (autor: c.idAutor, titlu: p.titlu);
    }
  }

  Future<Problema> _problema(String id) async =>
      (await _probleme.toate()).where((p) => p.id == id).firstOrNull ??
      (throw AdministrareException(tx.eroareProblemaLipsa));

  @override
  Future<List<Raportare>> raportari() async =>
      ordoneazaRaportari(await _probleme.raportari());

  @override
  Future<ContinutAdmin> continutPentru(
    TipContinut tip,
    String idContinut,
  ) async {
    final String idProblema;
    switch (tip) {
      case TipContinut.problema:
        idProblema = idContinut;
      case TipContinut.solutie:
        final s = await _solutii.solutieDupaId(idContinut);
        if (s == null) {
          throw AdministrareException(tx.eroareSolutieLipsa);
        }
        idProblema = s.idProblema;
      case TipContinut.comentariu:
        final c = await _solutii.comentariuDupaId(idContinut);
        final s = c == null ? null : await _solutii.solutieDupaId(c.idSolutie);
        if (s == null) {
          throw AdministrareException(tx.eroareComentariuLipsa);
        }
        idProblema = s.idProblema;
    }
    final p = await _problema(idProblema);
    return ContinutAdmin(ProblemaAdmin(p), [
      for (final s in await _solutii.toateSolutiilePentru(idProblema))
        SolutieCuComentarii(s, await _solutii.toateComentariilePentru(s.id)),
    ]);
  }

  @override
  Future<void> modereaza(
    String idRaportare,
    DecizieModerare decizie,
    String motiv,
  ) async {
    final m = _verificaMotiv(motiv);
    final r = (await _probleme.raportari())
        .where((x) => x.id == idRaportare)
        .firstOrNull;
    if (r == null) throw AdministrareException(tx.eroareRaportareLipsa);
    if (r.stare.rezolvata) {
      throw AdministrareException(tx.eroareRaportareRezolvata);
    }
    // Ca în modereaza_raportare: autorul și raportorii în examinare ai
    // aceluiași conținut, luați înainte de decizie.
    final autorSiTitlu = await _autorSiTitlu(r.tip, r.idContinut);
    final raportori = {
      for (final x in await _probleme.raportari())
        if (!x.stare.rezolvata &&
            x.tip == r.tip &&
            x.idContinut == r.idContinut)
          x.idUtilizator,
    }..remove(autorSiTitlu?.autor);
    if (decizie != DecizieModerare.pastrata) {
      switch (r.tip) {
        case TipContinut.problema:
          final p = await _problema(r.idContinut);
          await _probleme.modifica(
            p.copyWith(
              stare: decizie == DecizieModerare.ascunsa
                  ? StareProblema.ascunsa
                  : StareProblema.eliminata,
            ),
          );
        case TipContinut.solutie:
          final s = await _solutii.solutieDupaId(r.idContinut);
          if (s != null && !s.stearsa) await _solutii.stergeSolutie(s.id);
        case TipContinut.comentariu:
          final c = await _solutii.comentariuDupaId(r.idContinut);
          if (c != null && !c.sters) await _solutii.stergeComentariu(c.id);
      }
    }
    if (autorSiTitlu case (:final autor, :final titlu)) {
      for (final idRaportor in raportori) {
        await MesajeRepositoryLocal.adauga(
          idDestinatar: idRaportor,
          tip: decizie == DecizieModerare.pastrata
              ? TipMesaj.raportareRezolvataPastrata
              : TipMesaj.raportareRezolvataActiune,
          tipContinut: r.tip,
          titluProblema: titlu,
        );
      }
      if (decizie != DecizieModerare.pastrata) {
        await MesajeRepositoryLocal.adauga(
          idDestinatar: autor,
          tip: decizie == DecizieModerare.ascunsa
              ? TipMesaj.continutAscuns
              : TipMesaj.continutEliminat,
          tipContinut: r.tip,
          titluProblema: titlu,
          motiv: m,
        );
      }
    }
    await _probleme.decideRaportarea(idRaportare, decizie, m);
    await _scrieInJurnal(
      'moderare: ${decizie.name}',
      '${r.tip.name} #${r.idContinut}: $m',
    );
  }

  @override
  Future<List<ProblemaAdmin>> toateProblemele() async => [
    for (final p in (await _probleme.toate()).reversed) ProblemaAdmin(p),
  ];

  @override
  Future<void> restaureaza(String idProblema, String motiv) async {
    final m = _verificaMotiv(motiv);
    final p = await _problema(idProblema);
    await _probleme.modifica(p.copyWith(stare: StareProblema.publicata));
    await MesajeRepositoryLocal.adauga(
      idDestinatar: p.idAutor,
      tip: TipMesaj.continutRestaurat,
      tipContinut: TipContinut.problema,
      titluProblema: p.titlu,
      motiv: m,
    );
    await _scrieInJurnal('restaurare', 'problema #$idProblema: $m');
  }

  @override
  Future<List<IntrareJurnal>> jurnal() async {
    final raw =
        (await SharedPreferences.getInstance()).getString(_kJurnal) ?? '[]';
    return [
      for (final j in (jsonDecode(raw) as List).reversed)
        IntrareJurnal(
          id: j['id'] as String,
          actiune: j['actiune'] as String,
          detalii: j['detalii'] as String?,
          data: DateTime.parse(j['data'] as String),
          numeAdmin: j['admin'] as String?,
        ),
    ];
  }

  @override
  Future<String> sursaFotografie(String cale) =>
      _probleme.sursaFotografie(cale);
}
