import 'package:flutter/material.dart';
import 'package:asistenta_casnica/core/widgets/avatar.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/utils/etichete.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/core/widgets/imagine_fotografie.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/widgets/text_traductibil.dart';

// Componentele vizuale ale paginii de detalii a unei probleme.

/// Titlul unei secțiuni, cu numărul de elemente într-o bulină.
class TitluSectiune extends StatelessWidget {
  final String text;
  final int numar;
  const TitluSectiune(this.text, {super.key, required this.numar});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(
          color: cPrimarFin,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$numar',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

class ElementMeniu extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color culoare;
  const ElementMeniu(this.icon, this.text, {super.key, this.culoare = cText});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20, color: culoare),
      const SizedBox(width: 12),
      Flexible(
        child: Text(text, style: TextStyle(color: culoare)),
      ),
    ],
  );
}

/// Cardul de sus: categoria, titlul, starea, urgența, descrierea și autorul.
class CardDetaliiProblema extends StatelessWidget {
  final Problema problema;
  final String autor;
  const CardDetaliiProblema({
    super.key,
    required this.problema,
    required this.autor,
  });

  @override
  Widget build(BuildContext context) {
    final p = problema;
    final (textStare, fundalStare, culoareStare) = etichetaStare(p.stare);
    final (textUrgenta, culoareUrgenta) = etichetaUrgenta(p.urgenta);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cSuprafata.withAlpha(240),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: cPrimar.withAlpha(25),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cPrimarFin,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  iconitaCategorie(p.idCategorie),
                  size: 22,
                  color: cPrimar,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  categoriaDupaId(p.idCategorie)?.nume ??
                      context.t.faraCategorie,
                  style: const TextStyle(
                    color: cTextFin,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Pill(textStare, bg: fundalStare, fg: culoareStare),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            p.titlu,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.circle, size: 9, color: culoareUrgenta),
              const SizedBox(width: 6),
              Text(
                textUrgenta,
                style: TextStyle(
                  color: culoareUrgenta,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(p.descriere, style: const TextStyle(fontSize: 15, height: 1.5)),
          // Titlul și descrierea, traduse împreună, la cerere.
          TraducereLaCerere(
            key: ValueKey('traducere-problema-${p.id}'),
            text: '${p.titlu}\n\n${p.descriere}',
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: cTextFin.withAlpha(50)),
          const SizedBox(height: 14),
          Row(
            children: [
              AvatarInitiale(nume: autor, email: p.idAutor, raza: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      autor,
                      key: const Key('autor'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (p.dataPublicarii != null)
                      Text(
                        context.t.publicataPe(dataInRomana(p.dataPublicarii!)),
                        style: const TextStyle(color: cTextFin, fontSize: 13),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bara fixă de jos, ca într-o aplicație de mesaje: deschide formularul
/// pentru o soluție nouă.
class BaraPropunere extends StatelessWidget {
  final String nume;
  final String email;
  final VoidCallback onTap;
  const BaraPropunere({
    super.key,
    required this.nume,
    required this.email,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: cSuprafata,
      boxShadow: [
        BoxShadow(
          color: cPrimar.withAlpha(30),
          blurRadius: 16,
          offset: const Offset(0, -4),
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            AvatarInitiale(nume: nume, email: email, raza: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                button: true,
                label: context.t.propuneSolutie,
                excludeSemantics: true,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  child: InkWell(
                    key: const Key('bara_propunere'),
                    borderRadius: BorderRadius.circular(24),
                    onTap: onTap,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(18, 8, 6, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.t.propuneSolutieIndiciu,
                              style: TextStyle(color: cTextFin, fontSize: 15),
                            ),
                          ),
                          CircleAvatar(
                            radius: 17,
                            backgroundColor: cPrimar,
                            child: Icon(
                              Icons.lightbulb_outline,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// O fotografie a problemei: pătrat cu latura [latura] sau întreagă.
class ImagineProblema extends StatelessWidget {
  final String cale;
  final double? latura;
  final int? cacheWidth;
  const ImagineProblema(this.cale, {super.key, this.latura, this.cacheWidth});

  @override
  Widget build(BuildContext context) => ImagineFotografie(
    cale,
    latime: latura,
    inaltime: latura,
    fit: latura == null ? BoxFit.contain : BoxFit.cover,
    cacheWidth: cacheWidth,
  );
}

/// Fotografiile pe tot ecranul: glisare între ele și mărire cu două degete.
class GalerieFotografii extends StatefulWidget {
  final List<String> fisiere;
  final int initiala;
  const GalerieFotografii({
    super.key,
    required this.fisiere,
    this.initiala = 0,
  });

  @override
  State<GalerieFotografii> createState() => _GalerieFotografiiState();
}

class _GalerieFotografiiState extends State<GalerieFotografii> {
  late final _pagini = PageController(initialPage: widget.initiala);
  late int _curenta = widget.initiala;

  @override
  void dispose() {
    _pagini.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: context.t.butonInchide,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        context.t.xDinY(_curenta + 1, widget.fisiere.length),
        style: const TextStyle(color: Colors.white, fontSize: 16),
      ),
    ),
    body: PageView.builder(
      controller: _pagini,
      itemCount: widget.fisiere.length,
      onPageChanged: (i) => setState(() => _curenta = i),
      itemBuilder: (_, i) => InteractiveViewer(
        minScale: 1,
        maxScale: 5,
        child: Center(child: ImagineProblema(widget.fisiere[i])),
      ),
    ),
  );
}
