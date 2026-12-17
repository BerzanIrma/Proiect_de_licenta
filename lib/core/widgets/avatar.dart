import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';

// Nuanțe pastel, toate lizibile cu text închis; pe tema întunecată,
// aceleași nuanțe închise, cu text crem. Getter: urmează tema curentă.
List<Color> get _fundaluri => paleta.intunecata
    ? const [
        Color(0xFF4A3B1E), // auriu
        Color(0xFF1F3347), // albastru
        Color(0xFF22381F), // verde
        Color(0xFF4A3020), // piersică
        Color(0xFF47222F), // roz
        Color(0xFF34294A), // lavandă
      ]
    : [
        cPrimarFin,
        const Color(0xFFDCEBFF), // albastru
        const Color(0xFFDDF3E4), // verde
        const Color(0xFFFFE8CC), // piersică
        const Color(0xFFFDE1EC), // roz
        const Color(0xFFEDE3FF), // lavandă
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
