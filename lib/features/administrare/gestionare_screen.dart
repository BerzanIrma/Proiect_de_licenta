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

  /// Ora curentă (în teste se fixează): pentru „Azi” / „Ieri” și 7 zile.
  final DateTime Function() acum;
  const GestionareScreen({
    super.key,
    required this.repo,
    this.versiune = 0,
    this.acum = DateTime.now,
  });

  @override
  State<GestionareScreen> createState() => _GestionareScreenState();
}

class _GestionareScreenState extends State<GestionareScreen> {
  List<IntrareJurnal>? _jurnal;
  String? _eroare;
  List<CategorieAdmin>? _categorii;
  String? _eroareCategorii;
  bool _lucreaza = false;
  bool _filaJurnal = false; // comutatorul Categorii | Jurnal
  FiltruJurnal _filtru = FiltruJurnal.toate;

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

  void _mesaj(String text, {bool eroare = false}) =>
      mesajAdmin(context, text, eroare: eroare);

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
      final da = await confirmaAdmin(
        context,
        icon: Icons.visibility_off_outlined,
        titlu: t.adminAscundeCategorieTitlu(c.categorie.denumire),
        text: t.adminAscundeCategorieText,
        buton: t.adminCategorieAscunde,
        culoare: cAtentie,
        cheieButon: const Key('confirma_ascundere'),
      );
      if (!da || !mounted) return;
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
      if (mounted) {
        _mesaj(mesajAdministrare(e, t.adminCategorieNesalvata), eroare: true);
      }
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
    final acum = widget.acum();
    final saptamana = jurnal
        ?.where((j) => acum.difference(j.data).inDays < 7)
        .length;
    final categorii = _categorii;
    // Toate problemele au o categorie: totalul e suma pe categorii.
    final probleme = categorii?.fold<int>(0, (s, c) => s + c.numarProbleme);
    final active = categorii?.where((c) => c.categorie.activa).length;
    String nr(int? n) => n == null ? '–' : '$n';
    final t = context.t;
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
              titlu: t.adminGestionare,
              subtitlu: t.adminGestionareSubtitlu,
              icon: Icons.tune_rounded,
              jos: Row(
                children: [
                  PlacaStatistica(
                    valoare: nr(probleme),
                    eticheta: t.adminStatProbleme,
                    icon: Icons.assignment_outlined,
                    cheieValoare: const Key('stat_probleme'),
                  ),
                  const SizedBox(width: 10),
                  PlacaStatistica(
                    valoare: nr(active),
                    eticheta: t.adminStatCategoriiActive,
                    icon: Icons.category_outlined,
                    cheieValoare: const Key('stat_categorii'),
                  ),
                  const SizedBox(width: 10),
                  PlacaStatistica(
                    valoare: nr(saptamana),
                    eticheta: t.adminUltimele7Zile,
                    icon: Icons.date_range_rounded,
                    cheieValoare: const Key('stat_7_zile'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Comutator<bool>(
                    key: const Key('comutator_gestionare'),
                    ales: _filaJurnal,
                    onAles: (v) => setState(() => _filaJurnal = v),
                    optiuni: [
                      (
                        false,
                        categorii == null
                            ? t.adminFilaCategorii
                            : '${t.adminFilaCategorii} · ${categorii.length}',
                      ),
                      (
                        true,
                        jurnal == null
                            ? t.adminFilaJurnal
                            : '${t.adminFilaJurnal} · ${jurnal.length}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (!_filaJurnal)
                    SectiuneCategorii(
                      key: const Key('sectiune_categorii'),
                      categorii: categorii,
                      eroare: _eroareCategorii,
                      lucreaza: _lucreaza,
                      onAdauga: _formular,
                      onReincearca: _incarcaCategorii,
                      onActiune: (c, a) => switch (a) {
                        ActiuneCategorie.modifica => _formular(c),
                        ActiuneCategorie.comuta => _comuta(c),
                      },
                    )
                  else
                    _SectiuneJurnal(
                      key: const Key('sectiune_jurnal'),
                      jurnal: jurnal,
                      eroare: _eroare,
                      acum: acum,
                      filtru: _filtru,
                      onFiltru: (f) => setState(() => _filtru = f),
                      onReincearca: () {
                        setState(() => _eroare = null);
                        _incarcaJurnal();
                      },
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

/// Filtrele jurnalului (aplicate în aplicație, pe ce s-a încărcat deja).
enum FiltruJurnal {
  toate,
  moderare,
  categorii;

  String get denumire => switch (this) {
    toate => tx.adminJurnalFiltruToate,
    moderare => tx.adminJurnalFiltruModerare,
    categorii => tx.adminJurnalFiltruCategorii,
  };

  bool potriveste(IntrareJurnal j) => switch (this) {
    toate => true,
    moderare => j.actiune.startsWith('moderare') || j.actiune == 'restaurare',
    categorii => j.actiune.startsWith('categorie:'),
  };
}

/// Ziua unei intrări din jurnal: „Azi”, „Ieri” sau data.
String ziuaJurnal(DateTime d, DateTime acum) {
  final zi = DateTime(d.year, d.month, d.day);
  final azi = DateTime(acum.year, acum.month, acum.day);
  final diferenta = azi.difference(zi).inDays;
  if (diferenta == 0) return tx.adminJurnalAzi;
  if (diferenta == 1) return tx.adminJurnalIeri;
  return dataInRomana(d);
}

/// Jurnalul: filtre, apoi intrările grupate pe zile, fiecare zi într-un
/// card cu linia verticală.
class _SectiuneJurnal extends StatelessWidget {
  final List<IntrareJurnal>? jurnal;
  final String? eroare;
  final DateTime acum;
  final FiltruJurnal filtru;
  final ValueChanged<FiltruJurnal> onFiltru;
  final VoidCallback onReincearca;
  const _SectiuneJurnal({
    super.key,
    required this.jurnal,
    required this.eroare,
    required this.acum,
    required this.filtru,
    required this.onFiltru,
    required this.onReincearca,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lista = jurnal;
    final afisate = lista?.where(filtru.potriveste).toList() ?? const [];
    final zile = <String, List<IntrareJurnal>>{};
    for (final j in afisate) {
      zile.putIfAbsent(ziuaJurnal(j.data, acum), () => []).add(j);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitluAdmin(
          t.adminJurnalTitlu,
          numar: lista?.length,
          subtitlu: t.adminJurnalSubtitlu,
        ),
        if (eroare case final e?)
          StareEroareAdmin(mesaj: e, onReincearca: onReincearca)
        else if (lista == null)
          const ScheletLista(key: Key('schelet_jurnal'), inaltime: 84)
        else if (lista.isEmpty)
          StareGoala(
            icon: Icons.history_rounded,
            text: t.adminJurnalGol,
            detaliu: t.adminJurnalGolDetaliu,
          )
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in FiltruJurnal.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: ValueKey('filtru-jurnal-${f.name}'),
                      label: Text(
                        '${f.denumire} · ${lista.where(f.potriveste).length}',
                      ),
                      selected: filtru == f,
                      showCheckmark: false,
                      onSelected: (_) => onFiltru(f),
                      selectedColor: cPrimar,
                      backgroundColor: cSuprafata,
                      side: BorderSide(color: filtru == f ? cPrimar : cContur),
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                        color: filtru == f ? Colors.white : cText,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (afisate.isEmpty)
            StareGoala(
              icon: Icons.filter_alt_off_outlined,
              text: t.adminJurnalFiltruGol,
            )
          else
            for (final MapEntry(key: zi, value: intrari) in zile.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  zi.toUpperCase(),
                  key: ValueKey('zi-$zi'),
                  style: const TextStyle(
                    color: cTextFin,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
                decoration: BoxDecoration(
                  color: cSuprafata,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: umbraCard(),
                ),
                child: Column(
                  children: [
                    for (final (i, j) in intrari.indexed)
                      _IntrareTimeline(
                        j,
                        key: ValueKey('jurnal-${j.id}'),
                        ultima: i == intrari.length - 1,
                      ),
                  ],
                ),
              ),
            ],
        ],
      ],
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
