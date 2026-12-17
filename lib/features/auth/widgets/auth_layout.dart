import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/animatii/fundal_plan.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_widgets.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Scheletul comun pentru ecranele de autentificare (login, cont nou,
/// resetare parolă). Fiecare ecran dă doar titlul, formularul și subsolul.
///
/// Pe telefon: antet cu sigla, titlu mare și formularul într-un card.
/// Pe ecran lat (tabletă / web): în stânga un panou care prezintă
/// aplicația, în dreapta formularul.
class AuthLayout extends StatelessWidget {
  final String eticheta; // textul mic de deasupra titlului
  final String titlu;
  final String? subtitlu;
  final Widget formular;
  final Widget? subsol;
  final bool cuInapoi;

  /// Titlu centrat, pe un singur rând.
  final bool centrat;

  /// Partea din titlu scrisă îngroșat (ex. „contul tău").
  final String? accent;

  /// O imagine mică afișată deasupra titlului (ex. o iconiță în cerc).
  final Widget? ilustratie;

  const AuthLayout({
    super.key,
    required this.eticheta,
    required this.titlu,
    this.subtitlu,
    required this.formular,
    this.subsol,
    this.cuInapoi = false,
    this.centrat = false,
    this.accent,
    this.ilustratie,
  });

  static const _latimeLata = 860.0;

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: _DecorFundal()),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  final lat = c.maxWidth >= _latimeLata;
                  final coloana = _Coloana(
                    eticheta: eticheta,
                    titlu: titlu,
                    subtitlu: subtitlu,
                    formular: formular,
                    subsol: subsol,
                    cuInapoi: cuInapoi,
                    cuAntet: !lat || cuInapoi,
                    centrat: centrat,
                    accent: accent,
                    ilustratie: ilustratie,
                  );
                  final derulabil = Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: coloana,
                      ),
                    ),
                  );
                  if (!lat) return derulabil;
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Row(
                      children: [
                        const Expanded(flex: 5, child: _PanouPrezentare()),
                        const SizedBox(width: 24),
                        Expanded(flex: 6, child: derulabil),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Coloana extends StatelessWidget {
  final String eticheta;
  final String titlu;
  final String? subtitlu;
  final Widget formular;
  final Widget? subsol;
  final bool cuInapoi;
  final bool cuAntet;
  final bool centrat;
  final String? accent;
  final Widget? ilustratie;

  const _Coloana({
    required this.eticheta,
    required this.titlu,
    required this.subtitlu,
    required this.formular,
    required this.subsol,
    required this.cuInapoi,
    required this.cuAntet,
    required this.centrat,
    required this.accent,
    required this.ilustratie,
  });

  Widget _titluSimplu() => Text(
    titlu,
    style: const TextStyle(
      fontSize: 38,
      fontWeight: FontWeight.w300,
      height: 1.12,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cuAntet) ...[
          _Antet(cuInapoi: cuInapoi),
          const SizedBox(height: 32),
        ],
        Intrare(
          child: Column(
            crossAxisAlignment: centrat
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              if (ilustratie != null) ...[
                ilustratie!,
                const SizedBox(height: 20),
              ],
              Text(
                eticheta.toUpperCase(),
                style: TextStyle(
                  color: cPrimar,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              centrat ? _TitluEvidentiat(titlu, accent) : _titluSimplu(),
              if (subtitlu != null) ...[
                SizedBox(height: centrat ? 14 : 10),
                Text(
                  subtitlu!,
                  textAlign: centrat ? TextAlign.center : TextAlign.start,
                  style: TextStyle(color: cTextFin, fontSize: 15, height: 1.4),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        Intrare(intarziere: 0.15, child: _CardFormular(child: formular)),
        if (subsol != null) ...[
          const SizedBox(height: 18),
          Intrare(intarziere: 0.3, child: subsol!),
        ],
      ],
    );
  }
}

/// Titlul mare, pe un singur rând, centrat: partea [accent] e îngroșată și
/// are o liniuță aurie dedesubt. Pe ecrane înguste se micșorează ca să încapă.
class _TitluEvidentiat extends StatelessWidget {
  final String titlu;
  final String? accent;
  const _TitluEvidentiat(this.titlu, this.accent);

  @override
  Widget build(BuildContext context) {
    final a = accent;
    final i = a == null ? -1 : titlu.indexOf(a);
    const stil = TextStyle(
      fontSize: 36,
      height: 1.15,
      fontWeight: FontWeight.w300,
    );
    final text = i < 0
        ? Text(
            titlu,
            maxLines: 1,
            style: stil.copyWith(fontWeight: FontWeight.w700),
          )
        : Text.rich(
            TextSpan(
              style: stil,
              children: [
                TextSpan(text: titlu.substring(0, i)),
                TextSpan(
                  text: a,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: titlu.substring(i + a!.length)),
              ],
            ),
            maxLines: 1,
          );
    return Column(
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: text),
        const SizedBox(height: 12),
        Container(
          width: 56,
          height: 5,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [cAccentCald, cAccentCaldDeschis]),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ],
    );
  }
}

/// Rândul de sus: buton înapoi (sau sigla), numele aplicației și iconițele categoriilor.
class _Antet extends StatelessWidget {
  final bool cuInapoi;
  const _Antet({required this.cuInapoi});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      cuInapoi ? const RoundBackButton() : const AppLogo(size: 52),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t.numeAplicatie,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 2),
            Text(
              context.t.sloganAplicatie,
              style: TextStyle(color: cTextFin, fontSize: 12.5),
            ),
          ],
        ),
      ),
      if (!cuInapoi) const _BuleCategorii(),
    ],
  );
}

