import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:asistenta_casnica/core/utils/id_nou.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/categorie.dart';
import 'package:asistenta_casnica/data/models/statistici_admin.dart';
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
import 'package:asistenta_casnica/features/probleme/logica/sugestie_categorie.dart';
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

/// Regulile pentru numele și cuvintele-cheie ale unei categorii (aceleași ca
/// în funcțiile din categorii_administrare.sql).
abstract final class ValidariCategorie {
  static const numeMin = 2, numeMax = 60;
  static const cuvantMin = 2, cuvantMax = 30, cuvinteMax = 50;

  static final _cuvantPermis = RegExp(
    r'^[a-z0-9ăâîșşțţа-яё]([a-z0-9ăâîșşțţа-яё -]*[a-z0-9ăâîșşțţа-яё])?$',
  );

  static String? nume(String? v) {
    final n = v?.trim().length ?? 0;
    if (n < numeMin || n > numeMax) {
      return tx.validareCategorieNume(numeMin, numeMax);
    }
    return null;
  }

  /// Cuvintele dintr-un text separat prin virgulă: tăiate la margini, cu
  /// litere mici, fără cele goale și fără dubluri.
  static List<String> desparte(String? text) {
    final rezultat = <String>[];
    for (final bucata in (text ?? '').split(',')) {
      final c = bucata.trim().toLowerCase();
      if (c.isNotEmpty && !rezultat.contains(c)) rezultat.add(c);
    }
    return rezultat;
  }

  /// Eroarea pentru cuvintele din [text], sau null dacă sunt bune.
  static String? cuvinte(String? text) {
    final lista = desparte(text);
    for (final c in lista) {
      if (c.length < cuvantMin || c.length > cuvantMax) {
        return tx.validareCuvantLungime(c, cuvantMin, cuvantMax);
      }
      if (!_cuvantPermis.hasMatch(c)) return tx.validareCuvantCaractere(c);
    }
    if (lista.length > cuvinteMax) return tx.validareCuvinteMulte(cuvinteMax);
    return null;
  }
}

/// Ce completează administratorul pentru o categorie.
class DateCategorie {
  final String ro;
  final String ru;
  final List<String> cuvinteRo;
  final List<String> cuvinteRu;
  const DateCategorie({
    required this.ro,
    required this.ru,
    this.cuvinteRo = const [],
    this.cuvinteRu = const [],
  });

  /// Aruncă [AdministrareException] dacă ceva nu respectă regulile;
  /// întoarce datele curățate.
  DateCategorie verificata() {
    final eroare =
        ValidariCategorie.nume(ro) ??
        ValidariCategorie.nume(ru) ??
        ValidariCategorie.cuvinte(cuvinteRo.join(',')) ??
        ValidariCategorie.cuvinte(cuvinteRu.join(','));
    if (eroare != null) throw AdministrareException(eroare);
    return DateCategorie(
      ro: ro.trim(),
      ru: ru.trim(),
      cuvinteRo: ValidariCategorie.desparte(cuvinteRo.join(',')),
      cuvinteRu: ValidariCategorie.desparte(cuvinteRu.join(',')),
    );
  }
}

/// O categorie văzută de administrator: cu cuvintele-cheie și numărul de
/// probleme care o folosesc.
class CategorieAdmin {
  final Categorie categorie;
  final CuvinteCategorie cuvinte;
  final int numarProbleme;
  const CategorieAdmin(
    this.categorie, {
    this.cuvinte = CuvinteCategorie.gol,
    this.numarProbleme = 0,
  });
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

  /// Toate categoriile (și cele ascunse), cu cuvintele și numărul de
  /// probleme. Actualizează și lista folosită de ecrane.
  Future<List<CategorieAdmin>> categoriiAdmin();

  /// Categorie nouă, activă; scrie în jurnal.
  Future<void> adaugaCategorie(DateCategorie date);

  /// Nume și cuvinte noi; scrie în jurnal ce s-a schimbat.
  Future<void> modificaCategorie(String idCategorie, DateCategorie date);

  /// Ascunde sau reactivează; scrie în jurnal.
  Future<void> seteazaCategorieActiva(String idCategorie, bool activa);

  /// Cifrele panoului (doar numere, fără persoane).
  Future<StatisticiAdmin> statistici();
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

  /// Ora curentă pentru statistici (în teste se fixează).
  final DateTime Function() acum;

