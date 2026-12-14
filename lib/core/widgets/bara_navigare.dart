import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';

/// Bara plutitoare de jos, comună navigării utilizatorului și a
/// administratorului.
class BaraNavigare extends StatelessWidget {
  final List<Widget> children;
  const BaraNavigare({super.key, required this.children});

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Container(
      height: 70,
      decoration: BoxDecoration(
        color: cSuprafata,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: cPrimar.withAlpha(40),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(children: children),
    ),
  );
}

/// Un buton din [BaraNavigare]: iconiță și etichetă; cel activ e evidențiat.
class ButonNavigare extends StatelessWidget {
  final bool activ;
  final IconData icon;
  final IconData iconActiv;
  final String eticheta;
  final VoidCallback onTap;

  /// Un număr mic pe iconiță (ex. raportări nerezolvate); 0 = fără.
  final int insigna;

  const ButonNavigare({
    super.key,
    required this.activ,
    required this.icon,
    required this.iconActiv,
    required this.eticheta,
    required this.onTap,
    this.insigna = 0,
  });

  @override
  Widget build(BuildContext context) {
    final culoare = activ ? cPrimar : cTextFin;
    return Expanded(
      child: Semantics(
        button: true,
        selected: activ,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: EdgeInsets.symmetric(
                  horizontal: activ ? 16 : 0,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: activ ? cPrimarFin : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Badge(
                  isLabelVisible: insigna > 0,
                  label: Text('$insigna'),
                  backgroundColor: cRisc,
                  child: Icon(
                    activ ? iconActiv : icon,
                    color: culoare,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                eticheta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: culoare,
                  fontWeight: activ ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
