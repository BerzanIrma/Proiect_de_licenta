import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/fotografii_supabase.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/raportari_conversii.dart';
import 'package:asistenta_casnica/data/servicii/compresie_fotografii.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Mesajele de eroare pentru probleme, afișate în aplicație.
abstract final class MesajeProbleme {
  static String get faraInternet => tx.eroareFaraInternet;
  static String get neautentificat => tx.eroareNeautentificat;
  static String get sesiuneExpirata => tx.eroareSesiuneExpirata;
  static String get faraDrept => tx.eroareFaraDreptModificare;
  static String get textInvalid => tx.eroareTextProblema;
  static String get categorieLipsa => tx.eroareCategorieLipsa;
  static String get legaturaLipsa => tx.eroareLegaturaProblema;
  static String get serverNepregatit => tx.eroareProblemeNepregatit;
  static String get server => tx.eroareServer;
  static String get necunoscuta => tx.eroareNecunoscuta;
  static String get preaMulteFotografii => tx.eroarePreaMulteFotografii;
  static String get fotografiiNesalvate => tx.eroareFotografiiNesalvate;
}

// ---- Conversii (fără rețea, ca să poată fi testate) ----

const _stariServer = {
  StareProblema.inCompletare: 'in_completare',
  StareProblema.inVerificare: 'in_verificare',
  StareProblema.publicata: 'publicata',
  StareProblema.rezolvata: 'rezolvata',
  StareProblema.ascunsa: 'ascunsa',
  StareProblema.eliminata: 'eliminata',
};

/// Valoarea din coloana „probleme.stare” pentru o stare din aplicație.
String stareServer(StareProblema s) => _stariServer[s]!;

/// Starea din aplicație pentru valoarea din coloana „probleme.stare”.
StareProblema stareDinServer(String valoare) => _stariServer.entries
    .firstWhere(
      (e) => e.value == valoare,
      orElse: () => throw FormatException('Stare necunoscută: $valoare'),
    )
    .key;

/// Coloanele citite pentru o problemă, fără fotografii.
const coloaneProblemaFaraImagini =
    'id, titlu, descriere, nivel_urgenta, stare, id_autor, id_categorie, '
    'data_publicare, stearsa_la, profiluri(nume)';

/// Coloanele citite pentru o problemă, cu numele autorului din „profiluri”
/// și fotografiile din „imagini”. Politica citire_imagini arată pozele doar
/// dacă problema e vizibilă (deci nu pe cele ascunse sau șterse).
const coloaneProblema = '$coloaneProblemaFaraImagini, imagini(id, cale_fisier)';

/// Căile fotografiilor din rândurile „imagini” ale unei probleme, în ordinea
/// încărcării.
List<String> fotografiiDinRand(Map<String, dynamic> r) {
  final imagini = [
    for (final i in (r['imagini'] as List?) ?? const [])
      Map<String, dynamic>.from(i as Map),
  ]..sort((a, b) => (a['id'] as num).compareTo(b['id'] as num));
  return [for (final i in imagini) i['cale_fisier'] as String];
}

/// O problemă din rândul citit din tabelul „probleme” (cu [coloaneProblema]).
/// O problemă ștearsă de autor (`stearsa_la` completat) apare ca „eliminată”.
Problema problemaDinRand(Map<String, dynamic> r) {
  final idCategorie = (r['id_categorie'] as num?)?.toInt();
  final data = r['data_publicare'] as String?;
  return Problema(
    id: '${r['id']}',
    titlu: r['titlu'] as String,
    descriere: r['descriere'] as String,
    idCategorie:
        idCategorieDinServer(idCategorie) ??
        (idCategorie == null ? '' : 'cat_$idCategorie'),
    urgenta: NivelUrgenta.values.byName(r['nivel_urgenta'] as String),
    stare: r['stearsa_la'] != null
        ? StareProblema.eliminata
        : stareDinServer(r['stare'] as String),
    idAutor: r['id_autor'] as String,
    dataPublicarii: data == null ? null : DateTime.parse(data).toLocal(),
    fotografii: fotografiiDinRand(r),
    numeAutor: (r['profiluri'] as Map?)?['nume'] as String?,
  );
}