  AdministrareRepositoryLocal({
    ProblemeRepositoryLocal? probleme,
    SolutiiRepositoryLocal? solutii,
    this.numeAdmin,
    this.acum = DateTime.now,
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

  // ---- Categorii (pe dispozitiv) ----

  static const _kCategorii = 'categorii_admin';

  /// Categoriile salvate local; la prima folosire, cele 6 inițiale cu
  /// cuvintele de rezervă.
  Future<List<Map<String, dynamic>>> _categoriiSalvate() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kCategorii);
    if (raw != null) {
      return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    }
    return [
      for (final c in categoriiImplicite)
        {
          ...c.toJson(),
          'denumire_ru': switch (c.id) {
            'electrocasnice' => 'Бытовая техника',
            'instalatii_sanitare' => 'Сантехника',
            'electricitate' => 'Электрика',
            'incalzire_climatizare' => 'Отопление и кондиционирование',
            'reparatii_intretinere' => 'Ремонт и обслуживание',
            'curatenie_igiena' => 'Уборка и гигиена',
            _ => c.denumire,
          },
          'cuvinte_ro': cuvinteRezervaRo[c.id] ?? const <String>[],
          'cuvinte_ru': cuvinteRezervaRu[c.id] ?? const <String>[],
        },
    ];
  }

  Future<void> _salveazaCategorii(List<Map<String, dynamic>> lista) async {
    await (await SharedPreferences.getInstance()).setString(
      _kCategorii,
      jsonEncode(lista),
    );
    _actualizeazaEcranele(lista);
  }

  static CuvinteCategorie _cuvinteDin(Map<String, dynamic> j) =>
      CuvinteCategorie(
        ro: (j['cuvinte_ro'] as List? ?? const []).cast<String>(),
        ru: (j['cuvinte_ru'] as List? ?? const []).cast<String>(),
      );

  static void _actualizeazaEcranele(List<Map<String, dynamic>> lista) =>
      actualizeazaLocal(
        [for (final j in lista) Categorie.fromJson(j)],
        {for (final j in lista) j['id'] as String: _cuvinteDin(j)},
      );

  /// Refuză un nume deja folosit de altă categorie (fără să conteze literele
  /// mari), în oricare limbă.
  static void _verificaUnic(
    List<Map<String, dynamic>> lista,
    DateCategorie d, {
    String? exceptId,
  }) {
    for (final j in lista) {
      if (j['id'] == exceptId) continue;
      final ro = (j['denumire'] as String).toLowerCase();
      final ru = (j['denumire_ru'] as String? ?? '').toLowerCase();
      if (ro == d.ro.toLowerCase() || ru == d.ru.toLowerCase()) {
        throw AdministrareException(tx.validareCategorieDuplicat);
      }
    }
  }

  static String _nume(Map<String, dynamic> j) =>
      '„${j['denumire']}” / „${j['denumire_ru'] ?? '–'}”';

  @override
  Future<List<CategorieAdmin>> categoriiAdmin() async {
    final lista = await _categoriiSalvate();
    _actualizeazaEcranele(lista);
    final numar = <String, int>{};
    for (final p in await _probleme.toate()) {
      numar[p.idCategorie] = (numar[p.idCategorie] ?? 0) + 1;
    }
    return [
      for (final j in lista)
        CategorieAdmin(
          Categorie.fromJson(j),
          cuvinte: _cuvinteDin(j),
          numarProbleme: numar[j['id']] ?? 0,
        ),
    ];
  }

  @override
  Future<void> adaugaCategorie(DateCategorie date) async {
    final d = date.verificata();
    final lista = await _categoriiSalvate();
    _verificaUnic(lista, d);
    final j = {
      ...Categorie(
        id: 'cat_${idNou()}',
        denumire: d.ro,
        denumireRu: d.ru,
      ).toJson(),
      'cuvinte_ro': d.cuvinteRo,
      'cuvinte_ru': d.cuvinteRu,
    };
    await _salveazaCategorii([...lista, j]);
    await _scrieInJurnal(
      'categorie: adaugata',
      '#${j['id']} ${_nume(j)}; RO: ${d.cuvinteRo.length} cuvinte; '
          'RU: ${d.cuvinteRu.length} cuvinte',
    );
  }

