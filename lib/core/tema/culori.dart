import 'package:flutter/painting.dart';

// Paleta „Auriu și maro pe crem”, în două variante: luminoasă (cea de la
// începutul proiectului) și întunecată („cafea cu auriu”). Numele spun la ce
// folosește culoarea, nu cum arată: ecranele scriu `cText`, `cPrimar` etc.,
// iar valoarea vine din paleta temei alese ([paleta]).

/// Toate culorile unei teme, după rol.
class Paleta {
  final bool intunecata;

  /// Culoarea principală: butoane, selecții, linkuri.
  final Color primar;
  final Color primarInchis;

  /// Textul și iconițele de pe culoarea principală (butoane pline).
  final Color pePrimar;

  /// Fundalul etichetelor și al zonelor evidențiate.
  final Color primarFin;

  /// Fundalul ecranelor, suprafața cardurilor, cardurile ridicate
  /// (dialoguri, foi de jos) și contururile.
  final Color fundal;
  final Color suprafata;
  final Color suprafataRidicata;
  final Color contur;

  /// Textul: titluri și detalii.
  final Color text;
  final Color textFin;

  /// Accentul auriu: butonul +, sublinieri, gradientele mari.
  final Color accentCald;
  final Color accentCaldDeschis;
  final Color auriuInchis;
  final Color stea;

  /// Textul și iconițele de pe gradientele aurii (maro în ambele teme).
  final Color peGradient;
  final Color peGradientFin;

  /// Stări: verde (soluționată), roșu (risc, erori), portocaliu, chihlimbar.
  final Color verdeFundal;
  final Color verde;
  final Color riscFundal;
  final Color risc;
  final Color portocaliu;
  final Color atentieFundal;
  final Color atentie;

  /// Uneltele care plutesc în fundalurile animate.
  final Color unelteAnimate;

  /// Antetul administratorului: maro închis în ambele teme.
  final List<Color> antetAdmin;

  /// Culoarea umbrelor.
  final Color umbra;

  const Paleta({
    required this.intunecata,
    required this.primar,
    required this.primarInchis,
    required this.pePrimar,
    required this.primarFin,
    required this.fundal,
    required this.suprafata,
    required this.suprafataRidicata,
    required this.contur,
    required this.text,
    required this.textFin,
    required this.accentCald,
    required this.accentCaldDeschis,
    required this.auriuInchis,
    required this.stea,
    required this.peGradient,
    required this.peGradientFin,
    required this.verdeFundal,
    required this.verde,
    required this.riscFundal,
    required this.risc,
    required this.portocaliu,
    required this.atentieFundal,
    required this.atentie,
    required this.unelteAnimate,
    required this.antetAdmin,
    required this.umbra,
  });
}

/// Tema luminoasă: cea de la început, cu textul secundar, verdele și roșul
/// puțin mai închise, pentru contrast AA (cel puțin 4,5:1).
const paletaLuminoasa = Paleta(
  intunecata: false,
  primar: Color(0xFF4A3728),
  primarInchis: Color(0xFF3A2A1E),
  pePrimar: Color(0xFFFFFFFF),
  primarFin: Color(0xFFF5E3A8),
  fundal: Color(0xFFFAF3E6),
  suprafata: Color(0xFFFFFCF5),
  suprafataRidicata: Color(0xFFFFFCF5),
  contur: Color(0xFFEADFCB),
  text: Color(0xFF4A3728),
  textFin: Color(0xFF7A6652),
  accentCald: Color(0xFFE9B949),
  accentCaldDeschis: Color(0xFFF5D27A),
  auriuInchis: Color(0xFFDDA25E),
  stea: Color(0xFFE9B949),
  peGradient: Color(0xFF4A3728),
  peGradientFin: Color(0xD94A3728),
  verdeFundal: Color(0xFFCFE8C6),
  verde: Color(0xFF356B31),
  riscFundal: Color(0xFFF5D3C4),
  risc: Color(0xFF963B24),
  portocaliu: Color(0xFFE08A5C),
  atentieFundal: Color(0xFFFFF1DC),
  atentie: Color(0xFF9A5B00),
  unelteAnimate: Color(0x2E4A3728),
  antetAdmin: [Color(0xFF2B1E15), Color(0xFF3A2A1E), Color(0xFF4A3728)],
  umbra: Color(0xFF4A3728),
);

