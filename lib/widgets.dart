import 'package:flutter/material.dart';
import 'models.dart';
import 'theme.dart';

class GradientBackground extends StatelessWidget {
  final Widget child;
  const GradientBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [cGoldSoft, cCream, Color(0xFFF7EBDD)],
          ),
        ),
        child: child,
      );
}

class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: cCream.withAlpha(235),
          borderRadius: BorderRadius.circular(24),
          elevation: 1,
          shadowColor: Colors.brown.withAlpha(60),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const Pill(this.text, {super.key, this.bg = const Color(0xFFF1E1C8), this.fg = cBrown});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 13)),
      );
}

class ProblemCard extends StatelessWidget {
  final Problema p;
  final VoidCallback onTap;
  const ProblemCard({super.key, required this.p, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final rezolvata = p.stare == StareProblema.rezolvata;
    return SoftCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [cGoldSoft, cGold]),
                borderRadius: BorderRadius.circular(18)),
            child: Icon(p.categorie.icon, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.titlu, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Pill(p.categorie.nume),
                if (rezolvata)
                  const Pill('Soluționată', bg: cGreenBg, fg: cGreenFg)
                else
                  Text('● ${numeUrgenta(p.urgenta)}',
                      style: const TextStyle(color: cOrange, fontSize: 13)),
                Text('${p.solutii.length} soluții',
                    style: const TextStyle(color: cBrownSoft, fontSize: 13)),
              ]),
            ]),
          ),
        ]),
        if (p.risc) ...[
          const SizedBox(height: 10),
          const RiskBanner(),
        ],
      ]),
    );
  }
}

class RiskBanner extends StatelessWidget {
  const RiskBanner({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: cWarnBg, borderRadius: BorderRadius.circular(14)),
        child: const Row(children: [
          Icon(Icons.warning_amber_rounded, color: cWarnFg, size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Recomandăm un specialist pentru această problemă. Sfaturile membrilor nu sunt consultanță profesională.',
              style: TextStyle(color: cWarnFg, fontSize: 13),
            ),
          ),
        ]),
      );
}