  @override
  Future<void> modificaCategorie(String idCategorie, DateCategorie date) async {
    final d = date.verificata();
    final lista = await _categoriiSalvate();
    final i = lista.indexWhere((j) => j['id'] == idCategorie);
    if (i == -1) throw AdministrareException(tx.adminCategorieLipsa);
    _verificaUnic(lista, d, exceptId: idCategorie);
    final vechi = lista[i];
    final nou = {
      ...vechi,
      'denumire': d.ro,
      'denumire_ru': d.ru,
      'cuvinte_ro': d.cuvinteRo,
      'cuvinte_ru': d.cuvinteRu,
    };
    lista[i] = nou;
    await _salveazaCategorii(lista);
    if (vechi['denumire'] != d.ro || vechi['denumire_ru'] != d.ru) {
      await _scrieInJurnal(
        'categorie: redenumita',
        '#$idCategorie ${_nume(vechi)} → ${_nume(nou)}',
      );
    }
    final cv = _cuvinteDin(vechi);
    bool schimbat(List<String> a, List<String> b) =>
        ({...a}.length != {...b}.length) || !{...a}.containsAll(b);
    if (schimbat(cv.ro, d.cuvinteRo) || schimbat(cv.ru, d.cuvinteRu)) {
      await _scrieInJurnal(
        'categorie: cuvinte',
        '#$idCategorie „${d.ro}”; RO: ${cv.ro.length} → '
            '${d.cuvinteRo.length} cuvinte; RU: ${cv.ru.length} → '
            '${d.cuvinteRu.length} cuvinte',
      );
    }
  }

  @override
  Future<void> seteazaCategorieActiva(String idCategorie, bool activa) async {
    final lista = await _categoriiSalvate();
    final i = lista.indexWhere((j) => j['id'] == idCategorie);
    if (i == -1) throw AdministrareException(tx.adminCategorieLipsa);
    if ((lista[i]['activa'] as bool? ?? true) == activa) return;
    lista[i] = {...lista[i], 'activa': activa};
    await _salveazaCategorii(lista);
    await _scrieInJurnal(
      activa ? 'categorie: reactivata' : 'categorie: ascunsa',
      '#$idCategorie ${_nume(lista[i])}',
    );
  }

  // ---- Panou (pe dispozitiv) ----

  /// Aceleași reguli ca statistici_admin(). Diferențe: varianta locală nu
  /// are o listă de conturi cu data înregistrării, deci utilizatorii sunt
  /// aproximați prin autorii distincți, iar „noi în 7 zile” lipsește; nici
  /// traducerile (fără DeepL) nu există local.
  @override
  Future<StatisticiAdmin> statistici() async {
    final t = acum();
    final probleme = await _probleme.toate();
    final solutii = await _solutii.toateSolutiile();
    final comentarii = await _solutii.toateComentariile();
    final evaluari = await _solutii.toateEvaluarile();
    final raportari = await _probleme.raportari();
    final categorii = await categoriiAdmin();
    final saptamana = t.subtract(const Duration(days: 7));
    final nerezolvate = raportari.where((r) => !r.stare.rezolvata);
    final azi = DateTime(t.year, t.month, t.day);
    final zile = [
      for (var k = 13; k >= 0; k--) DateTime(azi.year, azi.month, azi.day - k),
    ];
    int peZi(DateTime zi) => probleme.where((p) {
      final d = p.dataPublicarii;
      return d != null &&
          d.year == zi.year &&
          d.month == zi.month &&
          d.day == zi.day;
    }).length;
    return StatisticiAdmin(
      utilizatoriTotal: {
        for (final p in probleme) p.idAutor,
        for (final s in solutii) s.idAutor,
        for (final c in comentarii) c.idAutor,
      }.length,
      problemeTotal: probleme.length,
      problemePublicate: probleme
          .where((p) => p.stare == StareProblema.publicata)
          .length,
      problemeRezolvate: probleme
          .where((p) => p.stare == StareProblema.rezolvata)
          .length,
      problemeAscunseEliminate: probleme
          .where(
            (p) =>
                p.stare == StareProblema.ascunsa ||
                p.stare == StareProblema.eliminata,
          )
          .length,
      problemeSterseAutor: 0, // local, ștergerea autorului e definitivă
      probleme7Zile: probleme
          .where((p) => p.dataPublicarii?.isAfter(saptamana) ?? false)
          .length,
      solutii: solutii.where((s) => !s.stearsa).length,
      comentarii: comentarii.where((c) => !c.sters).length,
      evaluari: evaluari.length,
      raportariNerezolvate: nerezolvate.length,
      raportariRestante: nerezolvate.where((r) => r.restanta(t)).length,
      peZile: [for (final z in zile) ZiStatistica(z, peZi(z))],
      peCategorii: [
        for (final c in [
          ...categorii,
        ]..sort((a, b) => b.numarProbleme.compareTo(a.numarProbleme)))
          CategorieStatistica(
            cod: c.categorie.id,
            denumire: c.categorie.denumire,
            denumireRu: c.categorie.denumireRu,
            activa: c.categorie.activa,
            numar: c.numarProbleme,
          ),
      ],
      calculatLa: t,
    );
  }
}
