import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/cautare.dart';
import 'package:asistenta_casnica/core/utils/etichete.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/widgets/animatii/intrare_cascada.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/continut_admin_screen.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Ce probleme arată pagina „Conținut”.
enum FiltruContinut {
  toate,
  vizibile,
  ascunse,
  eliminate,
  sterseDeAutor,
  inLucru;

  String get denumire => switch (this) {
    toate => tx.filtruToate,
    vizibile => tx.filtruVizibile,
    ascunse => tx.filtruAscunse,
    eliminate => tx.filtruEliminate,
    sterseDeAutor => tx.filtruSterseDeAutor,
    inLucru => tx.filtruInLucru,
  };

  bool potriveste(ProblemaAdmin p) => switch (this) {
    toate => true,
    vizibile =>
      !p.stearsaDeAutor &&
          (p.stare == StareProblema.publicata ||
              p.stare == StareProblema.rezolvata),
    ascunse => p.stare == StareProblema.ascunsa,
    eliminate => p.stare == StareProblema.eliminata,
    sterseDeAutor => p.stearsaDeAutor,
    inLucru =>
      p.stare == StareProblema.inCompletare ||
          p.stare == StareProblema.inVerificare,
  };
}

/// Problemele care se potrivesc cu [text] (fiecare cuvânt, în titlu sau
/// descriere, fără diacritice) și cu [filtru], în orice stare.
List<ProblemaAdmin> cautaAdmin(
  Iterable<ProblemaAdmin> probleme, {
  String text = '',
  FiltruContinut filtru = FiltruContinut.toate,
}) {
  final cuvinte = normalizeaza(text)
      .split(RegExp(r'\s+'))
      .where((c) => c.isNotEmpty)
      .toList();
  return probleme.where((p) {
    if (!filtru.potriveste(p)) return false;
    final continut = normalizeaza(
      '${p.problema.titlu} ${p.problema.descriere}',
    );
    return cuvinte.every(continut.contains);
  }).toList();
}

/// Căutare în toate problemele, inclusiv ascunse, eliminate sau șterse;
/// deschiderea arată problema doar pentru citire, cu „Restaurează”.
class ContinutScreen extends StatefulWidget {
  final AdministrareRepository repo;
  final int versiune;
  const ContinutScreen({super.key, required this.repo, this.versiune = 0});

  @override
  State<ContinutScreen> createState() => _ContinutScreenState();
}

class _ContinutScreenState extends State<ContinutScreen> {
  List<ProblemaAdmin>? _toate;
  String? _eroare;
  final _cautare = TextEditingController();
  FiltruContinut _filtru = FiltruContinut.toate;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(ContinutScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) _incarca();
  }

  @override
  void dispose() {
    _cautare.dispose();
    super.dispose();
  }

  Future<void> _incarca() async {
    try {
      final toate = await widget.repo.toateProblemele();
      if (!mounted) return;
      setState(() {
        _toate = toate;
        _eroare = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _eroare = mesajAdministrare(e, context.t.problemeNeincarcate),
        );
      }
    }
  }

  Future<void> _deschide(ProblemaAdmin p) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContinutAdminScreen(
          repo: widget.repo,
          tip: TipContinut.problema,
          idContinut: p.problema.id,
        ),
      ),
    );
    await _incarca();
  }

  @override
  Widget build(BuildContext context) {
    final toate = _toate;
    final gasite = toate == null
        ? const <ProblemaAdmin>[]
        : cautaAdmin(toate, text: _cautare.text, filtru: _filtru);
    int numar(FiltruContinut f) => toate?.where(f.potriveste).length ?? 0;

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
              titlu: context.t.adminContinut,
              subtitlu: toate == null
                  ? context.t.adminToateProblemele
                  : context.t.adminProblemeOriceStare(toate.length),
              icon: Icons.manage_search_rounded,
              jos: TextField(
                key: const Key('cautare_admin'),
                controller: _cautare,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: context.t.adminCautaIndiciu,
                  prefixIcon: const Icon(Icons.search_rounded),
                  fillColor: cSuprafata,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: cAccentCald, width: 2),
                  ),
                  suffixIcon: _cautare.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: context.t.adminStergeCautarea,
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_cautare.clear),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in FiltruContinut.values)
                    _ChipFiltru(
                      text: f.denumire,
                      numar: toate == null ? null : numar(f),
                      ales: _filtru == f,
                      onTap: () => setState(() => _filtru = f),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_eroare case final eroare?)
                    StareGoala(
                      icon: Icons.cloud_off_outlined,
                      text: '$eroare ${context.t.trageReincearca}',
                    )
                  else if (toate == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(
                        child: CircularProgressIndicator(color: cText),
                      ),
                    )
                  else if (gasite.isEmpty)
                    StareGoala(
                      icon: Icons.search_off_rounded,
                      text: context.t.adminNiciProblema,
                      detaliu: context.t.adminAlteCuvinte,
                    )
                  else ...[
                    TitluAdmin(context.t.adminRezultate, numar: gasite.length),
                    for (final (i, p) in gasite.indexed)
                      IntrareCascada(
                        index: i,
                        child: _CardProblemaAdmin(
                          p,
                          key: ValueKey('problema-admin-${p.problema.id}'),
                          onTap: () => _deschide(p),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Filtru ca etichetă: ales = maro plin; numărul în bulină.
class _ChipFiltru extends StatelessWidget {
  final String text;
  final int? numar;
  final bool ales;
  final VoidCallback onTap;
  const _ChipFiltru({
    required this.text,
    required this.numar,
    required this.ales,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Material(
      color: ales ? cPrimar : cSuprafata,
      shape: StadiumBorder(side: BorderSide(color: ales ? cPrimar : cContur)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Text(
                text,
                style: TextStyle(
                  color: ales ? Colors.white : cText,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              if (numar != null) ...[
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: ales ? cAccentCald : cPrimarFin,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$numar',
                    style: const TextStyle(
                      color: cPrimarInchis,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// O problemă în rezultatele administratorului: dunga și eticheta spun
/// starea reală (inclusiv „Ștearsă de autor”).
class _CardProblemaAdmin extends StatelessWidget {
  final ProblemaAdmin p;
  final VoidCallback onTap;
  const _CardProblemaAdmin(this.p, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pr = p.problema;
    final (text, fundal, culoare) = p.stearsaDeAutor
        ? (context.t.adminStearsaDeAutor, cRiscFundal, cRisc)
        : etichetaStare(pr.stare);
    final categorie = categoriaDupaId(pr.idCategorie)?.nume;
    final data = pr.dataPublicarii;
    return CardCuDunga(
      culoare: culoare,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconitaPatrat(iconitaCategorie(pr.idCategorie), latura: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  (categorie ?? context.t.faraCategorie).toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: cTextFin,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Pill(text, bg: fundal, fg: culoare),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            pr.titlu,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            pr.descriere,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: cTextFin, height: 1.35),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.person_outline, size: 15, color: cTextFin),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  [
                    pr.numeAutor ?? pr.idAutor,
                    if (data != null) timpRelativ(data),
                  ].join(' · '),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: cTextFin, fontSize: 12),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: cTextFin,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
