import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/core/utils/id_nou.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/recompense_repository.dart';

/// Mesajele de eroare pentru probleme, afișate în aplicație.
abstract final class MesajeProbleme {
  static const faraInternet =
      'Nu există conexiune la internet. Verifică rețeaua și încearcă din nou.';
  static const neautentificat =
      'Trebuie să fii autentificat ca să faci asta. Conectează-te din nou.';
  static const sesiuneExpirata =
      'Sesiunea a expirat. Deconectează-te și autentifică-te din nou.';
  static const faraDrept = 'Nu ai dreptul să faci această modificare.';
  static const textInvalid =
      'Titlul trebuie să aibă între 5 și 100 de caractere, iar descrierea '
      'între 20 și 2000.';
  static const categorieLipsa =
      'Categoria aleasă nu există pe server. Închide formularul, deschide-l '
      'din nou și alege iar categoria.';
  static const legaturaLipsa =
      'Categoria sau contul tău nu există pe server. Încearcă din nou.';
  static const serverNepregatit =
      'Baza de date nu este pregătită pentru probleme. Încearcă mai târziu.';
  static const server =
      'Serverul nu a putut procesa cererea. Încearcă din nou.';
  static const necunoscuta = 'A apărut o eroare. Încearcă din nou.';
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

/// Coloanele citite pentru o problemă, cu numele autorului din „profiluri”.
const coloaneProblema =
    'id, titlu, descriere, nivel_urgenta, stare, id_autor, id_categorie, '
    'data_publicare, stearsa_la, profiluri(nume)';

/// O problemă din rândul citit din tabelul „probleme” (cu [coloaneProblema]).
/// O problemă ștearsă de autor (`stearsa_la` completat) apare ca „eliminată”.
Problema problemaDinRand(
  Map<String, dynamic> r, {
  List<String> fotografii = const [],
}) {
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
    fotografii: fotografii,
    numeAutor: (r['profiluri'] as Map?)?['nume'] as String?,
  );
}

/// Câmpurile de conținut ale problemei, pentru „insert” și „update”.
/// Aruncă [ProblemeException] dacă categoria nu există pe server.
Map<String, dynamic> continutPentruServer(Problema p) {
  final idCategorie = idServerCategorie(p.idCategorie);
  if (idCategorie == null) {
    throw const ProblemeException(MesajeProbleme.categorieLipsa);
  }
  return {
    'titlu': p.titlu,
    'descriere': p.descriere,
    'nivel_urgenta': p.urgenta.name,
    'id_categorie': idCategorie,
  };
}

/// Traduce o eroare de la Supabase sau de rețea într-un mesaj în română.
ProblemeException traduceEroareaProbleme(Object e) {
  if (e is ProblemeException) return e;
  if (e is SocketException ||
      e is TimeoutException ||
      e.toString().contains('ClientException') ||
      e.toString().contains('Failed host lookup')) {
    return const ProblemeException(MesajeProbleme.faraInternet);
  }
  if (e is sb.PostgrestException) {
    final mesaj = switch (e.code) {
      // Rândul nu trece de politicile RLS sau lipsesc drepturile pe tabel.
      '42501' => MesajeProbleme.faraDrept,
      // Mesajele trigger-elor din schema.sql sunt deja în română.
      'P0001' => e.message,
      '23514' => MesajeProbleme.textInvalid,
      '23503' => MesajeProbleme.legaturaLipsa,
      'PGRST301' || 'PGRST303' => MesajeProbleme.sesiuneExpirata,
      '42P01' || 'PGRST205' || '42703' => MesajeProbleme.serverNepregatit,
      _ => null,
    };
    if (mesaj != null) return ProblemeException(mesaj);
    debugPrint('Eroare Supabase netradusă (probleme): ${e.code} ${e.message}');
    return const ProblemeException(MesajeProbleme.server);
  }
  debugPrint('Eroare netradusă (probleme): $e');
  return const ProblemeException(MesajeProbleme.necunoscuta);
}

/// Citește categoriile din tabelul „categorii” și le pune în lista folosită
/// de ecrane. Fără internet rămân categoriile implicite.
Future<void> incarcaCategoriileDinServer({sb.SupabaseClient? client}) async {
  try {
    final randuri = await (client ?? sb.Supabase.instance.client)
        .from('categorii')
        .select('id, denumire')
        .order('id');
    actualizeazaCategorii(randuri);
  } catch (e) {
    debugPrint('Categoriile nu au putut fi citite din baza de date: $e');
  }
}

/// Problemele stau în Supabase (tabelul „probleme”); fotografiile și
/// raportările rămân deocamdată pe dispozitiv, prin [ProblemeRepositoryLocal].
///
/// Ce vede fiecare hotărăsc politicile RLS din schema.sql: oricine vede
/// problemele publicate sau rezolvate, neșterse; autorul își vede toate
/// problemele; administratorul le vede pe toate.
class ProblemeRepositorySupabase implements ProblemeRepository {
  /// Fotografiile problemelor de pe server: id problemă → căi relative.
  static const _kFotografii = 'probleme_server_fotografii';

  final sb.SupabaseClient? _clientDat;
  final ProblemeRepositoryLocal _peDispozitiv;
  final RecompenseRepository _recompense;

  ProblemeRepositorySupabase({
    required ProblemeRepositoryLocal local,
    sb.SupabaseClient? client,
    RecompenseRepository? recompense,
  }) : _peDispozitiv = local,
       _clientDat = client,
       _recompense = recompense ?? RecompenseRepository();

