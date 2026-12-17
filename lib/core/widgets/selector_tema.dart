import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';

/// Selectorul „Aspect”: Ca sistemul / Luminos / Întunecat. Schimbă imediat
/// aspectul și îl salvează doar pe telefon (fără cont, fără bază de date).
class SelectorTema extends StatelessWidget {
  /// Implicit, aspectul aplicației ([temaAplicatie]).
  final ControlerTema? tema;
  const SelectorTema({super.key, this.tema});

  Future<void> _alege(BuildContext context, ControlerTema t, ModTema m) async {
    final mesageri = ScaffoldMessenger.maybeOf(context);
    final mesaj = context.t.temaNesalvata;
    if (!await t.schimba(m)) {
      mesageri
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(mesaj)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tema ?? temaAplicatie;
    final texte = context.t;
    return ListenableBuilder(
      listenable: t,
      builder: (context, _) => Container(
        key: const Key('selector_tema'),
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: cSuprafata,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: cUmbra.withAlpha(14),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(Icons.contrast_rounded, color: cPrimar, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    texte.temaAspect,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  // Numele opțiunii alese, sub titlu.
                  Text(
                    _eticheta(texte, t.mod),
                    key: const Key('tema_aleasa'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cTextFin, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            // Trei butoane-iconiță într-o „pastilă”; numele fiecăruia e
            // citit de cititorul de ecran și apare la apăsare lungă.
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: cFundal,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cContur),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (m, icon) in [
                    (ModTema.sistem, Icons.brightness_auto_rounded),
                    (ModTema.luminos, Icons.light_mode_rounded),
                    (ModTema.intunecat, Icons.dark_mode_rounded),
                  ])
                    _Optiune(
                      key: ValueKey('tema_${m.name}'),
                      icon: icon,
                      eticheta: _eticheta(texte, m),
                      aleasa: t.mod == m,
                      onTap: () => _alege(context, t, m),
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

String _eticheta(Texte t, ModTema m) => switch (m) {
  ModTema.sistem => t.temaModSistem,
  ModTema.luminos => t.temaModLuminos,
  ModTema.intunecat => t.temaModIntunecat,
};

class _Optiune extends StatelessWidget {
  final IconData icon;
  final String eticheta;
  final bool aleasa;
  final VoidCallback onTap;
  const _Optiune({
    super.key,
    required this.icon,
    required this.eticheta,
    required this.aleasa,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: aleasa,
    label: eticheta,
    excludeSemantics: true,
    child: Tooltip(
      message: eticheta,
      child: Material(
        color: aleasa ? cPrimar : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 38,
            child: Icon(icon, size: 20, color: aleasa ? cPePrimar : cTextFin),
          ),
        ),
      ),
    ),
  );
}
