import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';

/// Înlocuiește baza de date în teste: problemele stau în memorie, iar
/// [toate] filtrează ca politicile RLS din schema.sql (citire_probleme).
/// Cu [eroare] setată, citirea aruncă eroarea (ex. fără internet).
/// Metodele nefolosite în teste vin de la [ProblemeRepositoryLocal].
class ProblemeFals extends ProblemeRepositoryLocal {
  final List<Problema> _probleme;
  final String? idUtilizator;
  final bool esteAdmin;
  Object? eroare;

  ProblemeFals(
    List<Problema> probleme, {
    this.idUtilizator,
    this.esteAdmin = false,
    this.eroare,
  }) : _probleme = List.of(probleme);

  /// Ca politica citire_probleme: publicate sau rezolvate (neșterse) pentru
  /// oricine; toate pentru autor și administrator.
  bool vizibila(Problema p) =>
      esteAdmin ||
      p.idAutor == idUtilizator ||
      p.stare == StareProblema.publicata ||
      p.stare == StareProblema.rezolvata;

  @override
  Future<List<Problema>> toate() async {
    final e = eroare;
    if (e != null) throw e;
    return _probleme.where(vizibila).toList();
  }
}
