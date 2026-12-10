import 'package:flutter/material.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/models/evaluare.dart';
import 'package:asistenta_casnica/data/models/vot.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';

// Componentele vizuale ale secțiunii „Soluții”.

/// Formularul din foaia de jos pentru o soluție nouă. [publica] întoarce
/// mesajul de eroare sau null dacă a reușit; atunci foaia se închide cu true.
class FormularPropunere extends StatefulWidget {
  final TextEditingController controller;
  final Future<String?> Function(String text) publica;
  const FormularPropunere({
    super.key,
    required this.controller,
    required this.publica,
  });

  @override
  State<FormularPropunere> createState() => _FormularPropunereState();
}

class _FormularPropunereState extends State<FormularPropunere> {
  String? _eroare;
  bool _sePublica = false;

  Future<void> _trimite() async {
    final eroare = ValidariSolutie.solutie(widget.controller.text);
    if (eroare != null) {
      setState(() => _eroare = eroare);
      return;
    }
    setState(() => _sePublica = true);
    String? rezultat;
    try {
      rezultat = await widget.publica(widget.controller.text);
    } catch (_) {
      rezultat = 'Soluția nu a putut fi publicată. Încearcă din nou.';
    }
    if (!mounted) return;
    if (rezultat == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _sePublica = false;
        _eroare = rezultat;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      16 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Propune o soluție',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Descrie pașii concret: ce să verifice, ce unelte trebuie, la ce să fie atent.',
            style: TextStyle(color: cTextFin, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('propune_solutie'),
            controller: widget.controller,
            autofocus: true,
            minLines: 5,
            maxLines: 10,
            maxLength: ValidariSolutie.solutieMax,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_eroare != null) {
                setState(
                  () =>
                      _eroare = ValidariSolutie.solutie(widget.controller.text),
                );
              }
            },
            decoration: InputDecoration(
              hintText: 'Ex.: Închide robinetul de sub chiuvetă, apoi…',
              errorText: _eroare,
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _sePublica ? null : _trimite,
            style: FilledButton.styleFrom(
              backgroundColor: cPrimar,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
            ),
            icon: _sePublica
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: const Text(
              'Publică soluția',
              style: TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    ),
  );
}

class StareGoalaSolutii extends StatelessWidget {
  final VoidCallback? onPropune;
  const StareGoalaSolutii({super.key, required this.onPropune});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
    decoration: BoxDecoration(
      color: cSuprafata.withAlpha(170),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: cPrimarFin, width: 1.5),
    ),
    child: Column(
      children: [
        const CircleAvatar(
          radius: 28,
          backgroundColor: cPrimarFin,
          child: Icon(Icons.lightbulb_outline, color: cPrimar, size: 28),
        ),
        const SizedBox(height: 14),
        const Text(
          'Nicio soluție încă. Fii primul care ajută.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        if (onPropune != null) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onPropune,
            style: OutlinedButton.styleFrom(
              foregroundColor: cText,
              side: const BorderSide(color: cPrimar),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Propune o soluție'),
          ),
        ],
      ],
    ),
  );
}

class InformatieSolutii extends StatelessWidget {
  final String text;
  const InformatieSolutii(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: cPrimarFin.withAlpha(150),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 20, color: cPrimar),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 14, height: 1.4)),
        ),
      ],
    ),
  );
}

class Insigna extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color fundal;
  final Color culoare;
  const Insigna(
    this.icon,
    this.text, {
    super.key,
    required this.fundal,
    required this.culoare,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: fundal,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: culoare),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            color: culoare,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

/// 👍 n   👎 n — butonul plin arată votul utilizatorului.
class Voturi extends StatelessWidget {
  final RezumatVoturi rezumat;
  final VoidCallback? onLike;
  final VoidCallback? onDislike;
  final bool mic;
  const Voturi({
    super.key,
    required this.rezumat,
    required this.onLike,
    required this.onDislike,
    this.mic = false,
  });

  @override
  Widget build(BuildContext context) {
    final marime = mic ? 16.0 : 20.0;
    Widget buton({
      required bool activ,
      required IconData plin,
      required IconData gol,
      required int numar,
      required String eticheta,
      required Color culoare,
      required VoidCallback? onTap,
    }) => Semantics(
      button: onTap != null,
      selected: activ,
      label: '$eticheta: $numar',
      excludeSemantics: true,
      child: Tooltip(
        message: eticheta,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: mic ? 4 : 6,
            ),
            decoration: BoxDecoration(
              color: activ ? culoare.withAlpha(30) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  activ ? plin : gol,
                  size: marime,
                  color: activ ? culoare : cTextFin,
                ),
                const SizedBox(width: 5),
                Text(
                  '$numar',
                  style: TextStyle(
                    fontSize: mic ? 12 : 14,
                    color: activ ? culoare : cTextFin,
                    fontWeight: activ ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        buton(
          activ: rezumat.votulMeu == true,
          plin: Icons.thumb_up,
          gol: Icons.thumb_up_outlined,
          numar: rezumat.likes,
          eticheta: 'Îmi place',
          culoare: cVerde,
          onTap: onLike,
        ),
        const SizedBox(width: 2),
        buton(
          activ: rezumat.votulMeu == false,
          plin: Icons.thumb_down,
          gol: Icons.thumb_down_outlined,
          numar: rezumat.dislikes,
          eticheta: 'Nu îmi place',
          culoare: cRisc,
          onTap: onDislike,
        ),
      ],
    );
  }
}

/// „★ 4,3 · 12 evaluări” sau „Nicio evaluare”.
class MediaEvaluari extends StatelessWidget {
  final RezumatEvaluari ev;
  const MediaEvaluari(this.ev, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = switch (ev.numar) {
      0 => 'Nicio evaluare',
      1 => '1 evaluare',
      < 20 && final n => '$n evaluări',
      final n => '$n de evaluări',
    };
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        children: [
          Icon(
            ev.numar == 0 ? Icons.star_border_rounded : Icons.star_rounded,
            size: 20,
            color: cStea,
          ),
          const SizedBox(width: 4),
          if (ev.numar > 0) ...[
            Text(
              ev.medie.toStringAsFixed(1).replaceAll('.', ','),
              key: const Key('media_evaluari'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const Text('  ·  ', style: TextStyle(color: cTextFin)),
          ],
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: cTextFin, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// „Nota ta:” și cinci stele; stelele pline arată nota dată.
class NotaMea extends StatelessWidget {
  final int? nota;
  final void Function(int)? onNota;
  const NotaMea({super.key, required this.nota, required this.onNota});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
    child: Row(
      children: [
        Text(
          nota == null ? 'Evaluează:' : 'Nota ta:',
          style: const TextStyle(color: cTextFin, fontSize: 13),
        ),
        const SizedBox(width: 4),
        for (var i = 1; i <= 5; i++)
          Semantics(
            button: true,
            selected: (nota ?? 0) >= i,
            label: 'Nota $i',
            excludeSemantics: true,
            child: Tooltip(
              message: 'Nota $i',
              child: InkResponse(
                radius: 20,
                onTap: onNota == null ? null : () => onNota!(i),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    (nota ?? 0) >= i
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 28,
                    color: cStea,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
