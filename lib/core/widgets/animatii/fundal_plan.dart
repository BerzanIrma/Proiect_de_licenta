import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/animatii/miscare.dart';

/// Fundalul viu al aplicației: lumini care plutesc și uneltele casei.
///
/// Straturi, de jos în sus:
/// 1. aurora — pete mari de lumină care se mișcă lent pe traiectorii
///    Lissajous și se amestecă;
/// 2. iconițele categoriilor (cheie, bec, picătură…) care plutesc în sus,
///    cu o ușoară rotație, și se mișcă mai încet decât conținutul la
///    derulare (paralaxă).
///
/// Totul e desenat de un singur [CustomPainter], pe un strat izolat
/// ([RepaintBoundary]), cu un singur ceas de animație. Când mișcarea nu e
/// permisă (vezi [MiscareAmbientala]), rămâne un cadru fix.
class FundalPlan extends StatefulWidget {
  /// Culorile petelor de lumină (cu transparență inclusă).
  final List<Color> lumini;

  /// Culoarea iconițelor; null = fără iconițe.
  final Color? culoareDesen;

  /// Câte iconițe plutesc (0 = deloc).
  final int iconite;

  /// Derularea paginii, pentru paralaxă (opțional).
  final ScrollController? derulare;

  /// O perioadă completă a mișcării; mai lung = mai calm.
  final Duration perioada;

  const FundalPlan({
    super.key,
    required this.lumini,
    this.culoareDesen,
    this.iconite = 0,
    this.derulare,
    this.perioada = const Duration(seconds: 28),
  });

  @override
  State<FundalPlan> createState() => _FundalPlanState();
}

class _FundalPlanState extends State<FundalPlan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _timp = AnimationController(
    vsync: this,
    duration: widget.perioada,
    value: 0.37, // un cadru frumos și când mișcarea e oprită
  );

  static const _simboluri = [
    Icons.build_rounded,
    Icons.lightbulb_outline_rounded,
    Icons.water_drop_outlined,
    Icons.thermostat_rounded,
    Icons.bolt_rounded,
    Icons.cleaning_services_outlined,
    Icons.home_outlined,
    Icons.handyman_outlined,
    Icons.local_laundry_service_outlined,
    Icons.key_rounded,
  ];

  // Pozițiile de pornire, viteza și rotația iconițelor: fixe pentru aceeași
  // pagină, ca fundalul să nu „sară” la reconstruire.
  late final List<_Iconita> _iconite = () {
    final r = math.Random(7);
    return [
      for (var i = 0; i < widget.iconite; i++)
        _Iconita(
          simbol: _simboluri[i % _simboluri.length],
          x: (i + 0.5) / widget.iconite + (r.nextDouble() - 0.5) * 0.12,
          y: r.nextDouble(),
          viteza: 0.55 + r.nextDouble() * 0.6,
          marime: 18 + r.nextDouble() * 16,
          rotatie: (r.nextDouble() - 0.5) * 0.8,
          faza: r.nextDouble() * math.pi * 2,
        ),
    ];
  }();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MiscareAmbientala.permisa(context)) {
      if (!_timp.isAnimating) _timp.repeat();
    } else {
      _timp.stop();
    }
  }

  @override
  void dispose() {
    _timp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _PictorPlan(
          timp: _timp,
          derulare: widget.derulare,
          lumini: widget.lumini,
          culoareDesen: widget.culoareDesen,
          iconite: _iconite,
        ),
        size: Size.infinite,
      ),
    ),
  );
}

class _Iconita {
  final IconData simbol;
  final double x, y, viteza, marime, rotatie, faza;
  const _Iconita({
    required this.simbol,
    required this.x,
    required this.y,
    required this.viteza,
    required this.marime,
    required this.rotatie,
    required this.faza,
  });
}

class _PictorPlan extends CustomPainter {
  final Animation<double> timp;
  final ScrollController? derulare;
  final List<Color> lumini;
  final Color? culoareDesen;
  final List<_Iconita> iconite;
  final Map<(int, double), TextPainter> _glife = {};

  _PictorPlan({
    required this.timp,
    required this.derulare,
    required this.lumini,
    required this.culoareDesen,
    required this.iconite,
  }) : super(repaint: Listenable.merge([timp, ?derulare]));

  double get _decalaj =>
      (derulare != null && derulare!.hasClients) ? derulare!.offset : 0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = timp.value * 2 * math.pi;
    final w = size.width, h = size.height;
    canvas.clipRect(Offset.zero & size);

    // 1. Aurora: fiecare lumină pe propria traiectorie Lissajous.
    for (var i = 0; i < lumini.length; i++) {
      final f = i * 2.1;
      final centru = Offset(
        w * (0.5 + 0.38 * math.sin(t + f)),
        h * (0.45 + 0.35 * math.cos(t * (i.isEven ? 1 : 2) + f)),
      );
      final raza = math.max(w, h) * (0.55 + 0.1 * math.sin(t * 2 + f));
      final c = lumini[i];
      canvas.drawCircle(
        centru,
        raza,
        Paint()
          ..shader = RadialGradient(colors: [c, c.withAlpha(0)])
              .createShader(Rect.fromCircle(center: centru, radius: raza)),
      );
    }

    final desen = culoareDesen;
    if (desen == null) return;

    // 2. Iconițele: urcă în buclă, se leagănă și au paralaxă la derulare.
    final paralaxa = _decalaj * 0.35;
    for (final ic in iconite) {
      final drum = h + ic.marime * 2;
      final y =
          ((ic.y * drum - timp.value * drum * ic.viteza + paralaxa) % drum) -
          ic.marime;
      final x = w * ic.x + math.sin(t * 2 + ic.faza) * 10;
      final glifa = _glife.putIfAbsent((ic.simbol.codePoint, ic.marime), () {
        final p = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(ic.simbol.codePoint),
            style: TextStyle(
              fontFamily: ic.simbol.fontFamily,
              package: ic.simbol.fontPackage,
              fontSize: ic.marime,
              color: desen.withAlpha(
                (desen.a * 255 * 2.2).clamp(0, 255).round(),
              ),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        return p;
      });
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(ic.rotatie + math.sin(t + ic.faza) * 0.15);
      glifa.paint(canvas, Offset(-glifa.width / 2, -glifa.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PictorPlan old) =>
      old.lumini != lumini ||
      old.culoareDesen != culoareDesen ||
      old.iconite != iconite;
}
