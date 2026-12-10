/// Ce conținut se poate raporta.
enum TipContinut { problema, solutie, comentariu }

/// De ce e raportat conținutul.
enum MotivRaportare { spam, ofensator, periculos, altul }

/// Starea unei raportări: nouă sau deja tratată de un administrator.
enum StareRaportare { inAsteptare, rezolvata }

extension DenumireMotiv on MotivRaportare {
  String get denumire => switch (this) {
    MotivRaportare.spam => 'Spam',
    MotivRaportare.ofensator => 'Ofensator',
    MotivRaportare.periculos => 'Periculos',
    MotivRaportare.altul => 'Altul',
  };
}

extension DenumireStareRaportare on StareRaportare {
  String get denumire => switch (this) {
    StareRaportare.inAsteptare => 'În așteptare',
    StareRaportare.rezolvata => 'Rezolvată',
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

  const Raportare({
    required this.id,
    required this.tip,
    required this.idContinut,
    required this.idUtilizator,
    required this.motiv,
    this.text,
    required this.data,
    this.stare = StareRaportare.inAsteptare,
  });

  Raportare copyWith({StareRaportare? stare}) => Raportare(
    id: id,
    tip: tip,
    idContinut: idContinut,
    idUtilizator: idUtilizator,
    motiv: motiv,
    text: text,
    data: data,
    stare: stare ?? this.stare,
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
  };

  factory Raportare.fromJson(Map<String, dynamic> j) => Raportare(
    id: j['id'] as String,
    tip: TipContinut.values.byName(j['tip'] as String),
    idContinut: j['idContinut'] as String,
    idUtilizator: j['idUtilizator'] as String,
    motiv: MotivRaportare.values.byName(j['motiv'] as String),
    text: j['text'] as String?,
    data: DateTime.parse(j['data'] as String),
    stare: StareRaportare.values.byName(
      j['stare'] as String? ?? StareRaportare.inAsteptare.name,
    ),
  );
}
