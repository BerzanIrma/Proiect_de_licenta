import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/comentariu.dart';
import '../models/solutie.dart';
import '../models/vot.dart';
import 'id_nou.dart';

/// Regulile pentru textul soluțiilor și al comentariilor.
class ValidariSolutie {
  static const solutieMin = 10, solutieMax = 2000;
  static const comentariuMin = 1, comentariuMax = 1000;

  static String? solutie(String? v) {
    final n = v?.trim().length ?? 0;
    if (n == 0) return 'Scrie o soluție.';
    if (n < solutieMin) {
      return 'Soluția trebuie să aibă cel puțin $solutieMin caractere.';
    }
    if (n > solutieMax) {
      return 'Soluția poate avea cel mult $solutieMax de caractere.';
    }
    return null;
  }

  static String? comentariu(String? v) {
    final n = v?.trim().length ?? 0;
    if (n < comentariuMin) return 'Scrie un comentariu.';
    if (n > comentariuMax) {
      return 'Comentariul poate avea cel mult $comentariuMax de caractere.';
    }
    return null;
  }
}

/// Textul nu respectă regulile din [ValidariSolutie].
class TextInvalidException implements Exception {
  final String mesaj;
  const TextInvalidException(this.mesaj);
  @override
  String toString() => mesaj;
}

class ElementNegasitException implements Exception {
  final String id;
  const ElementNegasitException(this.id);
  @override
  String toString() => 'Elementul cu id-ul $id nu există.';
}

