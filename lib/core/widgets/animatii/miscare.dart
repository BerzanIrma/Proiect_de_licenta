import 'package:flutter/widgets.dart';

/// Comutatorul pentru animațiile continue (fundaluri vii).
///
/// Ele se opresc când utilizatorul a cerut „Reduce mișcarea” în setările
/// telefonului și în testele automate (vezi test/flutter_test_config.dart),
/// unde o animație care nu se termină niciodată ar bloca pumpAndSettle.
class MiscareAmbientala {
  MiscareAmbientala._();

  static bool activa = true;

  static bool permisa(BuildContext context) =>
      activa && !MediaQuery.disableAnimationsOf(context);
}
