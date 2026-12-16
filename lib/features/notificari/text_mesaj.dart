import 'package:asistenta_casnica/data/models/mesaj.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Titlul și textul unui mesaj de sistem, în limba [t]. Baza de date
/// păstrează doar tipul și datele; textul vine din app_ro.arb / app_ru.arb.
/// Motivul administratorului nu e aici: se arată separat, netradus.
({String titlu, String text}) textMesaj(Texte t, Mesaj m) {
  final tip = m.tipContinut.name;
  final titlu = m.titluProblema;
  return switch (m.tip) {
    TipMesaj.continutAscuns => (
      titlu: t.mesajTitluAscuns,
      text: t.mesajTextAscuns(tip, titlu),
    ),
    TipMesaj.continutEliminat => (
      titlu: t.mesajTitluEliminat,
      text: t.mesajTextEliminat(tip, titlu),
    ),
    TipMesaj.continutRestaurat => (
      titlu: t.mesajTitluRestaurat,
      text: t.mesajTextRestaurat(titlu),
    ),
    TipMesaj.raportareRezolvataActiune => (
      titlu: t.mesajTitluRaportare,
      text: t.mesajTextRaportareActiune(tip, titlu),
    ),
    TipMesaj.raportareRezolvataPastrata => (
      titlu: t.mesajTitluRaportare,
      text: t.mesajTextRaportarePastrata(tip, titlu),
    ),
  };
}
