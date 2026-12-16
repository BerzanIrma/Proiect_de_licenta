import 'package:asistenta_casnica/core/limba/limba.dart';

/// Ce conținut se poate raporta.
enum TipContinut { problema, solutie, comentariu }

/// De ce e raportat conținutul.
enum MotivRaportare { spam, ofensator, periculos, altul }

/// Starea unei raportări, ca în schemă (`stare_raportare`): în examinare,
/// respinsă (conținutul a fost păstrat) sau acceptată (ascuns sau eliminat).
enum StareRaportare {
  inAsteptare,
  respinsa,
  acceptata;

  bool get rezolvata => this != inAsteptare;
}

/// Decizia administratorului (`decizie_moderare` din schemă).
enum DecizieModerare {
  pastrata,
  ascunsa,
  eliminata;

  String get denumire => switch (this) {
    pastrata => tx.deciziePastrat,
    ascunsa => tx.decizieAscuns,
    eliminata => tx.decizieEliminat,
  };
}

extension DenumireMotiv on MotivRaportare {
  String get denumire => switch (this) {
    MotivRaportare.spam => tx.motivSpam,
    MotivRaportare.ofensator => tx.motivOfensator,
    MotivRaportare.periculos => tx.motivPericulos,
    MotivRaportare.altul => tx.motivAltul,
  };
}

extension DenumireStareRaportare on StareRaportare {
  String get denumire => switch (this) {
    StareRaportare.inAsteptare => tx.raportareInExaminare,
    StareRaportare.respinsa => tx.raportareRespinsa,
    StareRaportare.acceptata => tx.raportareAcceptata,
  };
}

/// Raportarea unei probleme, soluții sau a unui comentariu. Un utilizator
/// raportează un anumit conținut cel mult o dată.
class Raportare {
  final String id;
  final TipContinut tip;
  final String idContinut;

  /// Cine a raportat (emailul).
  final String idUtilizator;
  final MotivRaportare motiv;

  /// Detalii opționale scrise de utilizator.
  final String? text;
  final DateTime data;
  final StareRaportare stare;

  /// Completate după decizia administratorului.
  final DecizieModerare? decizie;
  final String? motivDecizie;
  final DateTime? dataDecizie;

  const Raportare({
    required this.id,
    required this.tip,
    required this.idContinut,
    required this.idUtilizator,
    required this.motiv,
    this.text,
    required this.data,
    this.stare = StareRaportare.inAsteptare,
    this.decizie,
    this.motivDecizie,
    this.dataDecizie,
  });

  /// Nerezolvată de mai mult de 48 de ore (ca view-ul raportari_restante).
  bool restanta(DateTime acum) =>
      stare == StareRaportare.inAsteptare &&
      acum.difference(data) > const Duration(hours: 48);

  Raportare copyWith({
    StareRaportare? stare,
    DecizieModerare? decizie,
    String? motivDecizie,
    DateTime? dataDecizie,
  }) => Raportare(
    id: id,
    tip: tip,
    idContinut: idContinut,
    idUtilizator: idUtilizator,
    motiv: motiv,
    text: text,
    data: data,
    stare: stare ?? this.stare,
    decizie: decizie ?? this.decizie,
    motivDecizie: motivDecizie ?? this.motivDecizie,
    dataDecizie: dataDecizie ?? this.dataDecizie,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tip': tip.name,
    'idContinut': idContinut,
    'idUtilizator': idUtilizator,
    'motiv': motiv.name,
    'text': text,
    'data': data.toIso8601String(),
    'stare': stare.name,
    'decizie': decizie?.name,
    'motivDecizie': motivDecizie,
    'dataDecizie': dataDecizie?.toIso8601String(),
  };

  factory Raportare.fromJson(Map<String, dynamic> j) => Raportare(
    id: j['id'] as String,
    tip: TipContinut.values.byName(j['tip'] as String),
    idContinut: j['idContinut'] as String,
    idUtilizator: j['idUtilizator'] as String,
    motiv: MotivRaportare.values.byName(j['motiv'] as String),
    text: j['text'] as String?,
    data: DateTime.parse(j['data'] as String),
    // „rezolvata” vine din versiunile dinainte de moderare.
    stare: switch (j['stare']) {
      'rezolvata' => StareRaportare.respinsa,
      final String s => StareRaportare.values.byName(s),
      _ => StareRaportare.inAsteptare,
    },
    decizie: j['decizie'] == null
        ? null
        : DecizieModerare.values.byName(j['decizie'] as String),
    motivDecizie: j['motivDecizie'] as String?,
    dataDecizie: j['dataDecizie'] == null
        ? null
        : DateTime.parse(j['dataDecizie'] as String),
  );
}
