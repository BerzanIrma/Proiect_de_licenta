import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/banner_risc.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/utils/etichete.dart';
import 'package:asistenta_casnica/core/utils/risc.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';

/// Cardul unei probleme în liste (Acasă, Căutare, Salvate): iconița
/// categoriei, titlul, etichetele, urgența și numărul de soluții.
/// [dreapta] e un buton opțional (ex. eliminare din salvate).
class CardProblema extends StatelessWidget {
  final Problema problema;

  /// null = numărul nu se arată (ex. în lista administratorului).
  final int? numarSolutii;
  final VoidCallback onTap;
  final Widget? dreapta;
  const CardProblema({
    super.key,
    required this.problema,
    required this.numarSolutii,
    required this.onTap,
    this.dreapta,
  });

  @override
  Widget build(BuildContext context) {
    final categorie = categoriaDupaId(problema.idCategorie);
    final (eticheta, culoare) = etichetaUrgenta(problema.urgenta);
    final rezolvata = problema.stare == StareProblema.rezolvata;

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: rezolvata ? cVerdeFundal : cPrimarFin,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  rezolvata
                      ? Icons.task_alt_rounded
                      : iconitaCategorie(problema.idCategorie),
                  size: 25,
                  color: rezolvata ? cVerde : cPrimar,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (categorie?.denumire ?? 'Fără categorie').toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: cTextFin,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      problema.titlu,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              ?dreapta,
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (rezolvata)
                const Pill('Soluționată', bg: cVerdeFundal, fg: cVerde),
              if (problema.stare == StareProblema.inCompletare)
                const Pill('În completare', bg: cAtentieFundal, fg: cAtentie),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: culoare.withAlpha(22),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '● $eticheta',
                  style: TextStyle(
                    color: culoare,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (numarSolutii case final numar?)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 14,
                      color: cTextFin,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _textSolutii(numar),
                      style: const TextStyle(color: cTextFin, fontSize: 12.5),
                    ),
                  ],
                ),
            ],
          ),
          if (areRisc(problema.titlu, problema.descriere)) ...[
            const SizedBox(height: 10),
            const BannerRisc(compact: true),
          ],
        ],
      ),
    );
  }

  static String _textSolutii(int n) => switch (n) {
    0 => 'Nicio soluție',
    1 => '1 soluție',
    < 20 => '$n soluții',
    _ => '$n de soluții',
  };
}
