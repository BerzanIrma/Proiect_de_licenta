import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Raportează o problemă, o soluție sau un comentariu: verifică dacă
/// utilizatorul l-a raportat deja, deschide fereastra cu motivul și textul
/// opțional, salvează raportarea și arată rezultatul într-un mesaj.
Future<void> raporteazaContinut(
  BuildContext context, {
  required ProblemeRepository repo,
  required TipContinut tip,
  required String idContinut,
  required String idUtilizator,
}) async {
  final mesageri = ScaffoldMessenger.of(context);
  void mesaj(String text) => mesageri
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  try {
    if (await repo.aRaportat(
      tip: tip,
      idContinut: idContinut,
      idUtilizator: idUtilizator,
    )) {
      mesaj(_dejaRaportat(tip));
      return;
    }
  } catch (_) {
    // Dacă verificarea eșuează, repository-ul refuză oricum duplicatul.
  }
  if (!context.mounted) return;

  final ales = await showDialog<(MotivRaportare, String)>(
    context: context,
    builder: (_) => _DialogRaportare(tip: tip),
  );
  if (ales == null) return;

  try {
    await repo.raporteaza(
      tip: tip,
      idContinut: idContinut,
      idUtilizator: idUtilizator,
      motiv: ales.$1,
      text: ales.$2,
    );
    mesaj(tx.raportareTrimisa);
  } on RaportareDuplicataException {
    mesaj(_dejaRaportat(tip));
  } catch (e) {
    mesaj(mesajEroare(e, tx.raportareEsuata));
  }
}

String _dejaRaportat(TipContinut tip) => switch (tip) {
  TipContinut.problema => tx.raportareDejaProblema,
  TipContinut.solutie => tx.raportareDejaSolutie,
  TipContinut.comentariu => tx.raportareDejaComentariu,
};

class _DialogRaportare extends StatefulWidget {
  final TipContinut tip;
  const _DialogRaportare({required this.tip});

  @override
  State<_DialogRaportare> createState() => _DialogRaportareState();
}

class _DialogRaportareState extends State<_DialogRaportare> {
  MotivRaportare? _motiv;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _titlu => switch (widget.tip) {
    TipContinut.problema => context.t.raporteazaProblema,
    TipContinut.solutie => context.t.raporteazaSolutia,
    TipContinut.comentariu => context.t.raporteazaComentariul,
  };

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: cSuprafata,
    title: Text(_titlu),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t.raportareDeCe, style: TextStyle(color: cTextFin)),
        const SizedBox(height: 4),
        RadioGroup<MotivRaportare>(
          groupValue: _motiv,
          onChanged: (m) => setState(() => _motiv = m),
          child: Column(
            children: [
              for (final m in MotivRaportare.values)
                RadioListTile<MotivRaportare>(
                  key: Key('motiv_${m.name}'),
                  value: m,
                  title: Text(m.denumire),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: cPrimar,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('text_raportare'),
          controller: _text,
          minLines: 2,
          maxLines: 5,
          maxLength: ProblemeRepository.textRaportareMax,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: context.t.raportareDetalii),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t.butonAnuleaza, style: TextStyle(color: cText)),
      ),
      FilledButton(
        key: const Key('trimite_raportarea'),
        onPressed: _motiv == null
            ? null
            : () => Navigator.pop(context, (_motiv!, _text.text)),
        style: FilledButton.styleFrom(backgroundColor: cRisc),
        child: Text(context.t.butonRaporteaza),
      ),
    ],
  );
}
