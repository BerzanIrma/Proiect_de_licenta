import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';

// Nuanțe pastel, toate lizibile cu text închis.
const _fundaluri = [
  cPrimarFin,
  Color(0xFFDCEBFF), // albastru
  Color(0xFFDDF3E4), // verde
  Color(0xFFFFE8CC), // piersică
  Color(0xFFFDE1EC), // roz
  Color(0xFFEDE3FF), // lavandă
];

/// Cercul cu inițialele unei persoane. Culoarea e aceeași pentru același
/// email, ca autorii să se recunoască ușor într-o discuție.
class AvatarInitiale extends StatelessWidget {
  final String nume;
  final String email;
  final double raza;
  const AvatarInitiale({
    super.key,
    required this.nume,
    required this.email,
    this.raza = 18,
  });

  static String initiale(String nume) {
    final parti = nume
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parti.isEmpty) return '?';
    if (parti.first.contains('@')) return parti.first[0].toUpperCase();
    return parti.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final cod = email.codeUnits.fold<int>(
      0,
      (a, b) => (a * 31 + b) & 0x7fffffff,
    );
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: raza,
        backgroundColor: _fundaluri[cod % _fundaluri.length],
        child: Text(
          initiale(nume),
          style: TextStyle(
            color: cText,
            fontSize: raza * 0.75,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
