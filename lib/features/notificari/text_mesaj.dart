import 'package:asistenta_casnica/core/config/puncte.dart';
import 'package:asistenta_casnica/data/models/mesaj.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Titlul și textul unui mesaj de sistem, în limba [t]. Baza de date
/// păstrează doar tipul și datele; textul vine din app_ro.arb / app_ru.arb.
/// Motivul administratorului nu e aici: se arată separat, netradus.
({String titlu, String text}) textMesaj(Texte t, Mesaj m) {
  final tip = m.tipContinut?.name ?? 'other';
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
    TipMesaj.raportareNoua => (
      titlu: t.mesajTitluRaportareNoua,
      text: t.mesajTextRaportareNoua(tip, titlu),
    ),
    TipMesaj.solutieNoua => (
      titlu: t.mesajTitluSolutieNoua,
      text: switch (m.numeAutor) {
        final nume? => t.mesajTextSolutieNouaDe(nume, titlu),
        null => t.mesajTextSolutieNoua(titlu),
      },
    ),
    TipMesaj.comentariuNou => (
      titlu: t.mesajTitluComentariuNou,
      text: switch (m.numeAutor) {
        final nume? => t.mesajTextComentariuNouDe(nume, titlu),
        null => t.mesajTextComentariuNou(titlu),
      },
    ),
    TipMesaj.comentariuLaProblema => (
      titlu: t.mesajTitluComentariuNou,
      text: switch (m.numeAutor) {
        final nume? => t.mesajTextComentariuProblemaDe(nume, titlu),
        null => t.mesajTextComentariuProblema(titlu),
      },
    ),
    TipMesaj.evaluareNoua => (
      titlu: t.mesajTitluEvaluare,
      text: switch ((m.puncte, m.totalPuncte)) {
        (final puncte?, final total?) => t.mesajTextEvaluarePuncte(
          titlu,
          t.mesajStele(m.stele ?? 0),
          t.mesajPuncteCastigate(puncte),
          t.mesajTotalPuncte(total),
        ),
        _ => t.mesajTextEvaluare(titlu, t.mesajStele(m.stele ?? 0)),
      },
    ),
    TipMesaj.likeComentariu => (
      titlu: t.mesajTitluLikeComentariu,
      text: switch (m.numeAutor) {
        final nume? => t.mesajTextLikeComentariuDe(nume, titlu),
        null => t.mesajTextLikeComentariu(titlu),
      },
    ),
    TipMesaj.nivelNou => (
      titlu: t.mesajTitluNivelNou,
      text: t.mesajTextNivelNou(switch (m.nivel) {
        Nivel.gold => t.nivelGold,
        Nivel.silver => t.nivelSilver,
        _ => t.nivelBronze,
      }),
    ),
  };
}
