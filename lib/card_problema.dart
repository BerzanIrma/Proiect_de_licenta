import 'package:flutter/material.dart';

import 'banner_risc.dart';
import 'categorie_iconita.dart';
import 'data/categorii.dart';
import 'models/problema.dart';
import 'risc.dart';
import 'theme.dart';
import 'widgets.dart';

/// Cardul unei probleme în liste (Acasă, Căutare, Salvate): iconița
/// categoriei, titlul, etichetele, urgența și numărul de soluții.
/// [dreapta] e un buton opțional (ex. eliminare din salvate).
class CardProblema extends StatelessWidget {
  final Problema problema;
  final int numarSolutii;
  final VoidCallback onTap;
  final Widget? dreapta;
  const CardProblema({
    super.key,
    required this.problema,
    required this.numarSolutii,
    required this.onTap,
    this.dreapta,
  });

  static const _urgenta = <NivelUrgenta, (String, Color)>{
    NivelUrgenta.scazut: ('Urgență scăzută', cGreenFg),
    NivelUrgenta.mediu: ('Urgență medie', cOrange),
    NivelUrgenta.ridicat: ('Urgență ridicată', cWarnFg),
  };

  @override
  Widget build(BuildContext context) {
    final categorie = categoriaDupaId(problema.idCategorie);
    final (eticheta, culoare) = _urgenta[problema.urgenta]!;
    final rezolvata = problema.stare == StareProblema.rezolvata;

    return SoftCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [cGoldSoft, cGold]),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(iconitaCategorie(problema.idCategorie), size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      problema.titlu,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Pill(categorie?.denumire ?? 'Fără categorie'),
                        if (rezolvata)
                          const Pill('Soluționată', bg: cGreenBg, fg: cGreenFg),
                        if (problema.stare == StareProblema.inCompletare)
                          const Pill('În completare', bg: cGoldSoft),
                        Text(
                          '● $eticheta',
                          style: TextStyle(color: culoare, fontSize: 13),
                        ),
                        Text(
                          _textSolutii(numarSolutii),
                          style: const TextStyle(
                            color: cBrownSoft,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ?dreapta,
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
