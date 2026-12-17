/// O zi din graficul „probleme noi pe zi”.
class ZiStatistica {
  final DateTime zi;
  final int numar;
  const ZiStatistica(this.zi, this.numar);
}

/// Problemele dintr-o categorie (și cele ascunse).
class CategorieStatistica {
  final int? id;
  final String? cod;
  final String denumire;
  final String? denumireRu;
  final bool activa;
  final int numar;
  const CategorieStatistica({
    this.id,
    this.cod,
    required this.denumire,
    this.denumireRu,
    this.activa = true,
    required this.numar,
  });
}

/// Caracterele trimise către DeepL din limita globală.
class TraduceriStatistica {
  final int folosite;
  final int plafon;
  const TraduceriStatistica({required this.folosite, required this.plafon});

  /// 0–1 (plafon 0 = plin).
  double get proportie =>
      plafon <= 0 ? 1 : (folosite / plafon).clamp(0, 1).toDouble();

  int get procent => (proportie * 100).round();

  /// Cât de aproape e de limită: sub 75% normal, apoi atenție, peste 90%
  /// risc.
  NivelTraduceri get nivel => proportie > 0.9
      ? NivelTraduceri.risc
      : proportie > 0.75
      ? NivelTraduceri.atentie
      : NivelTraduceri.normal;
}

enum NivelTraduceri { normal, atentie, risc }

/// Cifrele panoului administratorului (funcția statistici_admin() din
/// statistici_admin.sql). Doar numere, fără persoane. O cifră lipsă (null)
/// se afișează „–”.
class StatisticiAdmin {
  final int? utilizatoriTotal;
  final int? utilizatori7Zile;
  final int? problemeTotal;
  final int? problemePublicate;
  final int? problemeRezolvate;
  final int? problemeAscunseEliminate;
  final int? problemeSterseAutor;
  final int? probleme7Zile;
  final int? solutii;
  final int? comentarii;
  final int? evaluari;
  final int? raportariNerezolvate;
  final int? raportariRestante;
  final List<ZiStatistica> peZile;
  final List<CategorieStatistica> peCategorii;
  final TraduceriStatistica? traduceri;
  final DateTime? calculatLa;

  const StatisticiAdmin({
    this.utilizatoriTotal,
    this.utilizatori7Zile,
    this.problemeTotal,
    this.problemePublicate,
    this.problemeRezolvate,
    this.problemeAscunseEliminate,
    this.problemeSterseAutor,
    this.probleme7Zile,
    this.solutii,
    this.comentarii,
    this.evaluari,
    this.raportariNerezolvate,
    this.raportariRestante,
    this.peZile = const [],
    this.peCategorii = const [],
    this.traduceri,
    this.calculatLa,
  });

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  /// Din rezultatul jsonb al funcției; cheile lipsă devin null.
  factory StatisticiAdmin.fromJson(Map<String, dynamic> j) {
    final t = j['traduceri'];
    return StatisticiAdmin(
      utilizatoriTotal: _int(j['utilizatori_total']),
      utilizatori7Zile: _int(j['utilizatori_7_zile']),
      problemeTotal: _int(j['probleme_total']),
      problemePublicate: _int(j['probleme_publicate']),
      problemeRezolvate: _int(j['probleme_rezolvate']),
      problemeAscunseEliminate: _int(j['probleme_ascunse_eliminate']),
      problemeSterseAutor: _int(j['probleme_sterse_autor']),
      probleme7Zile: _int(j['probleme_7_zile']),
      solutii: _int(j['solutii']),
      comentarii: _int(j['comentarii']),
      evaluari: _int(j['evaluari']),
      raportariNerezolvate: _int(j['raportari_nerezolvate']),
      raportariRestante: _int(j['raportari_restante']),
      peZile: [
        for (final z in (j['probleme_pe_zile'] as List? ?? const []))
          if (z is Map)
            if (DateTime.tryParse('${z['zi']}') case final zi?)
              ZiStatistica(zi, _int(z['numar']) ?? 0),
      ],
      peCategorii: [
        for (final c in (j['probleme_pe_categorii'] as List? ?? const []))
          if (c is Map)
            CategorieStatistica(
              id: _int(c['id']),
              cod: c['cod'] as String?,
              denumire: '${c['denumire'] ?? ''}',
              denumireRu: c['denumire_ru'] as String?,
              activa: c['activa'] as bool? ?? true,
              numar: _int(c['numar']) ?? 0,
            ),
      ],
      traduceri: t is Map
          ? TraduceriStatistica(
              folosite: _int(t['caractere_folosite']) ?? 0,
              plafon: _int(t['plafon']) ?? 0,
            )
          : null,
      calculatLa: DateTime.tryParse('${j['calculat_la'] ?? ''}'),
    );
  }
}
