enum NivelUrgenta { scazut, mediu, ridicat }

enum StareProblema {
  inCompletare,
  inVerificare,
  publicata,
  rezolvata,
  ascunsa,
  eliminata,
}

class Problema {
  final String id;
  final String titlu;
  final String descriere;
  final String idCategorie;
  final NivelUrgenta urgenta;
  final StareProblema stare;
  final String idAutor;

  /// null cât timp problema nu a fost încă publicată.
  final DateTime? dataPublicarii;

  /// Căile fotografiilor: în bucket-ul Storage (pe server) sau relative la
  /// folderul aplicației (local). Se afișează prin
  /// ProblemeRepository.sursaFotografie. Cel mult 5.
  final List<String> fotografii;

  /// Numele autorului, citit din baza de date („profiluri”); null în
  /// varianta locală.
  final String? numeAutor;

  const Problema({
    required this.id,
    required this.titlu,
    required this.descriere,
    required this.idCategorie,
    required this.urgenta,
    required this.stare,
    required this.idAutor,
    this.dataPublicarii,
    this.fotografii = const [],
    this.numeAutor,
  });

  Problema copyWith({
    String? id,
    String? titlu,
    String? descriere,
    String? idCategorie,
    NivelUrgenta? urgenta,
    StareProblema? stare,
    String? idAutor,
    DateTime? dataPublicarii,
    List<String>? fotografii,
    String? numeAutor,
  }) => Problema(
    id: id ?? this.id,
    titlu: titlu ?? this.titlu,
    descriere: descriere ?? this.descriere,
    idCategorie: idCategorie ?? this.idCategorie,
    urgenta: urgenta ?? this.urgenta,
    stare: stare ?? this.stare,
    idAutor: idAutor ?? this.idAutor,
    dataPublicarii: dataPublicarii ?? this.dataPublicarii,
    fotografii: fotografii ?? this.fotografii,
    numeAutor: numeAutor ?? this.numeAutor,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'titlu': titlu,
    'descriere': descriere,
    'idCategorie': idCategorie,
    'urgenta': urgenta.name,
    'stare': stare.name,
    'idAutor': idAutor,
    'dataPublicarii': dataPublicarii?.toIso8601String(),
    'fotografii': fotografii,
  };

  factory Problema.fromJson(Map<String, dynamic> j) => Problema(
    id: j['id'] as String,
    titlu: j['titlu'] as String,
    descriere: j['descriere'] as String,
    idCategorie: j['idCategorie'] as String,
    urgenta: NivelUrgenta.values.byName(j['urgenta'] as String),
    stare: StareProblema.values.byName(j['stare'] as String),
    idAutor: j['idAutor'] as String,
    dataPublicarii: j['dataPublicarii'] == null
        ? null
        : DateTime.parse(j['dataPublicarii'] as String),
    // Problemele salvate înainte de fotografii nu au acest câmp.
    fotografii: (j['fotografii'] as List?)?.cast<String>() ?? const [],
  );
}
