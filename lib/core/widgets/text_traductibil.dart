import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/servicii/traducator.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';

/// Memoria traducerilor unui ecran. Stă doar în memorie, legată de ecran
/// (ruta): când ecranul se închide, dispare și ea. Aplicația nu scrie nimic
/// pe disc sau în baza de date (cache-ul din baza de date îl ține funcția
/// „rapid-api”, pe server; vezi [numeFunctieTraducere]).
class TraduceriEcran {
  final Traducator traducator;
  TraduceriEcran(this.traducator);

  final _traduceri = <(String, Limba), String>{};

  static final _peRuta = Expando<TraduceriEcran>('traduceri');
  static TraduceriEcran? _faraRuta;

  /// Memoria ecranului din care face parte [context].
  static TraduceriEcran pentru(BuildContext context) {
    final ruta = ModalRoute.of(context);
    if (ruta == null) return _faraRuta ??= TraduceriEcran(traducatorImplicit);
    return _peRuta[ruta] ??= TraduceriEcran(traducatorImplicit);
  }

  String? traducereGata(String text, Limba tinta) => _traduceri[(text, tinta)];

  /// Traduce [text] în [tinta], în bucăți de cel mult [limitaBucata]
  /// caractere (paragrafele separat: titlul separat de descriere), lipite
  /// la loc. Aruncă [TraducereException] dacă o bucată nu reușește.
  Future<String> traduce(String text, {required Limba tinta}) async {
    final gata = _traduceri[(text, tinta)];
    if (gata != null) return gata;
    final rezultat = StringBuffer();
    for (final b in imparteText(text)) {
      rezultat
        ..write(await traducator.traduce(b.text, tinta: tinta))
        ..write(b.separator);
    }
    return _traduceri[(text, tinta)] = rezultat.toString();
  }
}

enum _Stare { inchisa, seTraduce, deschisa }

/// Sub un text scris de un utilizator: dacă alfabetul lui arată altă limbă
/// decât limba interfeței, linkul „Arată traducerea” (doar pentru
/// utilizatorii conectați). Traducerea vine de la DeepL, prin funcția
/// Supabase „rapid-api”, la cerere, și se arată sub original, marcată
/// „Traducere automată (DeepL)”.
class TraducereLaCerere extends StatefulWidget {
  final String text;
  final EdgeInsetsGeometry padding;
  const TraducereLaCerere({
    super.key,
    required this.text,
    this.padding = const EdgeInsets.only(top: 6),
  });

  @override
  State<TraducereLaCerere> createState() => _TraducereLaCerereState();
}

class _TraducereLaCerereState extends State<TraducereLaCerere> {
  _Stare _stare = _Stare.inchisa;
  String? _traducere;
  String? _eroare;

  @override
  void didUpdateWidget(TraducereLaCerere old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _stare = _Stare.inchisa;
      _traducere = null;
      _eroare = null;
    }
  }

  Limba _limbaInterfetei(BuildContext context) =>
      Limba.din(context.t.localeName) ?? limbaCurenta;

  bool _conectat(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AuthScope>()
          ?.notifier
          ?.utilizator !=
      null;

  Future<void> _arata(Limba tinta) async {
    final memorie = TraduceriEcran.pentru(context);
    setState(() {
      _eroare = null;
      _stare = _Stare.seTraduce;
    });
    try {
      final t = await memorie.traduce(widget.text, tinta: tinta);
      if (!mounted) return;
      setState(() {
        _traducere = t;
        _stare = _Stare.deschisa;
      });
    } catch (e) {
      if (!mounted) return;
      final motiv = e is TraducereException
          ? e.motiv
          : MotivEsecTraducere.indisponibil;
      setState(() {
        _stare = _Stare.inchisa;
        _eroare = switch (motiv) {
          MotivEsecTraducere.indisponibil => tx.traducereIndisponibila,
          MotivEsecTraducere.limitaZilnica => tx.traducereLimitaZilnica,
          MotivEsecTraducere.plafon => tx.traducerePlafon,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final din = limbaDupaAlfabet(widget.text);
    final tinta = _limbaInterfetei(context);
    if (din == null || din == tinta || !_conectat(context)) {
      return const SizedBox.shrink();
    }
    return Padding(padding: widget.padding, child: _continut(tinta));
  }

  Widget _continut(Limba tinta) {
    final t = context.t;
    switch (_stare) {
      case _Stare.seTraduce:
        return Row(
          key: const Key('traducere_se_incarca'),
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: cPrimar),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                t.traducereInCurs,
                style: const TextStyle(color: cTextFin, fontSize: 12.5),
              ),
            ),
          ],
        );
      case _Stare.deschisa:
        return Container(
          key: const Key('traducere_automata'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          decoration: BoxDecoration(
            color: cPrimarFin.withAlpha(90),
            borderRadius: BorderRadius.circular(14),
            border: const Border(
              left: BorderSide(color: cAccentCald, width: 3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.translate_rounded,
                    size: 14,
                    color: cTextFin,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      t.traducereAutomata,
                      style: const TextStyle(
                        color: cTextFin,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(_traducere ?? '', style: const TextStyle(height: 1.45)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('arata_originalul'),
                  style: TextButton.styleFrom(
                    foregroundColor: cPrimar,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => setState(() => _stare = _Stare.inchisa),
                  child: Text(t.traducereOriginal),
                ),
              ),
            ],
          ),
        );
      case _Stare.inchisa:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              key: const Key('arata_traducerea'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => _arata(tinta),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      size: 15,
                      color: cPrimar,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      t.traducereArata,
                      style: const TextStyle(
                        color: cPrimar,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_eroare case final e?)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  e,
                  key: const Key('traducere_eroare'),
                  style: const TextStyle(color: cRisc, fontSize: 12.5),
                ),
              ),
          ],
        );
    }
  }
}