/// Păstrează soluțiile și comentariile local (pe dispozitiv), în
/// SharedPreferences, ca JSON. Ștergerile sunt logice: elementele șterse nu
/// mai sunt întoarse de metodele de citire, dar datele rămân.
/// Când trecem la Supabase, înlocuim doar această clasă, cu aceleași metode.
class SolutiiRepository {
  static const _kSolutii = 'solutii';
  static const _kComentarii = 'comentarii';
  static const _kVoturi = 'voturi';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<T>> _citeste<T>(String cheie, T Function(Map<String, dynamic>) din) async {
    final raw = (await _prefs).getString(cheie);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => din(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _scrie(String cheie, Iterable<Map<String, dynamic>> lista) async =>
      (await _prefs).setString(cheie, jsonEncode(lista.toList()));

  Future<void> _scrieSolutii(List<Solutie> l) =>
      _scrie(_kSolutii, l.map((s) => s.toJson()));
  Future<void> _scrieComentarii(List<Comentariu> l) =>
      _scrie(_kComentarii, l.map((c) => c.toJson()));

  Future<List<Solutie>> _solutii() => _citeste(_kSolutii, Solutie.fromJson);
  Future<List<Comentariu>> _comentarii() => _citeste(_kComentarii, Comentariu.fromJson);
  Future<List<Vot>> _voturi() => _citeste(_kVoturi, Vot.fromJson);

  static String _verifica(String text, String? Function(String?) regula) {
    final eroare = regula(text);
    if (eroare != null) throw TextInvalidException(eroare);
    return text.trim();
  }

  // ---- Soluții ----

  /// Numărul de soluții nesterse pentru fiecare problemă: id problemă -> număr.
  /// Problemele fără soluții lipsesc din rezultat.
  Future<Map<String, int>> numarPeProbleme() async {
    final numar = <String, int>{};
    for (final s in await _solutii()) {
      if (!s.stearsa) numar[s.idProblema] = (numar[s.idProblema] ?? 0) + 1;
    }
    return numar;
  }

  /// Soluțiile nesterse ale unei probleme, de la cea mai veche.
  Future<List<Solutie>> solutiiPentru(String idProblema) async =>
      (await _solutii()).where((s) => s.idProblema == idProblema && !s.stearsa).toList()
        ..sort((a, b) => a.data.compareTo(b.data));

  /// Aruncă [TextInvalidException] dacă textul nu respectă regulile.
  Future<Solutie> adaugaSolutie({
    required String idProblema,
    required String idAutor,
    required String text,
  }) async {
    final s = Solutie(
      id: idNou(),
      idProblema: idProblema,
      idAutor: idAutor,
      text: _verifica(text, ValidariSolutie.solutie),
      data: DateTime.now(),
    );
    await _scrieSolutii([...await _solutii(), s]);
    return s;
  }

  Future<Solutie> _inlocuiesteSolutie(String id, Solutie Function(Solutie) schimba) async {
    final toate = await _solutii();
    final i = toate.indexWhere((s) => s.id == id && !s.stearsa);
    if (i == -1) throw ElementNegasitException(id);
    toate[i] = schimba(toate[i]);
    await _scrieSolutii(toate);
    return toate[i];
  }

  /// Schimbă textul și notează data modificării.
  Future<Solutie> modificaSolutie(String id, String text) async {
    final curat = _verifica(text, ValidariSolutie.solutie);
    return _inlocuiesteSolutie(
        id, (s) => s.copyWith(text: curat, dataModificarii: DateTime.now()));
  }

  /// Ștergere logică. Comentariile soluției nu mai apar nici ele.
  Future<void> stergeSolutie(String id) =>
      _inlocuiesteSolutie(id, (s) => s.copyWith(stearsa: true));

  // ---- Comentarii ----

  /// Comentariile nesterse ale unei soluții, de la cel mai vechi.
  Future<List<Comentariu>> comentariiPentru(String idSolutie) async =>
      (await _comentarii()).where((c) => c.idSolutie == idSolutie && !c.sters).toList()
        ..sort((a, b) => a.data.compareTo(b.data));

  /// Aruncă [TextInvalidException] dacă textul nu respectă regulile și
  /// [ElementNegasitException] dacă soluția nu există (sau e ștearsă).
  Future<Comentariu> adaugaComentariu({
    required String idSolutie,
    required String idAutor,
    required String text,
  }) async {
    final curat = _verifica(text, ValidariSolutie.comentariu);
    if (!(await _solutii()).any((s) => s.id == idSolutie && !s.stearsa)) {
      throw ElementNegasitException(idSolutie);
    }
    final c = Comentariu(
      id: idNou(),
      idSolutie: idSolutie,
      idAutor: idAutor,
      text: curat,
      data: DateTime.now(),
    );
    await _scrieComentarii([...await _comentarii(), c]);
    return c;
  }

  /// Ștergere logică.
  Future<void> stergeComentariu(String id) async {
    final toate = await _comentarii();
    final i = toate.indexWhere((c) => c.id == id && !c.sters);
    if (i == -1) throw ElementNegasitException(id);
    toate[i] = toate[i].copyWith(sters: true);
    await _scrieComentarii(toate);
  }

  // ---- Voturi (like / dislike) ----

  /// Votează o soluție sau un comentariu. Același vot a doua oară îl retrage;
  /// votul opus îl înlocuiește. Întoarce votul rămas (null dacă a fost retras).
  /// Aruncă [ElementNegasitException] dacă ținta nu există sau e ștearsă și
  /// [VotPropriuException] dacă utilizatorul e autorul ei.
  Future<bool?> voteaza({
    required TipTinta tip,
    required String idTinta,
    required String idUtilizator,
    required bool like,
  }) async {
    final String? autor = switch (tip) {
      TipTinta.solutie =>
        (await _solutii()).where((s) => s.id == idTinta && !s.stearsa).firstOrNull?.idAutor,
      TipTinta.comentariu =>
        (await _comentarii()).where((c) => c.id == idTinta && !c.sters).firstOrNull?.idAutor,
    };
    if (autor == null) throw ElementNegasitException(idTinta);
    if (autor == idUtilizator) throw const VotPropriuException();

    final voturi = await _voturi();
    final i = voturi.indexWhere(
        (v) => v.tip == tip && v.idTinta == idTinta && v.idUtilizator == idUtilizator);
    final bool? rezultat;
    if (i != -1 && voturi[i].like == like) {
      voturi.removeAt(i);
      rezultat = null;
    } else {
      final vot = Vot(tip: tip, idTinta: idTinta, idUtilizator: idUtilizator, like: like);
      if (i == -1) {
        voturi.add(vot);
      } else {
        voturi[i] = vot;
      }
      rezultat = like;
    }
    await _scrie(_kVoturi, voturi.map((v) => v.toJson()));
    return rezultat;
  }

  /// Rezumatul voturilor pentru fiecare țintă din [ids], văzut de
  /// [idUtilizator]. Țintele fără voturi primesc [RezumatVoturi.gol].
  Future<Map<String, RezumatVoturi>> voturiPentru(
    TipTinta tip,
    Iterable<String> ids,
    String? idUtilizator,
  ) async {
    final cautate = ids.toSet();
    final likes = <String, int>{}, dislikes = <String, int>{};
    final aleMele = <String, bool>{};
    for (final v in await _voturi()) {
      if (v.tip != tip || !cautate.contains(v.idTinta)) continue;
      final m = v.like ? likes : dislikes;
      m[v.idTinta] = (m[v.idTinta] ?? 0) + 1;
      if (v.idUtilizator == idUtilizator) aleMele[v.idTinta] = v.like;
    }
    return {
      for (final id in cautate)
        id: RezumatVoturi(
          likes: likes[id] ?? 0,
          dislikes: dislikes[id] ?? 0,
          votulMeu: aleMele[id],
        ),
    };
  }
}

/// Autorul nu își poate vota propria soluție sau propriul comentariu.
class VotPropriuException implements Exception {
  const VotPropriuException();
  @override
  String toString() => 'Nu îți poți vota propriul conținut.';
}
