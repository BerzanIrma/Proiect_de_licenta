/// Ce se poate vota.
enum TipTinta { solutie, comentariu }

/// Votul unui utilizator: like (+1) sau dislike (-1). Un utilizator are cel
/// mult un vot pe fiecare soluție sau comentariu.
class Vot {
  final TipTinta tip;
  final String idTinta;
  final String idUtilizator;
  final bool like;

  const Vot({
    required this.tip,
    required this.idTinta,
    required this.idUtilizator,
    required this.like,
  });

  Map<String, dynamic> toJson() => {
        'tip': tip.name,
        'idTinta': idTinta,
        'idUtilizator': idUtilizator,
        'like': like,
      };

  factory Vot.fromJson(Map<String, dynamic> j) => Vot(
        tip: TipTinta.values.byName(j['tip'] as String),
        idTinta: j['idTinta'] as String,
        idUtilizator: j['idUtilizator'] as String,
        like: j['like'] as bool,
      );
}

/// Voturile unei soluții sau ale unui comentariu, văzute de un utilizator.
class RezumatVoturi {
  final int likes;
  final int dislikes;

  /// true = like, false = dislike, null = n-a votat.
  final bool? votulMeu;

  const RezumatVoturi({this.likes = 0, this.dislikes = 0, this.votulMeu});

  static const gol = RezumatVoturi();
}