/// Tema întunecată: maro foarte închis, text crem, auriul ca accent
/// principal. Toate perechile de text au contrast de cel puțin 4,5:1.
const paletaIntunecata = Paleta(
  intunecata: true,
  primar: Color(0xFFE9B949),
  primarInchis: Color(0xFFF5D27A),
  pePrimar: Color(0xFF2B1E15),
  primarFin: Color(0xFF4A3B1E),
  fundal: Color(0xFF1A140F),
  suprafata: Color(0xFF251D16),
  suprafataRidicata: Color(0xFF30261D),
  contur: Color(0xFF45372A),
  text: Color(0xFFF2E6D2),
  textFin: Color(0xFFBBA992),
  accentCald: Color(0xFFD4A537),
  accentCaldDeschis: Color(0xFFE3BE66),
  auriuInchis: Color(0xFFB9843F),
  stea: Color(0xFFE9B949),
  peGradient: Color(0xFF2B1E15),
  peGradientFin: Color(0xD92B1E15),
  verdeFundal: Color(0xFF22381F),
  verde: Color(0xFF93CF88),
  riscFundal: Color(0xFF4A231A),
  risc: Color(0xFFF2957C),
  portocaliu: Color(0xFFF2A878),
  atentieFundal: Color(0xFF43301A),
  atentie: Color(0xFFF3B860),
  unelteAnimate: Color(0x1FF2E6D2),
  antetAdmin: [Color(0xFF120D09), Color(0xFF1F1711), Color(0xFF2B1E15)],
  umbra: Color(0xFF000000),
);

/// Paleta temei în acest moment. O schimbă doar aplicația (vezi
/// `ControlerTema`), care apoi redesenează toate ecranele.
Paleta paleta = paletaLuminoasa;

Color get cPrimar => paleta.primar;
Color get cPrimarInchis => paleta.primarInchis;
Color get cPePrimar => paleta.pePrimar;
Color get cPrimarFin => paleta.primarFin;
Color get cFundal => paleta.fundal;
Color get cSuprafata => paleta.suprafata;
Color get cSuprafataRidicata => paleta.suprafataRidicata;
Color get cContur => paleta.contur;
Color get cText => paleta.text;
Color get cTextFin => paleta.textFin;
Color get cAccentCald => paleta.accentCald;
Color get cAccentCaldDeschis => paleta.accentCaldDeschis;
Color get cAuriuInchis => paleta.auriuInchis;
Color get cStea => paleta.stea;
Color get cPeGradient => paleta.peGradient;
Color get cPeGradientFin => paleta.peGradientFin;
Color get cVerdeFundal => paleta.verdeFundal;
Color get cVerde => paleta.verde;
Color get cRiscFundal => paleta.riscFundal;
Color get cRisc => paleta.risc;
Color get cPortocaliu => paleta.portocaliu;
Color get cAtentieFundal => paleta.atentieFundal;
Color get cAtentie => paleta.atentie;
Color get cUnelteAnimate => paleta.unelteAnimate;
Color get cUmbra => paleta.umbra;

/// Textul și iconițele pe auriu plin (butonul +, insigne aurii): maro
/// închis în ambele teme (pe auriu, crem nu se citește).
Color get cPeAuriu =>
    paleta.intunecata ? paleta.peGradient : paleta.primarInchis;

/// Suprafețele albe (câmpuri, bara „Propune o soluție”, butonul de poze):
/// albe pe tema luminoasă, card ridicat pe cea întunecată.
Color get cCamp =>
    paleta.intunecata ? paleta.suprafataRidicata : const Color(0xFFFFFFFF);

/// Partea de jos a fundalului ecranelor.
Color get cFundalJos =>
    paleta.intunecata ? const Color(0xFF15100C) : const Color(0xFFF7EBDD);

/// Gradientul auriu din antetele mari (Acasă, Profil, autentificare).
LinearGradient get gradientPrimar => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [cAccentCaldDeschis, cAccentCald, cAuriuInchis],
);

/// Gradientul auriu pentru acțiunea principală (butonul +).
LinearGradient get gradientAccentCald => gradientPrimar;
