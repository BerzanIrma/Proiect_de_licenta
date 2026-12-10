import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';

/// Lista raportărilor, pentru administrator: cele în așteptare primele,
/// apoi cele rezolvate, fiecare grup de la cea mai nouă. Apăsarea pe o
/// raportare deschide conținutul raportat.
class RaportariScreen extends StatefulWidget {
  final ProblemeRepository? probleme;
  final SolutiiRepository? solutii;
  const RaportariScreen({super.key, this.probleme, this.solutii});

  @override
  State<RaportariScreen> createState() => _RaportariScreenState();
}

/// Ordinea din listă: în așteptare primele, apoi după dată, descrescător.
List<Raportare> ordoneazaRaportari(Iterable<Raportare> raportari) =>
    raportari.toList()..sort((a, b) {
      final stare = a.stare.index.compareTo(b.stare.index);
      return stare != 0 ? stare : b.data.compareTo(a.data);
    });

class _RaportariScreenState extends State<RaportariScreen> {
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii =
      widget.solutii ?? SolutiiRepository(probleme: _probleme);

  List<Raportare>? _lista; // null = se încarcă
  bool _eroare = false;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  Future<void> _incarca() async {
    try {
      final lista = ordoneazaRaportari(await _probleme.raportari());
      if (mounted) {
        setState(() {
          _lista = lista;
          _eroare = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _eroare = true);
    }
  }

  void _mesaj(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Găsește problema în care se află conținutul raportat și o deschide.
  /// Pentru un comentariu, discuția soluției lui apare deschisă.
  Future<void> _deschide(Raportare r) async {
    try {
      String? idProblema;
      String? discutie;
      switch (r.tip) {
        case TipContinut.problema:
          idProblema = r.idContinut;
        case TipContinut.solutie:
          final s = await _solutii.solutieDupaId(r.idContinut);
          if (s == null || s.stearsa) {
            return _mesaj('Soluția raportată a fost ștearsă.');
          }
          idProblema = s.idProblema;
        case TipContinut.comentariu:
          final c = await _solutii.comentariuDupaId(r.idContinut);
          if (c == null || c.sters) {
            return _mesaj('Comentariul raportat a fost șters.');
          }
          final s = await _solutii.solutieDupaId(c.idSolutie);
          if (s == null || s.stearsa) {
            return _mesaj('Soluția acestui comentariu a fost ștearsă.');
          }
          idProblema = s.idProblema;
          discutie = s.id;
      }
      final p = (await _probleme.toate())
          .where((p) => p.id == idProblema)
          .firstOrNull;
      if (!mounted) return;
      if (p == null || p.stare == StareProblema.eliminata) {
        return _mesaj('Problema a fost ștearsă.');
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProblemDetailScreen(
            problema: p,
            probleme: _probleme,
            solutii: _solutii,
            discutieDeschisa: discutie,
          ),
        ),
      );
      await _incarca();
    } catch (_) {
      if (mounted) {
        _mesaj('Conținutul nu a putut fi deschis. Încearcă din nou.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    final inAsteptare =
        lista?.where((r) => r.stare == StareRaportare.inAsteptare).length ?? 0;
    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Raportări',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        body: RefreshIndicator(
          color: cText,
          onRefresh: _incarca,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              if (_eroare)
                const _Mesaj(
                  'Raportările nu au putut fi încărcate. Trage în jos ca să reîncerci.',
                )
              else if (lista == null)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator(color: cText)),
                )
              else if (lista.isEmpty)
                const _Mesaj('Nu există nicio raportare.')
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Text(
                    inAsteptare == 1
                        ? '1 raportare în așteptare'
                        : '$inAsteptare raportări în așteptare',
                    key: const Key('numar_in_asteptare'),
                    style: const TextStyle(color: cTextFin),
                  ),
                ),
                for (final r in lista)
                  _CardRaportare(
                    key: ValueKey('raportare-${r.id}'),
                    raportare: r,
                    onTap: () => _deschide(r),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

(String, IconData) _tip(TipContinut t) => switch (t) {
  TipContinut.problema => ('Problemă', Icons.report_outlined),
  TipContinut.solutie => ('Soluție', Icons.lightbulb_outline),
  TipContinut.comentariu => ('Comentariu', Icons.chat_bubble_outline),
};

class _CardRaportare extends StatelessWidget {
  final Raportare raportare;
  final VoidCallback onTap;
  const _CardRaportare({
    super.key,
    required this.raportare,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = raportare;
    final (tip, icon) = _tip(r.tip);
    final asteapta = r.stare == StareRaportare.inAsteptare;
    return SoftCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: cPrimarFin,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: cPrimar),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tip,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Pill(
                r.stare.denumire,
                bg: asteapta ? cAtentieFundal : cVerdeFundal,
                fg: asteapta ? cAtentie : cVerde,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'Motiv: ',
                  style: TextStyle(color: cTextFin),
                ),
                TextSpan(
                  text: r.motiv.denumire,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            r.text ?? 'Fără detalii.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: r.text == null ? cTextFin : cText,
              fontStyle: r.text == null ? FontStyle.italic : null,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            dataSiOra(r.data),
            style: const TextStyle(color: cTextFin, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Mesaj extends StatelessWidget {
  final String text;
  const _Mesaj(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 40),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: cTextFin, fontSize: 14, height: 1.4),
    ),
  );
}
