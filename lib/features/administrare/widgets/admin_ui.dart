import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/animatii/miscare.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/features/notificari/clopotel_notificari.dart';

// Componentele vizuale ale consolei de administrare: antet maro închis cu
// accente aurii (ca administratorul să vadă imediat că e în alt mod),
// plăci cu statistici, comutator, carduri cu dungă colorată.

/// Gradientul antetelor de administrare.
LinearGradient get gradientAdmin => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: paleta.antetAdmin,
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
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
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
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: gradientAccentCald,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(icon, color: cPeAuriu, size: 24),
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
                                fontSize: 24,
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
                  if (jos != null) ...[const SizedBox(height: 16), jos!],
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

  /// Implicit: auriul deschis al temei.
  final Color? accent;
  final Key? cheieValoare;

  const PlacaStatistica({
    super.key,
    required this.valoare,
    required this.eticheta,
    required this.icon,
    this.accent,
    this.cheieValoare,
  });

  Color get _accent => accent ?? cAccentCaldDeschis;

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
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: _accent.withAlpha(36),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: _accent),
          ),
          const SizedBox(height: 10),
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
                      color: valoare == ales ? cPePrimar : cTextFin,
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

  /// Implicit: iconiță maro pe auriu fin (culorile temei curente).
  final Color? culoare;
  final Color? fundal;
  final double latura;
  const IconitaPatrat(
    this.icon, {
    super.key,
    this.culoare,
    this.fundal,
    this.latura = 40,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: latura,
    height: latura,
    decoration: BoxDecoration(
      color: fundal ?? cPrimarFin,
      borderRadius: BorderRadius.circular(latura * 0.32),
    ),
    child: Icon(icon, size: latura * 0.5, color: culoare ?? cPrimar),
  );
}

/// Titlul unei secțiuni, cu un număr opțional.
class TitluAdmin extends StatelessWidget {
  final String text;
  final int? numar;
  final Widget? dreapta;
  final String? subtitlu;
  const TitluAdmin(
    this.text, {
    super.key,
    this.numar,
    this.dreapta,
    this.subtitlu,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
    child: subtitlu == null
        ? _rand()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _rand(),
              const SizedBox(height: 2),
              Text(subtitlu!, style: TextStyle(color: cTextFin, fontSize: 13)),
            ],
          ),
  );

  // Textul ia tot locul rămas (un Spacer alături i-ar lua jumătate și l-ar
  // tăia); bulina stă imediat după el, iar [dreapta] la margine.
  Widget _rand() => Row(
    children: [
      Expanded(
        child: Row(
          children: [
            Flexible(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
            ),
            if (numar != null) ...[const SizedBox(width: 8), Bulina(numar!)],
          ],
        ),
      ),
      ?dreapta,
    ],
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
            style: TextStyle(color: cRisc, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

// ---- Stări comune: încărcare, eroare, confirmare, mesaje ----

/// Carduri-schelet cu forma cardurilor reale, cât timp lista se încarcă.
/// Pulsează discret; fără animație în teste și cu „Reduce mișcarea”.
class ScheletLista extends StatefulWidget {
  final int numar;
  final double inaltime;
  const ScheletLista({super.key, this.numar = 3, this.inaltime = 118});

  @override
  State<ScheletLista> createState() => _ScheletListaState();
}

class _ScheletListaState extends State<ScheletLista>
    with SingleTickerProviderStateMixin {
  late final AnimationController _puls = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MiscareAmbientala.permisa(context)) {
      if (!_puls.isAnimating) _puls.repeat(reverse: true);
    } else {
      _puls.stop();
    }
  }

  @override
  void dispose() {
    _puls.dispose();
    super.dispose();
  }

  Widget _bara(double latime, {double inaltime = 12}) => Container(
    width: latime,
    height: inaltime,
    decoration: BoxDecoration(
      color: cContur,
      borderRadius: BorderRadius.circular(6),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t.adminSeIncarca,
    child: FadeTransition(
      opacity: Tween(begin: 1.0, end: 0.55).animate(_puls),
      child: Column(
        children: [
          for (var i = 0; i < widget.numar; i++)
            Container(
              height: widget.inaltime,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cSuprafata,
                borderRadius: BorderRadius.circular(22),
                boxShadow: umbraCard(0.6),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cPrimarFin.withAlpha(140),
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _bara(c.maxWidth * 0.55, inaltime: 14),
                          const SizedBox(height: 10),
                          _bara(c.maxWidth * 0.9),
                          const SizedBox(height: 8),
                          _bara(c.maxWidth * 0.7),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

/// Eroare la încărcare: iconiță, mesaj și „Reîncearcă” (tragerea în jos
/// merge în continuare).
class StareEroareAdmin extends StatelessWidget {
  final String mesaj;
  final VoidCallback onReincearca;
  const StareEroareAdmin({
    super.key,
    required this.mesaj,
    required this.onReincearca,
  });

  @override
  Widget build(BuildContext context) => StareGoala(
    icon: Icons.cloud_off_outlined,
    text: mesaj,
    detaliu: context.t.trageReincearca,
    actiune: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FilledButton.icon(
        key: const Key('reincearca_admin'),
        onPressed: onReincearca,
        style: FilledButton.styleFrom(backgroundColor: cPrimar),
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: Text(context.t.butonReincearca),
      ),
    ),
  );
}

/// Dialogul comun de confirmare al administratorului: iconiță în cerc,
/// titlu, explicație; butonul principal are culoarea riscului (roșu =
/// elimină, portocaliu = ascunde, maro = restaurează). true = confirmat.
Future<bool> confirmaAdmin(
  BuildContext context, {
  required IconData icon,
  required String titlu,
  required String text,
  required String buton,
  Color? culoare,
  Key cheieButon = const Key('confirma_admin'),
}) async {
  final c = culoare ?? cRisc;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: cSuprafata,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          icon: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: c.withAlpha(30),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: c, size: 28),
          ),
          title: Text(
            titlu,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          content: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: cTextFin, height: 1.4),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cText,
                      side: BorderSide(color: cContur),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: Text(ctx.t.butonAnuleaza),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: cheieButon,
                    onPressed: () => Navigator.pop(ctx, true),
                    style: FilledButton.styleFrom(
                      backgroundColor: c,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: Text(buton, textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ],
        ),
      ) ==
      true;
}

/// Mesaj plutitor după o acțiune, cu iconiță de reușită sau de eroare.
void mesajAdmin(BuildContext context, String text, {bool eroare = false}) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // Reușita: culorile temei (pe cea întunecată, card ridicat).
          backgroundColor: eroare ? cRisc : null,
          content: Row(
            children: [
              Icon(
                eroare
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: eroare ? cPePrimar : cAccentCaldDeschis,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: eroare ? TextStyle(color: cPePrimar) : null,
                ),
              ),
            ],
          ),
        ),
      );