/// Câmpurile de conținut ale problemei, pentru „insert” și „update”.
/// Aruncă [ProblemeException] dacă categoria nu există pe server.
Map<String, dynamic> continutPentruServer(Problema p) {
  final idCategorie = idServerCategorie(p.idCategorie);
  if (idCategorie == null) {
    throw ProblemeException(MesajeProbleme.categorieLipsa);
  }
  return {
    'titlu': p.titlu,
    'descriere': p.descriere,
    'nivel_urgenta': p.urgenta.name,
    'id_categorie': idCategorie,
  };
}

/// Transformă o eroare de la Supabase sau de rețea într-un mesaj în limba interfeței.
ProblemeException mesajPentruEroareProbleme(Object e) {
  if (e is ProblemeException) return e;
  if (e is FotografieException) return ProblemeException(e.mesaj);
  if (e is sb.StorageException) {
    final mesaj = mesajEroareStorage(e);
    if (mesaj != null) return ProblemeException(mesaj);
  }
  if (e is SocketException ||
      e is TimeoutException ||
      e.toString().contains('ClientException') ||
      e.toString().contains('Failed host lookup')) {
    return ProblemeException(MesajeProbleme.faraInternet);
  }
  if (e is sb.PostgrestException) {
    final mesaj = switch (e.code) {
      // Rândul nu trece de politicile RLS sau lipsesc drepturile pe tabel.
      '42501' => MesajeProbleme.faraDrept,
      // Mesajele trigger-elor din schema.sql sunt deja în română.
      'P0001' when e.message.contains('cel mult 5 imagini') =>
        MesajeProbleme.preaMulteFotografii,
      'P0001' => e.message,
      '23514' => MesajeProbleme.textInvalid,
      '23503' => MesajeProbleme.legaturaLipsa,
      'PGRST301' || 'PGRST303' => MesajeProbleme.sesiuneExpirata,
      '42P01' || 'PGRST205' || '42703' => MesajeProbleme.serverNepregatit,
      _ => null,
    };
    if (mesaj != null) return ProblemeException(mesaj);
    debugPrint(
      'Eroare Supabase necunoscută (probleme): ${e.code} ${e.message}',
    );
    return ProblemeException(MesajeProbleme.server);
  }
  if (e is sb.StorageException) {
    debugPrint('Eroare Storage necunoscută: ${e.statusCode} ${e.message}');
    return ProblemeException(MesajeProbleme.server);
  }
  debugPrint('Eroare necunoscută (probleme): $e');
  return ProblemeException(MesajeProbleme.necunoscuta);
}

/// Coloanele categoriilor după categorii_administrare.sql.
const coloaneCategorie = 'id, cod, denumire, denumire_ru, activa';

/// Citește categoriile din tabelul „categorii” și cuvintele-cheie din
/// „categorie_cuvinte” și le pune în listele folosite de ecrane și de
/// sugestie. Dacă fișierul categorii_administrare.sql nu a fost rulat încă,
/// citește doar `id, denumire` (fără cuvinte: sugestia folosește rezerva din
/// aplicație). Fără internet rămân categoriile implicite.
Future<void> incarcaCategoriileDinServer({sb.SupabaseClient? client}) async {
  final c = client ?? sb.Supabase.instance.client;
  try {
    List<Map<String, dynamic>> randuri;
    var nou = true;
    try {
      randuri = await c.from('categorii').select(coloaneCategorie).order('id');
    } on sb.PostgrestException catch (e) {
      if (e.code != '42703') rethrow; // altă eroare decât „coloană lipsă”
      nou = false;
      randuri = await c.from('categorii').select('id, denumire').order('id');
    }
    actualizeazaCategorii(randuri);
    if (nou) {
      actualizeazaCuvinte(
        await c.from('categorie_cuvinte').select('categorie_id, limba, cuvant'),
      );
    }
  } catch (e) {
    debugPrint('Categoriile nu au putut fi citite din baza de date: $e');
  }
}

/// Problemele stau în Supabase (tabelul „probleme”), iar fotografiile în
/// Storage (bucket-ul [bucketFotografii]) și în tabelul „imagini”.
/// Raportările stau în tabelul „raportari”.
///
/// Ce vede fiecare hotărăsc politicile RLS din schema.sql: oricine vede
/// problemele publicate sau rezolvate, neșterse, cu pozele lor; autorul își
/// vede toate problemele; administratorul le vede pe toate.
class ProblemeRepositorySupabase implements ProblemeRepository {
  final sb.SupabaseClient? _clientDat;
  final FotografiiSupabase _fotografii;

