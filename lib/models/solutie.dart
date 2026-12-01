class Solutie {
  final String id;
  final String idProblema;
  final String idAutor;
  final String text;
  final DateTime data;

  const Solutie({
    required this.id,
    required this.idProblema,
    required this.idAutor,
    required this.text,
    required this.data,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'idProblema': idProblema,
        'idAutor': idAutor,
        'text': text,
        'data': data.toIso8601String(),
      };

  factory Solutie.fromJson(Map<String, dynamic> j) => Solutie(
        id: j['id'] as String,
        idProblema: j['idProblema'] as String,
        idAutor: j['idAutor'] as String,
        text: j['text'] as String,
        data: DateTime.parse(j['data'] as String),
      );
}
