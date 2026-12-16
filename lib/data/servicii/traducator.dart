import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';

/// De ce nu s-a putut traduce un text.
enum MotivEsecTraducere {
  /// Fără internet, funcția sau DeepL nu au răspuns, sesiune expirată.
  indisponibil,

  /// Utilizatorul a trecut azi de limita lui de caractere.
  limitaZilnica,

  /// S-a atins plafonul total de caractere al aplicației.
  plafon,
}

class TraducereException implements Exception {
  final MotivEsecTraducere motiv;
  const TraducereException(this.motiv);
  @override
  String toString() => 'TraducereException($motiv)';
}

/// Traducerea la cerere a textelor scrise de utilizatori. Implementarea
/// reală trimite textul funcției Supabase [numeFunctieTraducere] (DeepL);
/// testele
/// folosesc una falsă.
abstract class Traducator {
  /// Traduce [text] (cel mult [limitaBucata] caractere) în [tinta].
  /// Aruncă [TraducereException] dacă nu reușește.
  Future<String> traduce(String text, {required Limba tinta});
}

/// Traducătorul folosit de ecrane. Testele îl înlocuiesc cu unul fals.
Traducator traducatorImplicit = TraducatorSupabase();

/// Numele (adresa) funcției Edge de traducere în Supabase:
/// https://fjnvgyxuimkjtksokape.supabase.co/functions/v1/rapid-api.
///
/// Diferă de folderul `supabase/functions/traduce`, unde e codul ei: funcția
/// a fost publicată din panoul Supabase, care i-a dat adresa „rapid-api”
/// (numele afișat în panou este „traduce”). Adresa nu se poate schimba după
/// publicare, iar aplicația o apelează după adresă, nu după numele afișat.
const numeFunctieTraducere = 'rapid-api';

/// Cel mai lung text acceptat de funcția [numeFunctieTraducere] într-o
/// cerere.
const limitaBucata = 1000;

final _litereLatine = RegExp(r'[A-Za-zÀ-ɏ]');
final _litereChirilice = RegExp(r'[Ѐ-ӿ]');

/// Limba unui text după alfabet: mai multe litere chirilice decât latine
/// înseamnă rusă, altfel română. Fără litere (doar cifre, emoji): null.
Limba? limbaDupaAlfabet(String text) {
  final chirilice = _litereChirilice.allMatches(text).length;
  final latine = _litereLatine.allMatches(text).length;
  if (chirilice == 0 && latine == 0) return null;
  return chirilice > latine ? Limba.ru : Limba.ro;
}

/// O bucată de trimis la traducere și ce o desparte de următoarea.
typedef Bucata = ({String text, String separator});

/// Împarte [text] în bucăți de cel mult [max] caractere, de tradus separat
/// și de lipit la loc cu separatorii lor:
/// - fiecare paragraf (despărțit de un rând gol) e cel puțin o bucată, deci
///   titlul și descrierea unei probleme se traduc separat;
/// - un paragraf prea lung se taie la sfârșit de rând, apoi de propoziție,
///   apoi între cuvinte, iar un singur „cuvânt” uriaș, oriunde.
List<Bucata> imparteText(String text, {int max = limitaBucata}) {
  final paragrafe = text
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final bucati = <Bucata>[];
  for (var i = 0; i < paragrafe.length; i++) {
    final parti = _imparte(paragrafe[i], max, 0);
    final ultima = i == paragrafe.length - 1;
    bucati
      ..addAll(parti.take(parti.length - 1))
      ..add((text: parti.last.text, separator: ultima ? '' : '\n\n'));
  }
  return bucati;
}

/// Nivelurile de tăiere: rânduri, propoziții, cuvinte.
final _niveluri = <(RegExp, String)>[
  (RegExp(r'\n'), '\n'),
  (RegExp(r'(?<=[.!?…])\s+'), ' '),
  (RegExp(r'\s+'), ' '),
];

List<Bucata> _imparte(String text, int max, int nivel) {
  if (text.length <= max) return [(text: text, separator: '')];
  if (nivel == _niveluri.length) {
    // Fără spații: tăiat pe caractere întregi (nu în mijlocul unui emoji).
    final caractere = text.runes.toList();
    return [
      for (var i = 0; i < caractere.length; i += max)
        (
          text: String.fromCharCodes(
            caractere.sublist(i, (i + max).clamp(0, caractere.length)),
          ),
          separator: '',
        ),
    ];
  }
  final (re, lipici) = _niveluri[nivel];
  final unitati = text
      .split(re)
      .map((u) => u.trim())
      .where((u) => u.isNotEmpty)
      .toList();
  if (unitati.length <= 1) return _imparte(text, max, nivel + 1);

  final rezultat = <Bucata>[];
  var curenta = '';
  void inchide() {
    if (curenta.isEmpty) return;
    rezultat.add((text: curenta, separator: lipici));
    curenta = '';
  }

  for (final u in unitati) {
    if (u.length > max) {
      inchide();
      final parti = _imparte(u, max, nivel + 1);
      rezultat
        ..addAll(parti.take(parti.length - 1))
        ..add((text: parti.last.text, separator: lipici));
      continue;
    }
    final impreuna = curenta.isEmpty ? u : '$curenta$lipici$u';
    if (impreuna.length <= max) {
      curenta = impreuna;
    } else {
      inchide();
      curenta = u;
    }
  }
  inchide();
  final ultima = rezultat.removeLast();
  return rezultat..add((text: ultima.text, separator: ''));
}

/// Motivul unui răspuns de eroare al funcției [numeFunctieTraducere] (cod HTTP și
/// corpul JSON `{"eroare": "..."}`).
MotivEsecTraducere motivDinRaspuns(int status, Object? corp) {
  final cod = corp is Map ? corp['eroare'] : null;
  if (status == 429 && cod == 'limita_zilnica') {
    return MotivEsecTraducere.limitaZilnica;
  }
  if (status == 429 && cod == 'plafon') return MotivEsecTraducere.plafon;
  return MotivEsecTraducere.indisponibil;
}

/// Traducerea prin funcția Supabase [numeFunctieTraducere] (DeepL, cu cache în baza de
/// date). Sesiunea utilizatorului conectat se trimite automat; cheia DeepL
/// stă doar pe server.
class TraducatorSupabase implements Traducator {
  static const _limitaTimp = Duration(seconds: 25);

  @override
  Future<String> traduce(String text, {required Limba tinta}) async {
    try {
      final r = await Supabase.instance.client.functions
          .invoke(
            numeFunctieTraducere,
            body: {'text': text, 'tinta': tinta.name},
          )
          .timeout(_limitaTimp);
      final date = r.data;
      final traducere = date is Map ? date['traducere'] : null;
      if (r.status == 200 && traducere is String && traducere.isNotEmpty) {
        return traducere;
      }
      throw TraducereException(motivDinRaspuns(r.status, date));
    } on TraducereException {
      rethrow;
    } on FunctionException catch (e) {
      debugPrint('Traducerea a fost refuzată: ${e.status} ${e.details}');
      throw TraducereException(motivDinRaspuns(e.status, e.details));
    } catch (e) {
      // Fără internet, timp depășit, Supabase neinițializat.
      debugPrint('Traducerea nu este disponibilă: $e');
      throw const TraducereException(MotivEsecTraducere.indisponibil);
    }
  }
}
