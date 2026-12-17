import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/data/models/statistici_admin.dart';

/// Înălțimea fiecărei bare (0–[maxim]): proporțional cu cea mai mare
/// valoare; o zi cu cel puțin o problemă are o bară vizibilă (minim 4 px),
/// o zi cu 0 nu are bară. Toate zero → toate 0.
List<double> inaltimiBare(List<int> valori, double maxim) {
  final cea = valori.fold<int>(0, math.max);
  if (cea == 0) return [for (final _ in valori) 0];
  return [
    for (final v in valori)
      v <= 0 ? 0 : math.max(4, maxim * v / cea).toDouble(),
  ];
}

/// Eticheta pentru cititorul de ecran: total, maxim și ziua lui.
String rezumatGrafic(List<ZiStatistica> zile) {
  final total = zile.fold<int>(0, (s, z) => s + z.numar);
  if (total == 0) return tx.adminGraficGol;
  final max = zile.reduce((a, b) => b.numar >= a.numar ? b : a);
  return tx.adminGraficRezumat(total, max.numar, dataInRomana(max.zi));
}

/// Graficul „probleme noi pe zi”: bare rotunjite, ziua de azi în auriu,
/// etichete la prima zi, la mijloc și azi, numărul deasupra barei maxime.
class GraficZile extends StatelessWidget {
  final List<ZiStatistica> zile;
  const GraficZile(this.zile, {super.key});

  static const inaltime = 150.0;

  @override
  Widget build(BuildContext context) {
    final total = zile.fold<int>(0, (s, z) => s + z.numar);
    if (zile.isEmpty || total == 0) {
      return Padding(
        key: const Key('grafic_gol'),
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Row(
          children: [
            const Icon(Icons.bar_chart_rounded, color: cTextFin),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.t.adminGraficGol,
                style: const TextStyle(color: cTextFin),
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      key: const Key('grafic_zile'),
      label: rezumatGrafic(zile),
      excludeSemantics: true,
      child: SizedBox(
        height: inaltime + 40,
        width: double.infinity,
        child: CustomPaint(painter: _PictorGrafic(zile)),
      ),
    );
  }
}

class _PictorGrafic extends CustomPainter {
  final List<ZiStatistica> zile;
  _PictorGrafic(this.zile);

  static String _scurt(DateTime d) => '${d.day}.${d.month}';

  void _text(
    Canvas canvas,
    String s,
    Offset centru,
    TextStyle stil, {
    bool deasupra = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: stil),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        centru.dx - tp.width / 2,
        deasupra ? centru.dy - tp.height : centru.dy,
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const sus = 18.0; // loc pentru numărul de deasupra
    const jos = 22.0; // loc pentru etichetele zilelor
    final zona = size.height - sus - jos;
    final n = zile.length;
    final pas = size.width / n;
    final latime = math.min(18.0, pas * 0.62);
    final inaltimi = inaltimiBare([for (final z in zile) z.numar], zona);
    final maxIndex = zile.indexWhere(
      (z) => z.numar == zile.map((e) => e.numar).reduce(math.max),
    );
    final baza = sus + zona;

    canvas.drawLine(
      Offset(0, baza),
      Offset(size.width, baza),
      Paint()
        ..color = cContur
        ..strokeWidth = 1,
    );

    for (var i = 0; i < n; i++) {
      final x = pas * i + pas / 2;
      final h = inaltimi[i];
      if (h > 0) {
        final azi = i == n - 1;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x - latime / 2, baza - h, latime, h),
            topLeft: const Radius.circular(6),
            topRight: const Radius.circular(6),
          ),
          Paint()..color = azi ? cAccentCald : cPrimar.withAlpha(200),
        );
      }
      if (i == maxIndex) {
        _text(
          canvas,
          '${zile[i].numar}',
          Offset(x, baza - h - 2),
          const TextStyle(
            color: cText,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
          deasupra: true,
        );
      }
      if (i == 0 || i == n ~/ 2 || i == n - 1) {
        _text(
          canvas,
          _scurt(zile[i].zi),
          Offset(x, baza + 6),
          const TextStyle(color: cTextFin, fontSize: 11),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PictorGrafic old) => old.zile != zile;
}
