/// Un comentariu la o soluție.
class Comentariu {
  final String id;
  final String idSolutie;
  final String idAutor;
  final String text;
  final DateTime data;

  /// Ștergere logică: comentariul nu mai apare, dar datele rămân.
  final bool sters;

  /// Numele autorului, din „profiluri” (doar pentru comentariile de pe server).
  final String? numeAutor;

  const Comentariu({
    required this.id,
    required this.idSolutie,
    required this.idAutor,
    required this.text,
    required this.data,
    this.sters = false,
    this.numeAutor,
  });

  Comentariu copyWith({bool? sters}) => Comentariu(
    id: id,
    idSolutie: idSolutie,
    idAutor: idAutor,
    text: text,
    data: data,
    sters: sters ?? this.sters,
    numeAutor: numeAutor,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'idSolutie': idSolutie,
    'idAutor': idAutor,
    'text': text,
    'data': data.toIso8601String(),
    'sters': sters,
  };

  factory Comentariu.fromJson(Map<String, dynamic> j) => Comentariu(
    id: j['id'] as String,
    idSolutie: j['idSolutie'] as String,
    idAutor: j['idAutor'] as String,
    text: j['text'] as String,
    data: DateTime.parse(j['data'] as String),
    sters: j['sters'] as bool? ?? false,
  );
}
