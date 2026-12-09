enum TipRecompensa {
  /// O soluție a primit o notă de 4 sau 5.
  evaluareBuna,

  /// Autorul și-a marcat problema ca rezolvată.
  problemaRezolvata,
}

/// O acordare de puncte. Punctele unui utilizator sunt suma recompenselor lui.
class Recompensa {
  final String id;
  final TipRecompensa tip;

  /// Cine primește punctele.
  final String idUtilizator;
  final int puncte;
  final DateTime data;
  final String idProblema;

  /// Soluția evaluată (doar la [TipRecompensa.evaluareBuna]).
  final String? idSolutie;

  /// Cine a dat nota (doar la [TipRecompensa.evaluareBuna]); împreună cu
  /// [idSolutie] asigură că o evaluare dă puncte o singură dată.
  final String? idEvaluator;

  /// Nota care a adus punctele (doar la [TipRecompensa.evaluareBuna]).
  final int? nota;

  const Recompensa({
    required this.id,
    required this.tip,
    required this.idUtilizator,
    required this.puncte,
    required this.data,
    required this.idProblema,
    this.idSolutie,
    this.idEvaluator,
    this.nota,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'tip': tip.name,
        'idUtilizator': idUtilizator,
        'puncte': puncte,
        'data': data.toIso8601String(),
        'idProblema': idProblema,
        'idSolutie': idSolutie,
        'idEvaluator': idEvaluator,
        'nota': nota,
      };

  factory Recompensa.fromJson(Map<String, dynamic> j) => Recompensa(
        id: j['id'] as String,
        tip: TipRecompensa.values.byName(j['tip'] as String),
        idUtilizator: j['idUtilizator'] as String,
        puncte: j['puncte'] as int,
        data: DateTime.parse(j['data'] as String),
        idProblema: j['idProblema'] as String,
        idSolutie: j['idSolutie'] as String?,
        idEvaluator: j['idEvaluator'] as String?,
        nota: j['nota'] as int?,
      );
}