  /// false după ce serverul a refuzat citirea tabelului „imagini” (ex. dacă
  /// poze_storage.sql nu a fost rulat): problemele se citesc fără poze, ca
  /// lista să meargă în continuare.
  bool _imaginiDisponibile = true;

  ProblemeRepositorySupabase({
    sb.SupabaseClient? client,
    FotografiiSupabase? fotografii,
  }) : _clientDat = client,
       _fotografii = fotografii ?? FotografiiSupabase(client: client);

  sb.SupabaseClient get _client => _clientDat ?? sb.Supabase.instance.client;

  sb.SupabaseQueryBuilder get _tabel => _client.from('probleme');
  sb.SupabaseQueryBuilder get _imagini => _client.from('imagini');

  String get _idUtilizator {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw ProblemeException(MesajeProbleme.neautentificat);
    }
    return id;
  }

  Future<T> _ruleaza<T>(Future<T> Function() operatie) async {
    try {
      return await operatie();
    } on ProblemaNegasitaException {
      rethrow;
    } on RaportareDuplicataException {
      rethrow;
    } on StateError {
      rethrow;
    } catch (e) {
      throw mesajPentruEroareProbleme(e);
    }
  }

  Future<void> _asiguraCategorii() async {
    if (!categoriiDinServer) {
      await incarcaCategoriileDinServer(client: _client);
    }
  }

  static int _idNumeric(String id) =>
      int.tryParse(id) ?? (throw ProblemaNegasitaException(id));

  // ---- Citire ----

  /// Rulează o citire cu fotografii; dacă serverul nu dă voie la „imagini”,
  /// o repetă fără ele.
  Future<T> _cuImagini<T>(Future<T> Function(String coloane) citire) async {
    if (!_imaginiDisponibile) return citire(coloaneProblemaFaraImagini);
    try {
      return await citire(coloaneProblema);
    } on sb.PostgrestException catch (e) {
      final despreImagini = '${e.message} ${e.details ?? ''} ${e.hint ?? ''}'
          .contains('imagini');
      if (!despreImagini) rethrow;
      debugPrint(
        '⚠️ Fotografiile nu pot fi citite (${e.code}: ${e.message}). '
        'Rulează supabase/poze_storage.sql.',
      );
      _imaginiDisponibile = false;
      return citire(coloaneProblemaFaraImagini);
    }
  }

  Future<Problema> _citesteUna(String id) async {
    final r = await _cuImagini(
      (coloane) =>
          _tabel.select(coloane).eq('id', _idNumeric(id)).maybeSingle(),
    );
    if (r == null) throw ProblemaNegasitaException(id);
    return problemaDinRand(r);
  }

  @override
  Future<Problema?> gaseste(String id) => _ruleaza(() async {
    if (int.tryParse(id) == null) return null;
    await _asiguraCategorii();
    try {
      return await _citesteUna(id);
    } on ProblemaNegasitaException {
      return null;
    }
  });

  @override
  Future<List<Problema>> toate() => _ruleaza(() async {
    await _asiguraCategorii();
    final randuri = await _cuImagini(
      (coloane) => _tabel.select(coloane).order('creata_la'),
    );
    return randuri.map(problemaDinRand).toList();
  });

  // ---- Fotografii ----

  /// Încarcă pozele noi de pe telefon (cel mult 5 în total, cu [pastrate]).
  Future<List<String>> _incarcaFotografii(
    List<String> locale, {
    int pastrate = 0,
  }) async {
    if (locale.isEmpty) return const [];
    if (pastrate + locale.length > LimiteFotografii.numarMaxim) {
      throw ProblemeException(MesajeProbleme.preaMulteFotografii);
    }
    return _fotografii.incarca(locale, _idUtilizator);
  }

  /// Rândurile din „imagini” pentru fotografiile deja încărcate.
  Future<void> _adaugaImagini(String id, List<String> cai) async {
    if (cai.isEmpty) return;
    await _imagini.insert([
      for (final c in cai) {'id_problema': _idNumeric(id), 'cale_fisier': c},
    ]);
  }

  // ---- Scriere ----

  /// Publică problema cu autorul = utilizatorul conectat. Fotografiile se
  /// comprimă și se încarcă întâi; dacă salvarea problemei sau a pozelor
  /// eșuează, fișierele se șterg, iar problema deja creată se șterge logic.
  @override
  Future<Problema> adauga(
    Problema problema, {
    List<String> fotografii = const [],
  }) => _ruleaza(() async {
    final idAutor = _idUtilizator;
    await _asiguraCategorii();
    final continut = continutPentruServer(problema);
    final incarcate = await _incarcaFotografii(fotografii);
    String? id;
    try {
      final publicata = problema.stare == StareProblema.publicata;
      final r = await _tabel
          .insert({
            ...continut,
            'id_autor': idAutor,
            'stare': stareServer(problema.stare),
            if (publicata)
              'data_publicare': (problema.dataPublicarii ?? DateTime.now())
                  .toUtc()
                  .toIso8601String(),
          })
          .select('id')
          .single();
      id = '${r['id']}';
      await _adaugaImagini(id, incarcate);
    } catch (e) {
      await _fotografii.sterge(incarcate);
      if (id != null) {
        // Problema există, dar fără poze: o ștergem logic, ca autorul să
        // poată încerca din nou fără să rămână o dublură.
        try {
          await _actualizeaza(id, {
            'stearsa_la': DateTime.now().toUtc().toIso8601String(),
          });
        } catch (_) {}
        final mesaj = mesajPentruEroareProbleme(e);
        throw mesaj.mesaj == MesajeProbleme.preaMulteFotografii ||
                mesaj.mesaj == MesajeProbleme.faraInternet
            ? mesaj
            : ProblemeException(MesajeProbleme.fotografiiNesalvate);
      }
      rethrow;
    }
    return _citesteUna(id);
  });

  /// Actualizează rândul problemei [id]. Aruncă [ProblemaNegasitaException]
  /// dacă nu a fost modificat niciun rând (nu există sau nu e voie).
  Future<void> _actualizeaza(String id, Map<String, dynamic> campuri) async {
    final r = await _tabel
        .update(campuri)
        .eq('id', _idNumeric(id))
        .select('id');
    if (r.isEmpty) throw ProblemaNegasitaException(id);
  }

  /// Duce problema din starea [actuala] în starea lui [noua], pe drumul
  /// permis de trigger-ul `tranzitii_problema` din schema.sql.
  Future<void> _salveaza(Problema actuala, Problema noua) async {
    final id = actuala.id;
    final continut = continutPentruServer(noua);
    if (noua.stare == actuala.stare) {
      await _actualizeaza(id, continut);
    } else if (noua.stare == StareProblema.eliminata) {
      await _actualizeaza(id, continut);
      await _elimina(actuala);
    } else if (noua.stare == StareProblema.publicata &&
        actuala.stare == StareProblema.inCompletare) {
      // Autorul nu poate trece direct din „în completare” în „publicată”:
      // trece prin „în verificare”. Data publicării o pune serverul.
      await _actualizeaza(id, {
        ...continut,
        'stare': stareServer(StareProblema.inVerificare),
      });
      await _actualizeaza(id, {'stare': stareServer(StareProblema.publicata)});
    } else {
      await _actualizeaza(id, {...continut, 'stare': stareServer(noua.stare)});
    }
  }

  /// Fără [fotografii], pozele rămân. Cu [fotografii], lista e cea finală:
  /// căile din Storage deja salvate rămân, pozele de pe telefon se încarcă,
  /// iar cele scoase din listă se șterg (rândul din „imagini” și fișierul).
  @override
  Future<Problema> modifica(Problema problema, {List<String>? fotografii}) =>
      _ruleaza(() async {
        await _asiguraCategorii();
        final actuala = await _citesteUna(problema.id);
        if (fotografii == null) {
          await _salveaza(actuala, problema);
          return _citesteUna(problema.id);
        }
        final vechi = actuala.fotografii;
        final pastrate = fotografii.where(vechi.contains).toList();
        final noi = fotografii.where((c) => !vechi.contains(c)).toList();
        final scoase = vechi.where((c) => !fotografii.contains(c)).toList();

        final incarcate = await _incarcaFotografii(
          noi,
          pastrate: pastrate.length,
        );
        try {
          await _salveaza(actuala, problema);
          if (scoase.isNotEmpty) {
            await _imagini
                .delete()
                .eq('id_problema', _idNumeric(problema.id))
                .inFilter('cale_fisier', scoase);
          }
          await _adaugaImagini(problema.id, incarcate);
        } catch (_) {
          await _fotografii.sterge(incarcate);
          rethrow;
        }
        await _fotografii.sterge(scoase);
        return _citesteUna(problema.id);
      });

  @override
  Future<Problema> marcheazaRezolvata(String id) => _ruleaza(() async {
    final p = await _citesteUna(id);
    if (p.stare != StareProblema.publicata) {
      throw StateError('Doar o problemă publicată poate fi marcată rezolvată.');
    }
    // Punctele le acordă trigger-ul puncte_problema_rezolvata din schema.sql.
    await _actualizeaza(id, {'stare': stareServer(StareProblema.rezolvata)});
    return _citesteUna(id);
  });

  /// Autorul își șterge problema prin `stearsa_la` (ștergere logică din
  /// schemă); administratorul o trece în starea „eliminată”. Pozele rămân în
  /// Storage, dar politica citire_imagini nu le mai arată.
  Future<void> _elimina(Problema p) async {
    if (p.idAutor == _idUtilizator) {
      await _actualizeaza(p.id, {
        'stearsa_la': DateTime.now().toUtc().toIso8601String(),
      });
    } else {
      await _actualizeaza(p.id, {
        'stare': stareServer(StareProblema.eliminata),
      });
    }
  }

  @override
  Future<Problema> elimina(String id) => _ruleaza(() async {
    final p = await _citesteUna(id);
    await _elimina(p);
    return p.copyWith(stare: StareProblema.eliminata);
  });

  /// Ștergere definitivă: rândurile din „imagini” dispar odată cu problema
  /// (on delete cascade), iar fișierele se șterg din Storage.
  @override
  Future<void> sterge(String id) => _ruleaza(() async {
    final p = await _citesteUna(id);
    final r = await _tabel.delete().eq('id', _idNumeric(id)).select('id');
    if (r.isEmpty) throw ProblemaNegasitaException(id);
    await _fotografii.sterge(p.fotografii);
  });

  /// Adresa publică pentru o cale din Storage; o poză abia aleasă (de pe
  /// telefon) rămâne calea fișierului.
  @override
  Future<String> sursaFotografie(String cale) async =>
      esteCaleDinStorage(cale) ? _fotografii.adresa(cale) : cale;

  // ---- Raportări (tabelul „raportari”) ----

  /// Salvează raportarea în baza de date, cu autorul = utilizatorul conectat.
  /// Aruncă [RaportareDuplicataException] dacă a mai raportat conținutul
  /// (indexul unic din schemă).
  @override
  Future<Raportare> raporteaza({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
    required MotivRaportare motiv,
    String? text,
  }) => _ruleaza(() async {
    final id = _idNumeric(idContinut);
    var curat = text?.trim() ?? '';
    if (curat.length > ProblemeRepository.textRaportareMax) {
      curat = curat.substring(0, ProblemeRepository.textRaportareMax);
    }
    try {
      final r = await _client
          .from('raportari')
          .insert({
            'id_utilizator': _idUtilizator,
            'tip_continut': tip.name,
            coloanaContinut(tip): id,
            'motiv': motivPentruServer(motiv, curat),
          })
          .select(coloaneRaportare)
          .single();
      return raportareDinRand(r);
    } on sb.PostgrestException catch (e) {
      if (e.code == '23505') throw const RaportareDuplicataException();
      rethrow;
    }
  });

  @override
  Future<bool> aRaportat({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
  }) => _ruleaza(() async {
    final id = int.tryParse(idContinut);
    if (id == null) return false;
    final r = await _client
        .from('raportari')
        .select('id')
        .eq('id_utilizator', _idUtilizator)
        .eq('tip_continut', tip.name)
        .eq(coloanaContinut(tip), id)
        .maybeSingle();
    return r != null;
  });
}
