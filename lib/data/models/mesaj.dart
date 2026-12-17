import 'package:asistenta_casnica/core/config/puncte.dart';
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
  raportareRezolvataPastrata('raportare_rezolvata_pastrata'),

  /// Administratorilor: s-a creat o raportare nouă.
  raportareNoua('raportare_noua'),

  /// Autorului problemei: a apărut o soluție (a altcuiva).
  solutieNoua('solutie_noua'),

  /// Autorului soluției: a apărut un comentariu (al altcuiva) la ea.
  comentariuNou('comentariu_nou'),

  /// Autorului problemei: a apărut un comentariu (al altcuiva) la o soluție
  /// a altcuiva de la problema lui.
  comentariuLaProblema('comentariu_la_problema'),

  /// Autorului soluției: o evaluare nouă (stele; la 4–5 stele și punctele
  /// câștigate și totalul de după acordare).
  evaluareNoua('evaluare_noua'),

  /// Utilizatorului: a urcat la nivelul Silver sau Gold.
  nivelNou('nivel_nou'),

  /// Autorului comentariului: un like, cu numele celui care l-a dat.
  /// Dispare dacă like-ul e retras sau schimbat în dislike (la dislike nu
  /// există notificare).
  likeComentariu('like_comentariu');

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
    _ => false,
  };

  /// Notificarea nu ține de o problemă (nu are tip de conținut și titlu).
  bool get faraProblema => this == nivelNou;

  /// Notificarea poate avea numele autorului acțiunii: la soluții și
  /// comentarii (aplicația îl arată deja public lângă ele) și la like (îl
  /// vede doar autorul comentariului).
  bool get cuNume => switch (this) {
    solutieNoua ||
    comentariuNou ||
    comentariuLaProblema ||
    likeComentariu => true,
    _ => false,
  };

  /// Notificarea poate indica o soluție (apăsarea derulează la ea).
  bool get cuSolutie => switch (this) {
    solutieNoua ||
    comentariuNou ||
    comentariuLaProblema ||
    evaluareNoua ||
    likeComentariu => true,
    _ => false,
  };

  /// Notificarea poate indica un comentariu (apăsarea deschide discuția și
  /// derulează la el).
  bool get cuComentariu => switch (this) {
    comentariuNou || comentariuLaProblema || likeComentariu => true,
    _ => false,
  };
}

/// Un mesaj de sistem pentru utilizatorul conectat.
class Mesaj {
  final String id;
  final TipMesaj tip;

  /// Null doar pentru [TipMesaj.nivelNou].
  final TipContinut? tipContinut;

  /// Titlul problemei în momentul mesajului ('' pentru nivelul nou).
  final String titluProblema;

  /// Problema legată (apăsarea o deschide); null dacă nu există sau a fost
  /// ștearsă definitiv.
  final String? idProblema;

  /// Soluția la care se referă notificarea ([TipMesaj.cuSolutie]); null la
  /// notificările vechi sau dacă soluția a fost ștearsă definitiv.
  final String? idSolutie;

  /// Comentariul la care se referă notificarea ([TipMesaj.cuComentariu]);
  /// null la notificările vechi sau dacă a fost șters definitiv.
  final String? idComentariu;

  /// Numele autorului soluției / comentariului, cum era în momentul
  /// acțiunii (doar [TipMesaj.cuNume]; poate lipsi).
  final String? numeAutor;

  /// Stelele primite, 1–5 (doar [TipMesaj.evaluareNoua]).
  final int? stele;

  /// Punctele câștigate și totalul de după acordare (doar evaluare cu 4–5
  /// stele); salvate în rând, nu recalculate.
  final int? puncte;
  final int? totalPuncte;

  /// Nivelul atins (doar [TipMesaj.nivelNou]).
  final Nivel? nivel;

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
    this.idProblema,
    this.idSolutie,
    this.idComentariu,
    this.numeAutor,
    this.stele,
    this.puncte,
    this.totalPuncte,
    this.nivel,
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
    idProblema: idProblema,
    idSolutie: idSolutie,
    idComentariu: idComentariu,
    numeAutor: numeAutor,
    stele: stele,
    puncte: puncte,
    totalPuncte: totalPuncte,
    nivel: nivel,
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
    if (tip == null) return null;
    final nivel = Nivel.values
        .where((n) => n.name == '${r['nivel']}'.toLowerCase())
        .firstOrNull;
    final stele = (r['stele'] as num?)?.toInt();
    final puncte = (r['puncte'] as num?)?.toInt();
    final total = (r['total_puncte'] as num?)?.toInt();
    // Rânduri incomplete (nu ar trebui să existe; baza de date le oprește).
    if (tip.faraProblema) {
      if (nivel == null || nivel == Nivel.bronze) return null;
    } else if (tipContinut == null) {
      return null;
    }
    final evaluare = tip == TipMesaj.evaluareNoua;
    if (evaluare && (stele == null || stele < 1 || stele > 5)) return null;
    // Punctele și totalul: împreună, doar la 4–5 stele.
    final cuPuncte =
        evaluare &&
        stele! >= 4 &&
        puncte != null &&
        puncte > 0 &&
        total != null &&
        total >= puncte;
    final nume = (r['nume_autor'] as String?)?.trim();
    final citit = r['citit_la'] as String?;
    final motiv = (r['motiv'] as String?)?.trim();
    final idProblema = r['id_problema'];
    final idSolutie = r['id_solutie'];
    final idComentariu = r['id_comentariu'];
    return Mesaj(
      id: '${r['id']}',
      tip: tip,
      tipContinut: tip.faraProblema ? null : tipContinut,
      titluProblema: tip.faraProblema
          ? ''
          : r['titlu_problema'] as String? ?? '',
      idProblema: idProblema == null || tip.faraProblema ? null : '$idProblema',
      // Destinația se păstrează doar la tipurile la care are sens.
      idSolutie: idSolutie == null || !tip.cuSolutie ? null : '$idSolutie',
      idComentariu: idComentariu == null || !tip.cuComentariu
          ? null
          : '$idComentariu',
      numeAutor: tip.cuNume && nume != null && nume.isNotEmpty ? nume : null,
      stele: evaluare ? stele : null,
      puncte: cuPuncte ? puncte : null,
      totalPuncte: cuPuncte ? total : null,
      nivel: tip.faraProblema ? nivel : null,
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
    'tip_continut': tipContinut?.name,
    'titlu_problema': tip.faraProblema ? null : titluProblema,
    'id_problema': idProblema,
    'id_solutie': idSolutie,
    'id_comentariu': idComentariu,
    'nume_autor': numeAutor,
    'stele': stele,
    'puncte': puncte,
    'total_puncte': totalPuncte,
    'nivel': switch (nivel) {
      Nivel.silver => 'Silver',
      Nivel.gold => 'Gold',
      _ => null,
    },
    'motiv': motiv,
    'creat_la': creatLa.toUtc().toIso8601String(),
    'citit_la': cititLa?.toUtc().toIso8601String(),
  };
}
