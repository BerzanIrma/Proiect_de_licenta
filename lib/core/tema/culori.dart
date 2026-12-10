import 'package:flutter/painting.dart';

// Paleta „Auriu și maro pe crem” (culorile de la începutul proiectului).
// Numele spun la ce folosește culoarea, nu cum arată, ca schimbarea paletei
// să se facă doar aici.

/// Culoarea principală: butoane, selecții, linkuri (maro).
const cPrimar = Color(0xFF4A3728);
const cPrimarInchis = Color(0xFF3A2A1E);

/// Auriu foarte deschis: fundalul etichetelor și al zonelor evidențiate.
const cPrimarFin = Color(0xFFF5E3A8);

/// Fundalul ecranelor și suprafața cardurilor.
const cFundal = Color(0xFFFAF3E6);
const cSuprafata = Color(0xFFFFFCF5);
const cContur = Color(0xFFEADFCB);

/// Textul: titluri și detalii.
const cText = Color(0xFF4A3728);
const cTextFin = Color(0xFF9A8672);

/// Accentul auriu: butonul +, stele, sublinieri, gradientele mari.
/// Pe el se scrie cu maro (alb nu se citește bine).
const cAccentCald = Color(0xFFE9B949);
const cAccentCaldDeschis = Color(0xFFF5D27A);
const cAuriuInchis = Color(0xFFDDA25E);
const cStea = cAccentCald;

/// Textul și iconițele de pe gradientele aurii.
const cPeGradient = cText;
const cPeGradientFin = Color(0xB34A3728);

/// Stări: „Soluționată” (verde), risc și erori (roșu), urgență medie.
const cVerdeFundal = Color(0xFFCFE8C6);
const cVerde = Color(0xFF3F7A3A);
const cRiscFundal = Color(0xFFF5D3C4);
const cRisc = Color(0xFFA2432A);
const cPortocaliu = Color(0xFFE08A5C);

/// Stări intermediare („În completare”, „În verificare”): chihlimbar discret.
const cAtentieFundal = Color(0xFFFFF1DC);
const cAtentie = Color(0xFF9A5B00);

/// Gradientul auriu din antetele mari (Acasă, Profil, autentificare).
const gradientPrimar = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [cAccentCaldDeschis, cAccentCald, cAuriuInchis],
);

/// Gradientul auriu pentru acțiunea principală (butonul +).
const gradientAccentCald = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [cAccentCaldDeschis, cAccentCald, cAuriuInchis],
);

/// Uneltele care plutesc în fundalurile animate (maro, transparent).
const cUnelteAnimate = Color(0x2E4A3728);
