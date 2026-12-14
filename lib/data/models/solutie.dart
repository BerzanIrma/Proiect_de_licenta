class Solutie {
  final String id;
  final String idProblema;
  final String idAutor;
  final String text;
  final DateTime data;

  /// null dacă soluția nu a fost modificată după publicare.
  final DateTime? dataModificarii;

  /// Ștergere logică: soluția nu mai apare, dar datele rămân.
  final bool stearsa;

  /// Numele autorului, din „profiluri” (doar pentru soluțiile de pe server).
  final String? numeAutor;

  const Solutie({
    required this.id,
    required this.idProblema,
    required this.idAutor,
    required this.text,
    required this.data,
    this.dataModificarii,
    this.stearsa = false,
    this.numeAutor,
  });

  Solutie copyWith({String? text, DateTime? dataModificarii, bool? stearsa}) =>
      Solutie(
        id: id,
        idProblema: idProblema,
        idAutor: idAutor,
        text: text ?? this.text,
        data: data,
        dataModificarii: dataModificarii ?? this.dataModificarii,
        stearsa: stearsa ?? this.stearsa,
        numeAutor: numeAutor,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'idProblema': idProblema,
    'idAutor': idAutor,
    'text': text,
    'data': data.toIso8601String(),
    'dataModificarii': dataModificarii?.toIso8601String(),
    'stearsa': stearsa,
  };

  // Soluțiile salvate înainte de pasul 7 nu au ultimele două câmpuri.
  factory Solutie.fromJson(Map<String, dynamic> j) => Solutie(
    id: j['id'] as String,
    idProblema: j['idProblema'] as String,
    idAutor: j['idAutor'] as String,
    text: j['text'] as String,
    data: DateTime.parse(j['data'] as String),
    dataModificarii: j['dataModificarii'] == null
        ? null
        : DateTime.parse(j['dataModificarii'] as String),
    stearsa: j['stearsa'] as bool? ?? false,
  );
}
