import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/features/notificari/clopotel_notificari.dart';

// Componentele vizuale ale consolei de administrare: antet maro închis cu
// accente aurii (ca administratorul să vadă imediat că e în alt mod),
// plăci cu statistici, comutator, carduri cu dungă colorată.

/// Gradientul antetelor de administrare.
const gradientAdmin = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF2B1E15), cPrimarInchis, cPrimar],
);

/// Antetul unei pagini de administrare: titlu mare pe maro închis, cu
/// iconiță aurie și, opțional, conținut dedesubt (statistici, căutare).
class AntetAdmin extends StatelessWidget {
  final String titlu;
  final String? subtitlu;
  final IconData icon;
  final Widget? jos;
  final bool inapoi;
  final Widget? dreapta;

  const AntetAdmin({
    super.key,
    required this.titlu,
    required this.icon,
    this.subtitlu,
    this.jos,
    this.inapoi = false,
    this.dreapta,
  });

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Container(
      decoration: BoxDecoration(
        gradient: gradientAdmin,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: cPrimarInchis.withAlpha(70),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Un cerc auriu difuz, în colț: lumină discretă pe fundalul închis.
          Positioned(
            right: -60,
            top: -40,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [cAccentCald.withAlpha(70), cAccentCald.withAlpha(0)],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (inapoi)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: IconButton(
                            tooltip: context.t.butonInapoi,
                            color: Colors.white,
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ),
                      const Spacer(),
                      const _EtichetaConsola(),
                      // Notificările administratorului (raportări noi);
                      // doar pe paginile principale, nu pe subpagini.
                      if (!inapoi)
                        const ClopotelNotificari(
                          pentruAdministrator: true,
                          culoare: Colors.white,
                        ),
                      ?dreapta,
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: gradientAccentCald,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(icon, color: cPrimarInchis, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titlu,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                height: 1.1,
                              ),
                            ),
                            if (subtitlu != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                subtitlu!,
                                style: TextStyle(
                                  color: Colors.white.withAlpha(170),
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (jos != null) ...[const SizedBox(height: 18), jos!],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// „CONSOLĂ ADMIN”: semnul discret că suntem în modul administrator.
class _EtichetaConsola extends StatelessWidget {
  const _EtichetaConsola();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withAlpha(18),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: cAccentCald.withAlpha(90)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.shield_outlined, size: 14, color: cAccentCaldDeschis),
        SizedBox(width: 5),
        Text(
          context.t.adminConsola,
          style: TextStyle(
            color: cAccentCaldDeschis,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      ],
    ),
  );
}

/// O statistică pe antetul închis: număr mare și etichetă.
class PlacaStatistica extends StatelessWidget {
  final String valoare;
  final String eticheta;
  final IconData icon;
  final Color accent;
  final Key? cheieValoare;

  const PlacaStatistica({
    super.key,
    required this.valoare,
    required this.eticheta,
    required this.icon,
    this.accent = cAccentCaldDeschis,
    this.cheieValoare,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(height: 8),
          Text(
            valoare,
            key: cheieValoare,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            eticheta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white.withAlpha(165), fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

/// Comutator cu două sau mai multe segmente; cel ales are fundal maro.
class Comutator<T> extends StatelessWidget {
  final List<(T, String)> optiuni;
  final T ales;
  final ValueChanged<T> onAles;

  const Comutator({
    super.key,
    required this.optiuni,
    required this.ales,
    required this.onAles,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: cSuprafata,
      borderRadius: BorderRadius.circular(18),
      boxShadow: umbraCard(0.7),
    ),
    child: Row(
      children: [
        for (final (valoare, text) in optiuni)
          Expanded(
            child: Semantics(
              button: true,
              selected: valoare == ales,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onAles(valoare),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: valoare == ales ? cPrimar : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: valoare == ales ? Colors.white : cTextFin,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Card alb cu o dungă colorată în stânga (culoarea spune starea).
class CardCuDunga extends StatelessWidget {
  final Color culoare;
  final Widget child;
  final VoidCallback? onTap;
  final bool evidentiat;

  const CardCuDunga({
    super.key,
    required this.culoare,
    required this.child,
    this.onTap,
    this.evidentiat = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: evidentiat
            ? [
                BoxShadow(
                  color: culoare.withAlpha(60),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : umbraCard(),
        border: evidentiat ? Border.all(color: culoare, width: 1.5) : null,
      ),
      child: Material(
        color: cSuprafata,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: culoare),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Iconiță într-un pătrat rotunjit, colorat discret.
class IconitaPatrat extends StatelessWidget {
  final IconData icon;
  final Color culoare;
  final Color fundal;
  final double latura;
  const IconitaPatrat(
    this.icon, {
    super.key,
    this.culoare = cPrimar,
    this.fundal = cPrimarFin,
    this.latura = 40,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: latura,
    height: latura,
    decoration: BoxDecoration(
      color: fundal,
      borderRadius: BorderRadius.circular(latura * 0.32),
    ),
    child: Icon(icon, size: latura * 0.5, color: culoare),
  );
}

/// Titlul unei secțiuni, cu un număr opțional.
class TitluAdmin extends StatelessWidget {
  final String text;
  final int? numar;
  final Widget? dreapta;
  const TitluAdmin(this.text, {super.key, this.numar, this.dreapta});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
    child: Row(
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        if (numar != null) ...[const SizedBox(width: 8), Bulina(numar!)],
        const Spacer(),
        ?dreapta,
      ],
    ),
  );
}

/// Banda de alertă (ex. raportări de peste 48 h).
class BandaAlerta extends StatelessWidget {
  final String text;
  final IconData icon;
  const BandaAlerta(this.text, {super.key, this.icon = Icons.schedule_rounded});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: cRiscFundal,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: cRisc.withAlpha(60)),
    ),
    child: Row(
      children: [
        Icon(icon, color: cRisc, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: cRisc, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
