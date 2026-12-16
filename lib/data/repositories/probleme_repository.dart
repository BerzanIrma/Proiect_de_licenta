import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/core/utils/id_nou.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository_supabase.dart';
import 'package:asistenta_casnica/data/repositories/recompense_repository.dart';
import 'package:asistenta_casnica/data/servicii/supabase_conexiune.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

class ProblemaNegasitaException implements Exception {
  final String id;
  const ProblemaNegasitaException(this.id);
  @override
  String toString() => 'Problema cu id-ul $id nu există.';
}

/// O operație cu problemele a eșuat; [mesaj] e gata de afișat în aplicație.
class ProblemeException implements Exception {
  final String mesaj;
  const ProblemeException(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Mesajul de afișat pentru o eroare a repository-ului: textul în română al
/// unei [ProblemeException], altfel [implicit].
String mesajEroare(Object e, String implicit) =>
    e is ProblemeException ? e.mesaj : implicit;

/// Utilizatorul a raportat deja acest conținut.
class RaportareDuplicataException implements Exception {
  const RaportareDuplicataException();
  @override
  String toString() => tx.raportareDejaContinut;
}

/// Problemele, fotografiile lor și raportările. Ecranele folosesc doar
/// aceste metode și nu știu unde stau datele.
///
/// `ProblemeRepository()` alege varianta: [ProblemeRepositorySupabase] când
/// Supabase e conectat, altfel [ProblemeRepositoryLocal] (și în teste).
abstract class ProblemeRepository {
  /// Lungimea maximă a textului opțional dintr-o raportare.
  static const textRaportareMax = 500;

  factory ProblemeRepository({
    Future<Directory> Function()? folderAplicatie,
    RecompenseRepositoryLocal? recompense,
  }) {
    if (supabaseInitializat) return ProblemeRepositorySupabase();
    return ProblemeRepositoryLocal(
      folderAplicatie: folderAplicatie,
      recompense: recompense,
    );
  }

  /// Salvează o problemă nouă și o întoarce așa cum a fost salvată (cu id).
  Future<Problema> adauga(Problema problema, {List<String> fotografii});

  /// Problemele pe care utilizatorul curent are voie să le vadă.
  Future<List<Problema>> toate();

  /// Problema cu [id], dacă utilizatorul curent are voie să o vadă; null
  /// dacă nu există (de exemplu ștearsă definitiv sau ascunsă).
  Future<Problema?> gaseste(String id);

  /// Înlocuiește problema cu același id. Aruncă [ProblemaNegasitaException]
  /// dacă nu există.
  Future<Problema> modifica(Problema problema, {List<String>? fotografii});

  /// Marchează ca rezolvată o problemă publicată.
  Future<Problema> marcheazaRezolvata(String id);

  /// Ștergere logică: problema nu mai apare în liste.
  Future<Problema> elimina(String id);

  /// Ștergere definitivă (pentru curățenie).
  Future<void> sterge(String id);

  /// De unde se afișează o fotografie din [Problema.fotografii]: adresa
  /// web (pe server) sau calea fișierului de pe telefon.
  Future<String> sursaFotografie(String cale);

  Future<Raportare> raporteaza({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
    required MotivRaportare motiv,
    String? text,
  });

  Future<bool> aRaportat({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
  });
}

/// Păstrează problemele local (pe dispozitiv), în SharedPreferences, ca JSON.
class ProblemeRepositoryLocal implements ProblemeRepository {
  static const _kProbleme = 'probleme';
  static const _kRaportari = 'raportari';
  static const _folderFotografii = 'fotografii';

  /// Folderul aplicației în care se copiază fotografiile. În teste se
  /// înlocuiește cu un folder temporar.
  final Future<Directory> Function() _folderAplicatie;

  final RecompenseRepositoryLocal _recompense;

  ProblemeRepositoryLocal({
    Future<Directory> Function()? folderAplicatie,
    RecompenseRepositoryLocal? recompense,
  }) : _folderAplicatie = folderAplicatie ?? getApplicationDocumentsDirectory,
       _recompense = recompense ?? RecompenseRepositoryLocal();

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Problema>> _citeste() async {
    final raw = (await _prefs).getString(_kProbleme);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Problema.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _scrie(List<Problema> probleme) async {
    await (await _prefs).setString(
      _kProbleme,
      jsonEncode(probleme.map((p) => p.toJson()).toList()),
    );
  }

  /// Salvează o problemă nouă. Id-ul primit este ignorat: repository-ul
  /// generează unul nou și întoarce problema așa cum a fost salvată.
  ///
  /// [fotografii] sunt căi către fișiere temporare (de la cameră sau galerie).
  /// Se copiază în folderul aplicației, iar problema păstrează căile relative,
  /// pentru că pe iOS calea completă a folderului se schimbă la actualizări.
  /// Dacă ceva eșuează, fișierele deja copiate se șterg și problema nu se
  /// salvează.
  @override
  Future<Problema> adauga(
    Problema problema, {
    List<String> fotografii = const [],
  }) async {
    final id = idNou();
    try {
      final relative = await copiazaFotografii(id, fotografii);
      final probleme = await _citeste();
      final noua = problema.copyWith(id: id, fotografii: relative);
      probleme.add(noua);
      await _scrie(probleme);
      return noua;
    } catch (_) {
      await stergeFotografiile(id);
      rethrow;
    }
  }

  /// Copiază fotografiile temporare ale problemei [id] în folderul aplicației
  /// și întoarce căile relative. Dacă o copiere eșuează, fișierele copiate
  /// rămân: cel care apelează le șterge cu [stergeFotografiile].
  Future<List<String>> copiazaFotografii(
    String id,
    List<String> fotografii,
  ) async {
    final relative = <String>[];
    if (fotografii.isEmpty) return relative;
    final baza = await _folderAplicatie();
    await Directory('${baza.path}/$_folderFotografii/$id')
        .create(recursive: true);
    for (var i = 0; i < fotografii.length; i++) {
      final rel = '$_folderFotografii/$id/${i + 1}${_extensie(fotografii[i])}';
      await File(fotografii[i]).copy('${baza.path}/$rel');
      relative.add(rel);
    }
    return relative;
  }

  static String _extensie(String cale) {
    final nume = cale.split(Platform.pathSeparator).last.split('/').last;
    final punct = nume.lastIndexOf('.');
    return punct > 0 ? nume.substring(punct).toLowerCase() : '.jpg';
  }

  /// Fișierul de pe disc pentru o cale salvată în [Problema.fotografii].
  Future<File> fisierFotografie(String caleRelativa) async =>
      File('${(await _folderAplicatie()).path}/$caleRelativa');

  @override
  Future<String> sursaFotografie(String cale) async =>
      (await fisierFotografie(cale)).path;

  /// Șterge folderul cu fotografiile problemei [id], dacă există.
  Future<void> stergeFotografiile(String id) async {
    try {
      final folder = Directory(
        '${(await _folderAplicatie()).path}/$_folderFotografii/$id',
      );
      if (await folder.exists()) await folder.delete(recursive: true);
    } catch (_) {
      // Fișierele rămase nu împiedică ștergerea problemei.
    }
  }

  /// Toate problemele salvate, în ordinea în care au fost adăugate.
  @override
  Future<List<Problema>> toate() => _citeste();

  @override
  Future<Problema?> gaseste(String id) async =>
      (await toate()).where((p) => p.id == id).firstOrNull;

  /// Înlocuiește problema cu același id. Aruncă [ProblemaNegasitaException]
  /// dacă nu există. Întoarce problema așa cum a fost salvată. Pentru
  /// [fotografii], vezi [inlocuiesteFotografii].
  @override
  Future<Problema> modifica(
    Problema problema, {
    List<String>? fotografii,
  }) async {
    final probleme = await _citeste();
    final i = probleme.indexWhere((p) => p.id == problema.id);
    if (i == -1) throw ProblemaNegasitaException(problema.id);
    return inlocuiesteFotografii(
      problema.id,
      vechi: probleme[i].fotografii,
      fotografii: fotografii,
      salveaza: (finale) async {
        final p = fotografii == null
            ? problema
            : problema.copyWith(fotografii: finale);
        probleme[i] = p;
        await _scrie(probleme);
        return p;
      },
    );
  }

  /// Schimbă fotografiile problemei [id] din [vechi] în [fotografii] și
  /// apelează [salveaza] cu lista finală de căi relative.
  ///
  /// Fără [fotografii], rămân cele vechi. Cu [fotografii], lista e cea finală:
  /// căile deja salvate rămân, căile temporare (poze noi) se copiază, iar
  /// pozele scoase din listă se șterg după salvare. Dacă o copiere sau
  /// salvarea eșuează, pozele noi se șterg și cele vechi rămân.
  Future<T> inlocuiesteFotografii<T>(
    String id, {
    required List<String> vechi,
    required List<String>? fotografii,
    required Future<T> Function(List<String> finale) salveaza,
  }) async {
    if (fotografii == null) return salveaza(vechi);
    if (fotografii.every(vechi.contains) && vechi.every(fotografii.contains)) {
      // Pozele nu se schimbă (eventual doar ordinea): nu atingem discul.
      return salveaza(fotografii);
    }

    final baza = await _folderAplicatie();
    final copiate = <String>[];
    final finale = <String>[];
    try {
      final marca = DateTime.now().microsecondsSinceEpoch;
      for (final (n, cale) in fotografii.indexed) {
        if (vechi.contains(cale)) {
          finale.add(cale);
          continue;
        }
        final rel = '$_folderFotografii/$id/$marca-${n + 1}${_extensie(cale)}';
        await Directory('${baza.path}/$_folderFotografii/$id')
            .create(recursive: true);
        await File(cale).copy('${baza.path}/$rel');
        copiate.add(rel);
        finale.add(rel);
      }
      final rezultat = await salveaza(finale);
      for (final rel in vechi.where((c) => !finale.contains(c))) {
        await _stergeFisier(baza, rel);
      }
      return rezultat;
    } catch (_) {
      for (final rel in copiate) {
        await _stergeFisier(baza, rel);
      }
      rethrow;
    }
  }

  static Future<void> _stergeFisier(Directory baza, String rel) async {
    try {
      final f = File('${baza.path}/$rel');
      if (await f.exists()) await f.delete();
    } catch (_) {
      // Un fișier rămas pe disc nu strică datele problemei.
    }
  }

  /// Marchează ca rezolvată o problemă publicată și dă autorului punctele
  /// pentru asta (o singură dată pe problemă). Aruncă [StateError] dacă
  /// problema nu e publicată.
  @override
  Future<Problema> marcheazaRezolvata(String id) async {
    final p = (await _citeste()).where((p) => p.id == id).firstOrNull;
    if (p == null) throw ProblemaNegasitaException(id);
    if (p.stare != StareProblema.publicata) {
      throw StateError('Doar o problemă publicată poate fi marcată rezolvată.');
    }
    final rezolvata = await modifica(
      p.copyWith(stare: StareProblema.rezolvata),
    );
    await _recompense.pentruProblemaRezolvata(
      autorProblemei: p.idAutor,
      idProblema: id,
    );
    return rezolvata;
  }

  /// Ștergere logică: problema trece în starea „eliminată” și nu mai apare
  /// în liste, dar datele și fotografiile rămân.
  @override
  Future<Problema> elimina(String id) async {
    final p = (await _citeste()).where((p) => p.id == id).firstOrNull;
    if (p == null) throw ProblemaNegasitaException(id);
    return modifica(p.copyWith(stare: StareProblema.eliminata));
  }

  /// Șterge definitiv problema cu id-ul dat (și pozele ei). Ecranele folosesc
  /// [elimina]; aceasta rămâne pentru curățenie. Aruncă [ProblemaNegasitaException]
  /// dacă nu există.
  @override
  Future<void> sterge(String id) async {
    final probleme = await _citeste();
    final inainte = probleme.length;
    probleme.removeWhere((p) => p.id == id);
    if (probleme.length == inainte) throw ProblemaNegasitaException(id);
    await _scrie(probleme);
    await stergeFotografiile(id);
  }

  // ---- Raportări ----

  Future<List<Raportare>> _citesteRaportari() async {
    final raw = (await _prefs).getString(_kRaportari);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Raportare.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _scrieRaportari(List<Raportare> raportari) async {
    await (await _prefs).setString(
      _kRaportari,
      jsonEncode(raportari.map((r) => r.toJson()).toList()),
    );
  }

  /// Salvează raportarea unei probleme, soluții sau a unui comentariu, în
  /// starea „în așteptare”. Aruncă [RaportareDuplicataException] dacă
  /// utilizatorul a raportat deja același conținut. Textul gol devine null.
  @override
  Future<Raportare> raporteaza({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
    required MotivRaportare motiv,
    String? text,
  }) async {
    final raportari = await _citesteRaportari();
    if (raportari.any(
      (r) =>
          r.tip == tip &&
          r.idContinut == idContinut &&
          r.idUtilizator == idUtilizator,
    )) {
      throw const RaportareDuplicataException();
    }
    final curat = text?.trim() ?? '';
    final noua = Raportare(
      id: idNou(),
      tip: tip,
      idContinut: idContinut,
      idUtilizator: idUtilizator,
      motiv: motiv,
      text: curat.isEmpty
          ? null
          : curat.length > ProblemeRepository.textRaportareMax
          ? curat.substring(0, ProblemeRepository.textRaportareMax)
          : curat,
      data: DateTime.now(),
    );
    raportari.add(noua);
    await _scrieRaportari(raportari);
    return noua;
  }

  /// true dacă utilizatorul a raportat deja conținutul dat.
  @override
  Future<bool> aRaportat({
    required TipContinut tip,
    required String idContinut,
    required String idUtilizator,
  }) async => (await _citesteRaportari()).any(
    (r) =>
        r.tip == tip &&
        r.idContinut == idContinut &&
        r.idUtilizator == idUtilizator,
  );

  /// Toate raportările, opțional doar cele cu starea [stare], cele mai noi
  /// primele.
  Future<List<Raportare>> raportari({StareRaportare? stare}) async =>
      (await _citesteRaportari())
          .where((r) => stare == null || r.stare == stare)
          .toList()
        ..sort((a, b) => b.data.compareTo(a.data));

  /// Decizia administratorului pentru raportarea [id]: o aplică tuturor
  /// raportărilor în examinare ale aceluiași conținut și le întoarce. Aruncă
  /// [StateError] dacă raportarea nu există sau e deja rezolvată.
  Future<List<Raportare>> decideRaportarea(
    String id,
    DecizieModerare decizie,
    String motiv,
  ) async {
    final raportari = await _citesteRaportari();
    final r = raportari.where((x) => x.id == id).firstOrNull;
    if (r == null) throw StateError('Raportarea cu id-ul $id nu există.');
    if (r.stare.rezolvata) {
      throw StateError('Raportarea a fost deja rezolvată.');
    }
    final acum = DateTime.now();
    final rezolvate = <Raportare>[];
    for (final (i, x) in raportari.indexed) {
      if (x.stare.rezolvata || x.tip != r.tip || x.idContinut != r.idContinut) {
        continue;
      }
      raportari[i] = x.copyWith(
        stare: decizie == DecizieModerare.pastrata
            ? StareRaportare.respinsa
            : StareRaportare.acceptata,
        decizie: decizie,
        motivDecizie: motiv,
        dataDecizie: acum,
      );
      rezolvate.add(raportari[i]);
    }
    await _scrieRaportari(raportari);
    return rezolvate;
  }
}
