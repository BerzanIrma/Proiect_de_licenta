/// Nota (1–5) dată de un utilizator unei soluții. Un utilizator are cel mult
/// o evaluare pe soluție; o poate schimba.
class Evaluare {
  final String idSolutie;
  final String idEvaluator;
  final int nota;
  final DateTime data;

  const Evaluare({
    required this.idSolutie,
    required this.idEvaluator,
    required this.nota,
    required this.data,
  });

  Map<String, dynamic> toJson() => {
        'idSolutie': idSolutie,
        'idEvaluator': idEvaluator,
        'nota': nota,
        'data': data.toIso8601String(),
      };

  factory Evaluare.fromJson(Map<String, dynamic> j) => Evaluare(
        idSolutie: j['idSolutie'] as String,
        idEvaluator: j['idEvaluator'] as String,
        nota: j['nota'] as int,
        data: DateTime.parse(j['data'] as String),
      );
}

/// Media și numărul evaluărilor unei soluții, plus nota utilizatorului curent.
class RezumatEvaluari {
  final double medie; // 0 dacă nu există evaluări
  final int numar;
  final int? notaMea;
  const RezumatEvaluari({this.medie = 0, this.numar = 0, this.notaMea});
  static const gol = RezumatEvaluari();
}