  sb.SupabaseClient get _client => _clientDat ?? sb.Supabase.instance.client;

  sb.SupabaseQueryBuilder get _tabel => _client.from('probleme');

  String get _idUtilizator {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const ProblemeException(MesajeProbleme.neautentificat);
    }
    return id;
  }

  Future<T> _ruleaza<T>(Future<T> Function() operatie) async {
    try {
      return await operatie();
    } on ProblemaNegasitaException {
      rethrow;
    } on StateError {
      rethrow;
    } catch (e) {
      throw traduceEroareaProbleme(e);
    }
  }

  Future<void> _asiguraCategorii() async {
    if (!categoriiDinServer) {
      await incarcaCategoriileDinServer(client: _client);
    }
  }

  static int _idNumeric(String id) =>
      int.tryParse(id) ?? (throw ProblemaNegasitaException(id));

  // ---- Fotografii (locale) ----

  Future<Map<String, List<String>>> _fotografii() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kFotografii);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map(
      (k, v) => MapEntry(k as String, (v as List).cast<String>()),
    );
  }

  Future<void> _salveazaFotografii(String id, List<String>? cai) async {
    final toate = await _fotografii();
    if (cai == null || cai.isEmpty) {
      toate.remove(id);
    } else {
      toate[id] = cai;
    }
    await (await SharedPreferences.getInstance()).setString(
      _kFotografii,
      jsonEncode(toate),
    );
  }

  // ---- Citire ----

  Future<Problema> _citesteUna(String id) async {
    final r = await _tabel
        .select(coloaneProblema)
        .eq('id', _idNumeric(id))
        .maybeSingle();
    if (r == null) throw ProblemaNegasitaException(id);
    return problemaDinRand(
      r,
      fotografii: (await _fotografii())[id] ?? const [],
    );
  }

  @override
  Future<List<Problema>> toate() => _ruleaza(() async {
    await _asiguraCategorii();
    final randuri = await _tabel.select(coloaneProblema).order('creata_la');
    final fotografii = await _fotografii();
    return [
      for (final r in randuri)
        problemaDinRand(r, fotografii: fotografii['${r['id']}'] ?? const []),
    ];
  });

  // ---- Scriere ----

  /// Publică problema cu autorul = utilizatorul conectat. Fotografiile se
  /// copiază întâi pe dispozitiv; dacă salvarea pe server eșuează, se șterg.
  @override
  Future<Problema> adauga(
    Problema problema, {
    List<String> fotografii = const [],
  }) => _ruleaza(() async {
    final idAutor = _idUtilizator;
    await _asiguraCategorii();
    final continut = continutPentruServer(problema);
    final folder = idNou();
    List<String> relative = const [];
    try {
      relative = await _peDispozitiv.copiazaFotografii(folder, fotografii);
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
          .select(coloaneProblema)
          .single();
      final id = '${r['id']}';
      await _salveazaFotografii(id, relative);
      return problemaDinRand(r, fotografii: relative);
    } catch (_) {
      await _peDispozitiv.stergeFotografiile(folder);
      rethrow;
    }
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

  @override
  Future<Problema> modifica(Problema problema, {List<String>? fotografii}) =>
      _ruleaza(() async {
        await _asiguraCategorii();
        final actuala = await _citesteUna(problema.id);
        return _peDispozitiv.inlocuiesteFotografii(
          problema.id,
          vechi: actuala.fotografii,
          fotografii: fotografii,
          salveaza: (finale) async {
            await _salveaza(actuala, problema);
            await _salveazaFotografii(problema.id, finale);
            return _citesteUna(problema.id);
          },
        );
      });

  @override
  Future<Problema> marcheazaRezolvata(String id) => _ruleaza(() async {
    final p = await _citesteUna(id);
    if (p.stare != StareProblema.publicata) {
      throw StateError('Doar o problemă publicată poate fi marcată rezolvată.');
    }
    // Punctele pe server le acordă trigger-ul; cele din aplicație rămân
    // deocamdată locale.
    await _actualizeaza(id, {'stare': stareServer(StareProblema.rezolvata)});
    await _recompense.pentruProblemaRezolvata(
      autorProblemei: p.idAutor,
      idProblema: id,
    );
    return _citesteUna(id);
  });

  /// Autorul își șterge problema prin `stearsa_la` (ștergere logică din
  /// schemă); administratorul o trece în starea „eliminată”.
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

  @override
  Future<void> sterge(String id) => _ruleaza(() async {
    final r = await _tabel.delete().eq('id', _idNumeric(id)).select('id');
    if (r.isEmpty) throw ProblemaNegasitaException(id);
    await _salveazaFotografii(id, null);
  });

  // ---- Pe dispozitiv ----

  @override
  Future<File> fisierFotografie(String caleRelativa) =>
      _peDispozitiv.fisierFotografie(caleRelativa);

  @override
  Future<Raportare> raporteaza({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
    required MotivRaportare motiv,
    String? text,
  }) => _peDispozitiv.raporteaza(
    tip: tip,
    idContinut: idContinut,
    idUtilizator: idUtilizator,
    motiv: motiv,
    text: text,
  );

  @override
  Future<bool> aRaportat({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
  }) => _peDispozitiv.aRaportat(
    tip: tip,
    idContinut: idContinut,
    idUtilizator: idUtilizator,
  );

  @override
  Future<List<Raportare>> raportari({StareRaportare? stare}) =>
      _peDispozitiv.raportari(stare: stare);

  @override
  Future<Raportare> rezolvaRaportarea(String id) =>
      _peDispozitiv.rezolvaRaportarea(id);
}
