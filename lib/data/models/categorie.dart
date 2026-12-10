class Categorie {
  final String id;
  final String denumire;
  const Categorie({required this.id, required this.denumire});

  Map<String, dynamic> toJson() => {'id': id, 'denumire': denumire};

  factory Categorie.fromJson(Map<String, dynamic> j) =>
      Categorie(id: j['id'] as String, denumire: j['denumire'] as String);

  @override
  bool operator ==(Object other) => other is Categorie && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