/// Patru cerculețe suprapuse cu domeniile aplicației (electrice, apă, electrocasnice, reparații).
class _BuleCategorii extends StatelessWidget {
  const _BuleCategorii();

  // Getter: culorile temei curente (pe tema întunecată, cercuri închise).
  static List<(IconData, Color)> get _bule => [
    (Icons.bolt_outlined, cPrimarFin),
    (
      Icons.water_drop_outlined,
      paleta.intunecata ? const Color(0xFF1F3347) : const Color(0xFFDCEBF2),
    ),
    (Icons.local_laundry_service_outlined, cVerdeFundal),
    (Icons.handyman_outlined, cRiscFundal),
  ];

  @override
  Widget build(BuildContext context) {
    const d = 34.0, pas = 22.0;
    return SizedBox(
      width: d + pas * (_bule.length - 1),
      height: d,
      child: Stack(
        children: [
          for (var i = 0; i < _bule.length; i++)
            Positioned(
              left: i * pas,
              child: Container(
                width: d,
                height: d,
                decoration: BoxDecoration(
                  color: _bule[i].$2,
                  shape: BoxShape.circle,
                  border: Border.all(color: cCamp, width: 2),
                ),
                child: Icon(_bule[i].$1, size: 17, color: cPrimar),
              ),
            ),
        ],
      ),
    );
  }
}

/// Cardul semi-transparent în care stă formularul.
class _CardFormular extends StatelessWidget {
  final Widget child;
  const _CardFormular({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
    decoration: BoxDecoration(
      color: Colors.white.withAlpha(120),
      borderRadius: BorderRadius.circular(32),
      border: Border.all(color: Colors.white.withAlpha(200), width: 1.5),
      boxShadow: [
        BoxShadow(
          color: cText.withAlpha(22),
          blurRadius: 40,
          offset: const Offset(0, 18),
        ),
      ],
    ),
    child: child,
  );
}

/// Panoul maro din stânga, vizibil doar pe ecrane late.
class _PanouPrezentare extends StatelessWidget {
  const _PanouPrezentare();

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(36),
      gradient: gradientPrimar,
    ),
    child: Stack(
      children: [
        Positioned(
          right: -60,
          bottom: -60,
          child: Icon(
            Icons.home_repair_service_outlined,
            size: 320,
            color: Colors.white.withAlpha(14),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppLogo(size: 52),
                  SizedBox(width: 14),
                  Text(
                    context.t.numeAplicatie,
                    style: TextStyle(
                      color: cPeGradient,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Spacer(),
              Text(
                context.t.authEroulTitlu,
                style: TextStyle(
                  color: cPeGradient,
                  fontSize: 44,
                  fontWeight: FontWeight.w300,
                  height: 1.1,
                ),
              ),
              SizedBox(height: 14),
              Text(
                context.t.authEroulDetaliu,
                style: TextStyle(
                  color: cPeGradientFin,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              SizedBox(height: 32),
              _Avantaj(
                Icons.edit_note_rounded,
                context.t.authPas1Titlu,
                context.t.authPas1Detaliu,
              ),
              _Avantaj(
                Icons.forum_outlined,
                context.t.authPas2Titlu,
                context.t.authPas2Detaliu,
              ),
              _Avantaj(
                Icons.workspace_premium_outlined,
                context.t.authPas3Titlu,
                context.t.authPas3Detaliu,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Avantaj extends StatelessWidget {
  final IconData icon;
  final String titlu;
  final String text;
  const _Avantaj(this.icon, this.titlu, this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(40),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: cPeGradient),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titlu,
                style: TextStyle(
                  color: cPeGradient,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              Text(
                text,
                style: TextStyle(color: cPeGradientFin, fontSize: 13.5),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Pete de lumină aurie în fundal, pur decorative.
/// Fundalul ecranelor de autentificare: lumini care plutesc și unelte.
class _DecorFundal extends StatelessWidget {
  const _DecorFundal();

  @override
  Widget build(BuildContext context) => FundalPlan(
    lumini: [
      cAccentCald.withAlpha(80),
      cAuriuInchis.withAlpha(50),
      cPrimarFin.withAlpha(160),
    ],
    culoareDesen: cUnelteAnimate,
    iconite: 10,
  );
}
