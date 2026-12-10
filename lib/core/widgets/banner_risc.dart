import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';

const textRiscTitlu = 'Recomandăm un specialist pentru această problemă.';
const textRiscActiune =
    'Dacă există un pericol imediat, oprește activitatea nesigură (de exemplu, '
    'întrerupe curentul sau gazul, dacă poți face asta în siguranță) și, după caz, '
    'sună la 112.';
const textRiscNota =
    'Sfaturile membrilor nu sunt consultanță profesională. Lipsa acestui '
    'avertisment nu garantează că situația e sigură.';

/// Bannerul roșu de risc. [compact] (pe carduri) arată doar titlul.
class BannerRisc extends StatelessWidget {
  final bool compact;
  const BannerRisc({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Container(
        key: const Key('banner_risc_compact'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: cRiscFundal,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: cRisc, size: 18),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                textRiscTitlu,
                style: TextStyle(
                  color: cRisc,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        key: const Key('banner_risc'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cRiscFundal,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cRisc.withAlpha(90)),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, color: cRisc, size: 24),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    textRiscTitlu,
                    style: TextStyle(
                      color: cRisc,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    textRiscActiune,
                    style: TextStyle(color: cRisc, fontSize: 13, height: 1.4),
                  ),
                  SizedBox(height: 6),
                  Text(
                    textRiscNota,
                    style: TextStyle(
                      color: cRisc,
                      fontSize: 12,
                      height: 1.4,
                      fontStyle: FontStyle.italic,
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
}
