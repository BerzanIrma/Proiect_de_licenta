import 'package:asistenta_casnica/data/models/raportare.dart';

/// Ce s-a întâmplat: tipul unui mesaj de sistem. Textul afișat vine din
/// fișierele de limbă (vezi `textMesaj`), nu din baza de date.
enum TipMesaj {
  /// Autorului: conținutul lui a fost ascuns.
  continutAscuns('continut_ascuns'),

  /// Autorului: conținutul lui a fost eliminat.
  continutEliminat('continut_eliminat'),

  /// Autorului: problema lui a fost restaurată.
  continutRestaurat('continut_restaurat'),

  /// Raportorului: conținutul raportat a fost ascuns sau eliminat.
  raportareRezolvataActiune('raportare_rezolvata_actiune'),

  /// Raportorului: conținutul raportat a fost păstrat.
  raportareRezolvataPastrata('raportare_rezolvata_pastrata');

  /// Numele din baza de date (tipul tip_mesaj).
  final String cod;
  const TipMesaj(this.cod);

  static TipMesaj? dinCod(Object? cod) {
    for (final t in values) {
      if (t.cod == cod) return t;
    }
    return null;
  }

  /// Mesaj pentru autorul conținutului (poate avea motiv).
  bool get pentruAutor => switch (this) {
    continutAscuns || continutEliminat || continutRestaurat => true,
    raportareRezolvataActiune || raportareRezolvataPastrata => false,
  };
}

/// Un mesaj de sistem pentru utilizatorul conectat.
class Mesaj {
  final String id;
  final TipMesaj tip;
  final TipContinut tipContinut;

  /// Titlul problemei în momentul mesajului.
  final String titluProblema;

  /// Motivul administratorului, în limba în care l-a scris; doar pentru
  /// mesajele către autor.
  final String? motiv;
  final DateTime creatLa;
  final DateTime? cititLa;

  const Mesaj({
    required this.id,
    required this.tip,
    required this.tipContinut,
    required this.titluProblema,
    this.motiv,
    required this.creatLa,
    this.cititLa,
  });

  bool get necitit => cititLa == null;

  Mesaj citit(DateTime la) => Mesaj(
    id: id,
    tip: tip,
    tipContinut: tipContinut,
    titluProblema: titluProblema,
    motiv: motiv,
    creatLa: creatLa,
    cititLa: cititLa ?? la,
  );

  /// Din rândul tabelului „mesaje” (sau din copia locală). Null dacă
  /// rândul are un tip necunoscut (o versiune mai nouă a bazei de date).
  static Mesaj? dinRand(Map<String, dynamic> r) {
    final tip = TipMesaj.dinCod(r['tip']);
    final tipContinut = TipContinut.values
        .where((t) => t.name == r['tip_continut'])
        .firstOrNull;
    if (tip == null || tipContinut == null) return null;
    final citit = r['citit_la'] as String?;
    final motiv = (r['motiv'] as String?)?.trim();
    return Mesaj(
      id: '${r['id']}',
      tip: tip,
      tipContinut: tipContinut,
      titluProblema: r['titlu_problema'] as String? ?? '',
      // Motivul se arată doar autorului, chiar dacă ar veni altfel.
      motiv: tip.pentruAutor && motiv != null && motiv.isNotEmpty
          ? motiv
          : null,
      creatLa: DateTime.parse(r['creat_la'] as String).toLocal(),
      cititLa: citit == null ? null : DateTime.parse(citit).toLocal(),
    );
  }

  Map<String, dynamic> inRand(String idDestinatar) => {
    'id': id,
    'id_destinatar': idDestinatar,
    'tip': tip.cod,
    'tip_continut': tipContinut.name,
    'titlu_problema': titluProblema,
    'motiv': motiv,
    'creat_la': creatLa.toUtc().toIso8601String(),
    'citit_la': cititLa?.toUtc().toIso8601String(),
  };
}
