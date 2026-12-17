import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/features/administrare/widgets/categorii_admin.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Gestionare: categoriile (adăugare, redenumire, cuvinte-cheie, ascundere)
/// și jurnalul acțiunilor administratorilor (`jurnal_admin`).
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
  List<CategorieAdmin>? _categorii;
  String? _eroareCategorii;
  bool _lucreaza = false;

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

  Future<void> _incarca() =>
      Future.wait([_incarcaJurnal(), _incarcaCategorii()]);

  Future<void> _incarcaCategorii() async {
    try {
      final lista = await widget.repo.categoriiAdmin();
      if (!mounted) return;
      setState(() {
        _categorii = lista;
        _eroareCategorii = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _eroareCategorii = mesajAdministrare(
            e,
            context.t.adminCategoriiNeincarcate,
          ),
        );
      }
    }
  }

  void _mesaj(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _formular([CategorieAdmin? c]) async {
    final t = context.t;
    final salvata = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: cSuprafata,
      builder: (_) => FormularCategorie(
        categorie: c,
        salveaza: (date) async {
          try {
            if (c == null) {
              await widget.repo.adaugaCategorie(date);
            } else {
              await widget.repo.modificaCategorie(c.categorie.id, date);
            }
            return null;
          } catch (e) {
            return mesajAdministrare(e, t.adminCategorieNesalvata);
          }
        },
      ),
    );
    if (salvata != true || !mounted) return;
    _mesaj(c == null ? t.adminCategorieAdaugata : t.adminCategorieSalvata);
    await _incarca();
  }

  Future<void> _comuta(CategorieAdmin c) async {
    final t = context.t;
    final activa = !c.categorie.activa;
    if (!activa) {
      final da = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: cSuprafata,
          title: Text(t.adminAscundeCategorieTitlu(c.categorie.denumire)),
          content: Text(t.adminAscundeCategorieText),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                t.butonAnuleaza,
                style: const TextStyle(color: cText),
              ),
            ),
            FilledButton(
              key: const Key('confirma_ascundere'),
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: cAtentie),
              child: Text(t.adminCategorieAscunde),
            ),
          ],
        ),
      );
      if (da != true || !mounted) return;
    }
    setState(() => _lucreaza = true);
    try {
      await widget.repo.seteazaCategorieActiva(c.categorie.id, activa);
      if (!mounted) return;
      _mesaj(
        activa ? t.adminCategorieReactivataMesaj : t.adminCategorieAscunsaMesaj,
      );
      await _incarca();
    } catch (e) {
      if (mounted) _mesaj(mesajAdministrare(e, t.adminCategorieNesalvata));
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _incarcaJurnal() async {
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
                  SectiuneCategorii(
                    key: const Key('sectiune_categorii'),
                    categorii: _categorii,
                    eroare: _eroareCategorii,
                    lucreaza: _lucreaza,
                    onAdauga: _formular,
                    onActiune: (c, a) => switch (a) {
                      ActiuneCategorie.modifica => _formular(c),
                      ActiuneCategorie.comuta => _comuta(c),
                    },
                  ),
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
/// administrare.sql și categorii_administrare.sql.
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
  // categorii_administrare.sql
  'categorie: adaugata' => (
    tx.adminActiuneCategorieAdaugata,
    Icons.add_circle_outline_rounded,
    cVerde,
  ),
  'categorie: redenumita' => (
    tx.adminActiuneCategorieRedenumita,
    Icons.edit_outlined,
    cPrimar,
  ),
  'categorie: cuvinte' => (
    tx.adminActiuneCategorieCuvinte,
    Icons.key_outlined,
    cPrimar,
  ),
  'categorie: ascunsa' => (
    tx.adminActiuneCategorieAscunsa,
    Icons.visibility_off_outlined,
    cAtentie,
  ),
  'categorie: reactivata' => (
    tx.adminActiuneCategorieReactivata,
    Icons.visibility_outlined,
    cVerde,
  ),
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
