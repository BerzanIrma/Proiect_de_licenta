import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Gestionare: categoriile (loc rezervat pentru pasul 11c) și jurnalul
/// acțiunilor administratorilor (`jurnal_admin`).
class GestionareScreen extends StatefulWidget {
  final AdministrareRepository repo;
  final int versiune;
  const GestionareScreen({super.key, required this.repo, this.versiune = 0});

  @override
  State<GestionareScreen> createState() => _GestionareScreenState();
}

class _GestionareScreenState extends State<GestionareScreen> {
  List<IntrareJurnal>? _jurnal;
  String? _eroare;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(GestionareScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) _incarca();
  }

  Future<void> _incarca() async {
    try {
      final jurnal = await widget.repo.jurnal();
      if (!mounted) return;
      setState(() {
        _jurnal = jurnal;
        _eroare = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _eroare = mesajAdministrare(e, context.t.adminJurnalNeincarcat),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final jurnal = _jurnal;
    final acum = DateTime.now();
    final saptamana = jurnal
        ?.where((j) => acum.difference(j.data).inDays < 7)
        .length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        color: cText,
        onRefresh: _incarca,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 120),
          children: [
            AntetAdmin(
              titlu: context.t.adminGestionare,
              subtitlu: context.t.adminGestionareSubtitlu,
              icon: Icons.tune_rounded,
              jos: Row(
                children: [
                  PlacaStatistica(
                    valoare: jurnal == null ? '–' : '${jurnal.length}',
                    eticheta: context.t.adminActiuniJurnal,
                    icon: Icons.history_rounded,
                  ),
                  const SizedBox(width: 10),
                  PlacaStatistica(
                    valoare: saptamana == null ? '–' : '$saptamana',
                    eticheta: context.t.adminUltimele7Zile,
                    icon: Icons.date_range_rounded,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TitluAdmin(context.t.titluCategorii),
                  const _CategoriiRezervat(key: Key('categorii_rezervat')),
                  const SizedBox(height: 14),
                  TitluAdmin(context.t.adminJurnalTitlu, numar: jurnal?.length),
                  if (_eroare case final eroare?)
                    StareGoala(
                      icon: Icons.cloud_off_outlined,
                      text: '$eroare ${context.t.trageReincearca}',
                    )
                  else if (jurnal == null)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(color: cText),
                      ),
                    )
                  else if (jurnal.isEmpty)
                    StareGoala(
                      icon: Icons.history_rounded,
                      text: context.t.adminJurnalGol,
                      detaliu: context.t.adminJurnalGolDetaliu,
                    )
                  else
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
                      decoration: BoxDecoration(
                        color: cSuprafata,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: umbraCard(),
                      ),
                      child: Column(
                        children: [
                          for (final (i, j) in jurnal.indexed)
                            _IntrareTimeline(
                              j,
                              key: ValueKey('jurnal-${j.id}'),
                              ultima: i == jurnal.length - 1,
                            ),
                        ],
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

/// Textul, iconița și culoarea acțiunilor scrise de funcțiile din
/// administrare.sql.
(String, IconData, Color) _actiune(String a) => switch (a) {
  'moderare: pastrata' => (
    tx.adminActiunePastrat,
    Icons.check_circle_outline,
    cVerde,
  ),
  'moderare: ascunsa' => (
    tx.adminActiuneAscuns,
    Icons.visibility_off_outlined,
    cAtentie,
  ),
  'moderare: eliminata' => (
    tx.adminActiuneEliminat,
    Icons.delete_outline_rounded,
    cRisc,
  ),
  'restaurare' => (tx.adminActiuneRestaurat, Icons.restore_rounded, cPrimar),
  _ => (a, Icons.history_rounded, cTextFin),
};

/// O acțiune din jurnal, ca punct pe o linie verticală.
class _IntrareTimeline extends StatelessWidget {
  final IntrareJurnal j;
  final bool ultima;
  const _IntrareTimeline(this.j, {super.key, required this.ultima});

  @override
  Widget build(BuildContext context) {
    final (titlu, icon, culoare) = _actiune(j.actiune);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: culoare.withAlpha(30),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: culoare),
                ),
                if (!ultima)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: cContur,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titlu,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  if (j.detalii case final d?) ...[
                    const SizedBox(height: 3),
                    Text(
                      d,
                      style: const TextStyle(fontSize: 13.5, height: 1.35),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    '${j.numeAdmin ?? context.t.administrator} · '
                    '${dataSiOra(j.data)}',
                    style: const TextStyle(color: cTextFin, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Locul categoriilor până la pasul 11c.
class _CategoriiRezervat extends StatelessWidget {
  const _CategoriiRezervat({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [cPrimarFin.withAlpha(160), cSuprafata],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: cContur),
    ),
    child: Row(
      children: [
        const IconitaPatrat(
          Icons.category_rounded,
          fundal: cSuprafata,
          latura: 46,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t.adminCategoriiTitlu,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              SizedBox(height: 3),
              Text(
                context.t.adminCategoriiDetaliu,
                style: TextStyle(color: cTextFin, fontSize: 13),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: cPrimar,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            context.t.adminCurand,
            style: TextStyle(
              color: cAccentCaldDeschis,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    ),
  );
}
