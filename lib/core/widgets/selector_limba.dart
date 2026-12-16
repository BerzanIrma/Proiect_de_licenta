import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';

/// Selectorul „Limba / Язык”: schimbă imediat limba interfeței și, pentru
/// un utilizator conectat, o salvează în „profiluri.limba”. Eticheta e în
/// ambele limbi, ca s-o găsească oricine.
class SelectorLimba extends StatelessWidget {
  /// Pe fundal închis (antetul administratorului).
  final bool peFundalInchis;
  const SelectorLimba({super.key, this.peFundalInchis = false});

  Future<void> _alege(BuildContext context, Limba l) async {
    final auth = AuthScope.of(context);
    if (auth.limba == l) return;
    final mesageri = ScaffoldMessenger.maybeOf(context);
    final salvata = await auth.schimbaLimba(l);
    if (!salvata) {
      mesageri
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tx.limbaNesalvata)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final actuala = AuthScope.of(context).limba;
    return Container(
      key: const Key('selector_limba'),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: cSuprafata,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: cPrimar.withAlpha(14),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.translate_rounded, color: cPrimar, size: 22),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Limba / Язык',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          for (final l in Limba.values)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                key: ValueKey('limba_${l.name}'),
                label: Text(l.nume),
                selected: actuala == l,
                showCheckmark: false,
                selectedColor: cPrimar,
                backgroundColor: cFundal,
                side: BorderSide(color: actuala == l ? cPrimar : cContur),
                labelStyle: TextStyle(
                  color: actuala == l ? Colors.white : cText,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => _alege(context, l),
              ),
            ),
        ],
      ),
    );
  }
}
