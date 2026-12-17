import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/animatii/fundal_plan.dart';

/// Fundalul tuturor ecranelor: o lumină discretă sus, apoi neutru, cu două
/// pete de lumină care plutesc foarte lent (vezi [FundalPlan]).
class GradientBackground extends StatelessWidget {
  final Widget child;
  const GradientBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, 0.35, 1],
        colors: [cPrimarFin, cFundal, cFundalJos],
      ),
    ),
    child: Stack(
      children: [
        Positioned.fill(
          child: FundalPlan(
            lumini: [cAccentCald.withAlpha(34), cAuriuInchis.withAlpha(18)],
            perioada: const Duration(seconds: 40),
          ),
        ),
        Positioned.fill(child: child),
      ],
    ),
  );
}

/// Umbra comună a cardurilor, cu o nuanță caldă de maro.
List<BoxShadow> umbraCard([double intensitate = 1]) => [
  BoxShadow(
    color: cPrimar.withAlpha((18 * intensitate).round()),
    blurRadius: 20,
    offset: const Offset(0, 6),
  ),
];

/// Card alb, rotunjit, cu umbră fină; apăsabil dacă are [onTap]. La apăsare
/// se strânge puțin, ca un buton fizic.
class SoftCard extends StatefulWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  State<SoftCard> createState() => _SoftCardState();
}

class _SoftCardState extends State<SoftCard> {
  bool _apasat = false;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AnimatedScale(
      scale: _apasat ? 0.97 : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: umbraCard(_apasat ? 0.5 : 1),
        ),
        child: Material(
          color: cSuprafata,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: widget.onTap,
            onHighlightChanged: widget.onTap == null
                ? null
                : (v) => setState(() => _apasat = v),
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    ),
  );
}

/// Etichetă rotunjită (categorie, stare).
class Pill extends StatelessWidget {
  final String text;

  /// Implicit: fundal auriu fin, text maro (culorile temei curente).
  final Color? bg;
  final Color? fg;
  const Pill(this.text, {super.key, this.bg, this.fg});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg ?? cPrimarFin,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: fg ?? cPrimarInchis,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Bulina cu un număr, lângă titlurile de secțiuni.
class Bulina extends StatelessWidget {
  final int numar;
  final Key? cheieText;
  const Bulina(this.numar, {super.key, this.cheieText});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(
      color: cPrimarFin,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      '$numar',
      key: cheieText,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: cPrimarInchis,
      ),
    ),
  );
}

/// Ecran gol, cu o iconiță într-un cerc, un titlu și un detaliu opțional.
class StareGoala extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? detaliu;
  final Widget? actiune;
  const StareGoala({
    super.key,
    required this.icon,
    required this.text,
    this.detaliu,
    this.actiune,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
    child: Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: cPrimarFin, shape: BoxShape.circle),
          child: Icon(icon, size: 32, color: cPrimar),
        ),
        const SizedBox(height: 16),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
        if (detaliu != null) ...[
          const SizedBox(height: 6),
          Text(
            detaliu!,
            textAlign: TextAlign.center,
            style: TextStyle(color: cTextFin, fontSize: 14, height: 1.4),
          ),
        ],
        if (actiune != null) ...[const SizedBox(height: 16), actiune!],
      ],
    ),
  );
}
