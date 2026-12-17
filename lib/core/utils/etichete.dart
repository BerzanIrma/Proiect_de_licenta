import 'package:flutter/painting.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/culori.dart';
import 'package:asistenta_casnica/data/models/problema.dart';

/// Eticheta pentru starea unei probleme: (text, fundal, culoarea textului).
(String, Color, Color) etichetaStare(StareProblema s) => switch (s) {
  StareProblema.inCompletare => (
    tx.stareInCompletare,
    cAtentieFundal,
    cAtentie,
  ),
  StareProblema.inVerificare => (
    tx.stareInVerificare,
    cAtentieFundal,
    cAtentie,
  ),
  StareProblema.publicata => (tx.starePublicata, cPrimarFin, cPrimarInchis),
  StareProblema.rezolvata => (tx.stareRezolvata, cVerdeFundal, cVerde),
  StareProblema.ascunsa => (tx.stareAscunsa, cRiscFundal, cRisc),
  StareProblema.eliminata => (tx.stareEliminata, cRiscFundal, cRisc),
};

/// Eticheta pentru urgență: (text, culoare).
(String, Color) etichetaUrgenta(NivelUrgenta u) => switch (u) {
  NivelUrgenta.scazut => (tx.urgentaScazuta, cVerde),
  // Chihlimbarul închis: portocaliul nu are contrast pentru text.
  NivelUrgenta.mediu => (tx.urgentaMedie, cAtentie),
  NivelUrgenta.ridicat => (tx.urgentaRidicata, cRisc),
};
