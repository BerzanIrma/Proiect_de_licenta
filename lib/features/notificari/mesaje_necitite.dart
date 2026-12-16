import 'package:flutter/widgets.dart';

import 'package:asistenta_casnica/data/repositories/mesaje_repository.dart';

/// Câte mesaje necitite are utilizatorul conectat. Se actualizează la
/// pornire, la deschiderea listei „Notificări” și când aplicația revine în
/// prim-plan. Fără internet, numărul rămâne cel de dinainte.
class MesajeNecitite extends ChangeNotifier {
  final MesajeRepository repository;
  MesajeNecitite({MesajeRepository? repository})
    : repository = repository ?? MesajeRepository();

  int _numar = 0;
  int get numar => _numar;

  /// Ce face apăsarea unei notificări raportare_noua (la administrator:
  /// deschide fila Raportări). Null în navigarea utilizatorului.
  VoidCallback? laRaportareNoua;

  Future<void> actualizeaza(String? idUtilizator) async {
    var numar = 0;
    if (idUtilizator != null) {
      try {
        numar = await repository.necitite(idUtilizator);
      } catch (e) {
        debugPrint('Mesajele necitite nu au putut fi numărate: $e');
        return;
      }
    }
    if (numar != _numar) {
      _numar = numar;
      notifyListeners();
    }
  }
}

/// Face [MesajeNecitite] accesibil ecranelor din navigarea principală
/// (a utilizatorului sau a administratorului).
class MesajeScope extends InheritedNotifier<MesajeNecitite> {
  const MesajeScope({
    super.key,
    required MesajeNecitite mesaje,
    required super.child,
  }) : super(notifier: mesaje);

  static MesajeNecitite? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MesajeScope>()?.notifier;
}
