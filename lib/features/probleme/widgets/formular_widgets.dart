import 'dart:io';

import 'package:flutter/material.dart';
import 'package:asistenta_casnica/core/utils/etichete.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';

// Componentele vizuale ale formularului „Problemă nouă” / „Modifică problema”.

/// Introducerea de sus, cu bara „x din 4 completate”.
class AntetFormular extends StatelessWidget {
  final bool modificare;
  final int completate;
  const AntetFormular({
    super.key,
    required this.modificare,
    required this.completate,
  });

  static const _total = 4;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          modificare ? 'Actualizează detaliile' : 'Ce s-a stricat?',
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w300),
        ),
        const SizedBox(height: 4),
        const Text(
          'Cu cât dai mai multe detalii, cu atât primești soluții mai bune.',
          style: TextStyle(color: cTextFin, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: completate / _total),
                  duration: const Duration(milliseconds: 250),
                  builder: (_, v, _) => LinearProgressIndicator(
                    key: const Key('progres_formular'),
                    value: v,
                    minHeight: 6,
                    color: completate == _total ? cVerde : cPrimar,
                    backgroundColor: cPrimarFin,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '$completate din $_total completate',
              key: const Key('completate'),
              style: const TextStyle(color: cTextFin, fontSize: 12),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Un pas al formularului, într-un card: număr (bifă când e complet),
/// titlu, un indiciu scurt și conținutul.
class CardSectiune extends StatelessWidget {
  final int numar;
  final String titlu;
  final String? indiciu;
  final bool complet;
  final Widget? dreapta;
  final Widget child;
  const CardSectiune({
    super.key,
    required this.numar,
    required this.titlu,
    required this.complet,
    required this.child,
    this.indiciu,
    this.dreapta,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
    decoration: BoxDecoration(
      color: cSuprafata.withAlpha(235),
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: cPrimar.withAlpha(18),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: complet ? cVerde : cPrimarFin,
                shape: BoxShape.circle,
              ),
              child: complet
                  ? const Icon(
                      Icons.check,
                      size: 16,
                      color: Colors.white,
                      semanticLabel: 'Completat',
                    )
                  : Text(
                      '$numar',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                titlu,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ?dreapta,
          ],
        ),
        if (indiciu != null)
          Padding(
            padding: const EdgeInsets.only(left: 36, top: 2),
            child: Text(
              indiciu!,
              style: const TextStyle(
                color: cTextFin,
                fontSize: 13,
                height: 1.3,
              ),
            ),
          ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

/// Pune mesajul de eroare sub un grup de opțiuni, ca la câmpurile de text.
class CuEroare extends StatelessWidget {
  final String? eroare;
  final Widget child;
  const CuEroare({super.key, required this.eroare, required this.child});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      child,
      if (eroare != null)
        Padding(
          padding: const EdgeInsets.only(left: 12, top: 8),
          child: Text(
            eroare!,
            style: const TextStyle(color: cRisc, fontSize: 12),
          ),
        ),
    ],
  );
}

class PlacaCategorie extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool selectata;
  final bool sugerata;
  final VoidCallback onTap;
  const PlacaCategorie({
    super.key,
    required this.text,
    required this.icon,
    required this.selectata,
    required this.sugerata,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selectata,
    child: Material(
      color: selectata ? cPrimar : cFundal,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: sugerata
                  ? cPrimar
                  : (selectata ? cPrimar : cTextFin.withAlpha(40)),
              width: sugerata ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: selectata ? Colors.white.withAlpha(40) : cPrimarFin,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: selectata ? Colors.white : cPrimar,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selectata ? Colors.white : cText,
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: selectata ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (sugerata)
                const Icon(
                  Icons.auto_awesome,
                  size: 16,
                  color: cStea,
                  semanticLabel: 'Sugerată',
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class PlacaUrgenta extends StatelessWidget {
  final String text;
  final String descriere;
  final Color culoare;
  final bool selectata;
  final VoidCallback onTap;
  const PlacaUrgenta({
    super.key,
    required this.text,
    required this.descriere,
    required this.culoare,
    required this.selectata,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selectata,
    child: Material(
      color: selectata ? culoare.withAlpha(28) : cFundal,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selectata ? culoare : cTextFin.withAlpha(40),
              width: selectata ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.circle, size: 10, color: culoare),
                  const Spacer(),
                  if (selectata)
                    Icon(Icons.check_circle, size: 18, color: culoare),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                text,
                style: TextStyle(
                  color: selectata ? culoare : cText,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                descriere,
                style: const TextStyle(
                  color: cTextFin,
                  fontSize: 12,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

const double laturaMiniatura = 88;

class MiniaturaFoto extends StatelessWidget {
  final String cale;
  final int numar;
  final VoidCallback onElimina;
  const MiniaturaFoto({
    super.key,
    required this.cale,
    required this.numar,
    required this.onElimina,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: laturaMiniatura,
    height: laturaMiniatura,
    child: Stack(
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(
              File(cale),
              fit: BoxFit.cover,
              cacheWidth: 264, // 88 px × 3, nu încărcăm poza întreagă
              semanticLabel: 'Fotografia $numar',
              errorBuilder: (_, _, _) => Container(
                color: cSuprafata,
                child: const Icon(Icons.broken_image_outlined, color: cTextFin),
              ),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: Material(
            color: Colors.black54,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onElimina,
              child: Tooltip(
                message: 'Elimină fotografia $numar',
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class ButonAdaugaFoto extends StatelessWidget {
  final VoidCallback? onTap;
  const ButonAdaugaFoto({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: cPrimar, width: 1.5),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        onTap: onTap,
        child: const SizedBox(
          width: laturaMiniatura,
          height: laturaMiniatura,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: cPrimarFin,
                child: Icon(
                  Icons.add_a_photo_outlined,
                  color: cPrimar,
                  size: 18,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Adaugă',
                style: TextStyle(
                  color: cText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Problemele existente asemănătoare cu ce scrie utilizatorul. Nu blochează
/// nimic: utilizatorul poate publica oricând.
class ProblemeSimilare extends StatelessWidget {
  final bool arata;
  final List<Problema> probleme;
  final Map<String, int> numarSolutii;
  final void Function(Problema) onDeschide;
  const ProblemeSimilare({
    super.key,
    required this.arata,
    required this.probleme,
    required this.numarSolutii,
    required this.onDeschide,
  });

  @override
  Widget build(BuildContext context) {
    if (!arata) return const SizedBox.shrink();
    if (probleme.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(8, 0, 8, 14),
        child: Row(
          children: [
            Icon(Icons.search_off_rounded, size: 16, color: cTextFin),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Nu s-au găsit probleme similare.',
                style: TextStyle(color: cTextFin, fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      key: const Key('probleme_similare'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: cSuprafata,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cPrimarFin, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.manage_search_rounded, color: cStea, size: 20),
              SizedBox(width: 8),
              Text(
                'Probleme similare',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 2, bottom: 6),
            child: Text(
              'Poate cineva a avut deja aceeași problemă. Poți publica oricum.',
              style: TextStyle(color: cTextFin, fontSize: 12, height: 1.3),
            ),
          ),
          for (final p in probleme)
            RandSimilar(
              problema: p,
              numarSolutii: numarSolutii[p.id] ?? 0,
              onTap: () => onDeschide(p),
            ),
        ],
      ),
    );
  }
}

class RandSimilar extends StatelessWidget {
  final Problema problema;
  final int numarSolutii;
  final VoidCallback onTap;
  const RandSimilar({
    super.key,
    required this.problema,
    required this.numarSolutii,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = problema;
    final (textStare, fundal, culoare) = etichetaStare(p.stare);
    return InkWell(
      key: ValueKey('similara-${p.id}'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: cPrimarFin,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                iconitaCategorie(p.idCategorie),
                size: 19,
                color: cPrimar,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.titlu,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        categoriaDupaId(p.idCategorie)?.denumire ??
                            'Fără categorie',
                        style: const TextStyle(color: cTextFin, fontSize: 12),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: fundal,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          textStare,
                          style: TextStyle(color: culoare, fontSize: 11),
                        ),
                      ),
                      Text(switch (numarSolutii) {
                        0 => 'Nicio soluție',
                        1 => '1 soluție',
                        < 20 && final n => '$n soluții',
                        final n => '$n de soluții',
                      }, style: const TextStyle(color: cTextFin, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: cTextFin),
          ],
        ),
      ),
    );
  }
}
