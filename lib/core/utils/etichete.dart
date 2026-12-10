import 'package:flutter/painting.dart';

import 'package:asistenta_casnica/core/tema/culori.dart';
import 'package:asistenta_casnica/data/models/problema.dart';

/// Eticheta pentru starea unei probleme: (text, fundal, culoarea textului).
(String, Color, Color) etichetaStare(StareProblema s) => switch (s) {
  StareProblema.inCompletare => ('În completare', cAtentieFundal, cAtentie),
  StareProblema.inVerificare => ('În verificare', cAtentieFundal, cAtentie),
  StareProblema.publicata => ('Publicată', cPrimarFin, cPrimarInchis),
  StareProblema.rezolvata => ('Soluționată', cVerdeFundal, cVerde),
  StareProblema.ascunsa => ('Ascunsă', cRiscFundal, cRisc),
  StareProblema.eliminata => ('Ștearsă', cRiscFundal, cRisc),
};

/// Eticheta pentru urgență: (text, culoare).
(String, Color) etichetaUrgenta(NivelUrgenta u) => switch (u) {
  NivelUrgenta.scazut => ('Urgență scăzută', cVerde),
  NivelUrgenta.mediu => ('Urgență medie', cPortocaliu),
  NivelUrgenta.ridicat => ('Urgență ridicată', cRisc),
};
