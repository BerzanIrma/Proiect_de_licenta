import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/core/widgets/animatii/fundal_plan.dart';
import 'package:asistenta_casnica/core/widgets/animatii/intrare_cascada.dart';
import 'package:asistenta_casnica/core/widgets/avatar.dart';
import 'package:asistenta_casnica/core/widgets/card_problema.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/models/categorie.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/features/notificari/clopotel_notificari.dart';

enum Sortare { celeMaiNoi, celeMaiUrgente }

/// Ecranul Acasă: problemele publicate sau rezolvate, cu filtre pe categorii.
/// Autorul își vede aici și problemele proprii aflate „în completare”.
class HomeScreen extends StatefulWidget {
  /// Crește când lista trebuie reîncărcată (ex. după publicarea unei probleme).
  final int versiune;
  final ProblemeRepository? probleme;
  final SolutiiRepository? solutii;

  /// Apăsarea pe câmpul de căutare (deschide ecranul Căutare).
  final VoidCallback? onCauta;

  /// Butonul „Publică o problemă” din cardul de sus.
  final VoidCallback? onProblemaNoua;

  const HomeScreen({
    super.key,
    this.versiune = 0,
    this.probleme,
    this.solutii,
    this.onCauta,
    this.onProblemaNoua,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Pentru paralaxa iconițelor din antet.
  final _derulare = ScrollController();

  @override
  void dispose() {
    _derulare.dispose();
    super.dispose();
  }

  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();

  List<Problema>? _lista; // null = încă se încarcă
  Map<String, int> _numarSolutii = {};
  bool _eroare = false;
  String? _textEroare; // null = mesajul implicit
  Categorie? _filtru; // null = Toate
  Sortare _sortare = Sortare.celeMaiNoi;

  static const _vizibile = {StareProblema.publicata, StareProblema.rezolvata};

  /// Problemele în completare le vede doar autorul lor.
  static bool _vizibila(Problema p, String? idUtilizator) =>
      _vizibile.contains(p.stare) ||
      (p.stare == StareProblema.inCompletare && p.idAutor == idUtilizator);

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) _incarca();
  }

  Future<void> _incarca() async {
    try {
      final toate = await _probleme.toate();
      final numar = await _solutii.numarPeProbleme();
      // Filtrul pe autor se face în build, unde știm utilizatorul curent.
      final vizibile = toate
          .where(
            (p) =>
                _vizibile.contains(p.stare) ||
                p.stare == StareProblema.inCompletare,
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _lista = vizibile;
        _numarSolutii = numar;
        _eroare = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lista = [];
        _eroare = true;
        _textEroare = e is ProblemeException ? e.mesaj : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final utilizator = AuthScope.of(context).utilizator;
    final prenume = utilizator?.nume.trim().split(RegExp(r'\s+')).first ?? '';
    final idUtilizator = AuthScope.of(context).utilizator?.id;
    final numar = _lista?.where((p) => _vizibila(p, idUtilizator)).length;

    // Antetul colorat ajunge până sus, sub bara de stare: pe auriu,
    // iconițele ei (ora, bateria) trebuie să fie închise.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: RefreshIndicator(
        color: cPrimar,
        onRefresh: _incarca,
        child: ListView(
          controller: _derulare,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 120),
          children: [
            _AntetAcasa(
              derulare: _derulare,
              utilizator: utilizator,
              salut: prenume.isEmpty
                  ? context.t.salutFaraNume
                  : context.t.salut(prenume),
              limba: Row(
                children: [
                  for (final l in Limba.values)
                    _limba(
                      l.name.toUpperCase(),
                      AuthScope.of(context).limba == l,
                      () => AuthScope.of(context).schimbaLimba(l),
                    ),
                ],
              ),
              onCauta: widget.onCauta,
              onProblemaNoua: widget.onProblemaNoua,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.t.titluCategorii,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _chip(
                          context.t.filtruToate,
                          Icons.apps_rounded,
                          _filtru == null,
                          () => setState(() => _filtru = null),
                        ),
                        for (final c in categoriiActive)
                          _chip(
                            c.nume,
                            iconitaCategorie(c.id),
                            _filtru == c,
                            () => setState(() => _filtru = c),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Text(
                        context.t.titluProbleme,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (numar != null) ...[
                        const SizedBox(width: 8),
                        Bulina(numar),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Comutator pe toată lățimea: încape și pe ecrane înguste.
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: cPrimarFin.withAlpha(150),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _optiuneSortare(
                            context.t.sortareNoi,
                            Sortare.celeMaiNoi,
                          ),
                        ),
                        Expanded(
                          child: _optiuneSortare(
                            context.t.sortareUrgente,
                            Sortare.celeMaiUrgente,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 14),
                  ..._continut(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deschide(Problema p) async {
    final rezultat = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProblemDetailScreen(
          problema: p,
          probleme: _probleme,
          solutii: _solutii,
        ),
      ),
    );
    if (!mounted) return;
    if (rezultat == rezultatStearsa) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.t.problemaStearsa)));
    }
    await _incarca();
  }

  List<Widget> _continut() {
    final idUtilizator = AuthScope.of(context).utilizator?.id;
    final lista = _lista?.where((p) => _vizibila(p, idUtilizator)).toList();
    if (lista == null) {
      return [
        Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_eroare) {
      return [
        StareGoala(
          icon: Icons.cloud_off_rounded,
          text:
              '${_textEroare ?? context.t.problemeNeincarcate} '
              '${context.t.trageReincearca}',
        ),
      ];
    }
    if (lista.isEmpty) {
      return [
        StareGoala(
          icon: Icons.home_repair_service_outlined,
          text: context.t.acasaGol,
        ),
      ];
    }

    final filtrate = _filtru == null
        ? lista
        : lista.where((p) => p.idCategorie == _filtru!.id).toList();
    if (filtrate.isEmpty) {
      return [
        StareGoala(
          icon: Icons.filter_alt_off_outlined,
          text: context.t.acasaGolCategorie,
        ),
      ];
    }
    _sorteaza(filtrate);

    return [
      for (final (i, p) in filtrate.indexed)
        IntrareCascada(
          key: ValueKey('intrare-${p.id}'),
          index: i,
          child: CardProblema(
            problema: p,
            numarSolutii: _numarSolutii[p.id] ?? 0,
            onTap: () => _deschide(p),
          ),
        ),
    ];
  }

  void _sorteaza(List<Problema> lista) {
    int dupaData(Problema a, Problema b) => (b.dataPublicarii ?? DateTime(0))
        .compareTo(a.dataPublicarii ?? DateTime(0));
    switch (_sortare) {
      case Sortare.celeMaiNoi:
        lista.sort(dupaData);
      case Sortare.celeMaiUrgente:
        // Urgența ridicată prima; la urgență egală, cele mai noi primele.
        lista.sort((a, b) {
          final u = b.urgenta.index.compareTo(a.urgenta.index);
          return u != 0 ? u : dupaData(a, b);
        });
    }
  }

  Widget _optiuneSortare(String text, Sortare valoare) {
    final activ = _sortare == valoare;
    return Semantics(
      button: true,
      selected: activ,
      child: GestureDetector(
        onTap: () => setState(() => _sortare = valoare),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: activ ? cSuprafata : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
            boxShadow: activ ? umbraCard(0.8) : null,
          ),
          alignment: Alignment.center,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: activ ? cPrimar : cTextFin,
              fontSize: 12.5,
              fontWeight: activ ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _limba(String t, bool activ, VoidCallback f) => GestureDetector(
    onTap: f,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: activ ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        t,
        style: TextStyle(
          color: activ ? cPeGradient : cPeGradientFin,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  Widget _chip(String t, IconData icon, bool activ, VoidCallback f) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      button: true,
      selected: activ,
      child: GestureDetector(
        onTap: f,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: activ ? cPrimar : cSuprafata,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: activ ? cPrimar : cContur),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: activ ? cPePrimar : cPrimar),
              const SizedBox(width: 6),
              Text(
                t,
                style: TextStyle(
                  color: activ ? cPePrimar : cText,
                  fontSize: 13,
                  fontWeight: activ ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Antetul Acasă, pe toată lățimea: pornește de sub bara de stare și trece
/// lin în fundalul paginii. Conține salutul, întrebarea, căutarea și
/// butonul de publicare.
class _AntetAcasa extends StatelessWidget {
  final Utilizator? utilizator;
  final String salut;
  final Widget limba;
  final VoidCallback? onCauta;
  final VoidCallback? onProblemaNoua;
  final ScrollController derulare;
  const _AntetAcasa({
    required this.derulare,
    required this.utilizator,
    required this.salut,
    required this.limba,
    required this.onCauta,
    required this.onProblemaNoua,
  });

  @override
  Widget build(BuildContext context) {
    final u = utilizator;
    return Container(
      // Fără colțuri și fără umbră: auriu sus, apoi o trecere lină în
      // fundalul paginii, ca antetul să nu pară un card.
      decoration: paleta.intunecata
          // Pe tema întunecată, auriul care se stinge spre jos ar lăsa
          // textul maro pe fundal închis: antetul rămâne auriu opac, cu
          // colțuri rotunjite jos.
          ? BoxDecoration(
              gradient: gradientPrimar,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
            )
          : BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // Auriul devine treptat transparent (nu crem opac): antetul
                // se amestecă direct cu fundalul de dedesubt, fără graniță.
                stops: const [0, 0.25, 0.45, 0.65, 0.85, 1],
                colors: [
                  cAccentCaldDeschis,
                  cAccentCald,
                  cAccentCald.withAlpha(200),
                  cAccentCald.withAlpha(120),
                  cAccentCald.withAlpha(40),
                  cAccentCald.withAlpha(0),
                ],
              ),
            ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Fundalul viu: lumini care plutesc și uneltele casei.
          Positioned.fill(
            // Luminile și uneltele dispar treptat spre jos, odată cu auriul.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.5, 1],
                colors: [Colors.white, Colors.white, Colors.transparent],
              ).createShader(r),
              child: FundalPlan(
                lumini: [
                  Colors.white.withAlpha(110),
                  cAuriuInchis.withAlpha(90),
                  cAccentCaldDeschis.withAlpha(120),
                ],
                culoareDesen: cUnelteAnimate,
                iconite: 9,
                derulare: derulare,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 14,
              20,
              // Puțin spațiu sub căutare; trecerea în fundal se face pe
              // toată înălțimea antetului, deci nu mai are nevoie de loc.
              20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (u != null) ...[
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Color(0x40FFFFFF),
                          shape: BoxShape.circle,
                        ),
                        child: AvatarInitiale(
                          nume: u.nume,
                          email: u.email,
                          raza: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            salut,
                            style: TextStyle(
                              color: cPeGradient,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            context.t.acasaIndemn,
                            style: TextStyle(
                              color: cPeGradientFin,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0x26FFFFFF),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: limba,
                    ),
                    // Clopoțelul notificărilor (ascuns pentru vizitator și
                    // administrator).
                    const ClopotelNotificari(cerc: true),
                  ],
                ),
                const SizedBox(height: 26),
                Text(
                  context.t.acasaTitlu,
                  style: TextStyle(
                    color: cPeGradient,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.t.acasaDetaliu,
                  style: TextStyle(
                    color: cPeGradientFin,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: cSuprafata,
                        // Umbră fină: căutarea stă în zona deschisă a trecerii.
                        elevation: 3,
                        shadowColor: cPrimar.withAlpha(60),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: onCauta,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.search_rounded, color: cPrimar),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    context.t.cautaProblema,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: cTextFin,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (onProblemaNoua != null) ...[
                      const SizedBox(width: 10),
                      Tooltip(
                        message: context.t.publicaProblema,
                        child: Material(
                          color: cPrimar,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: onProblemaNoua,
                            child: SizedBox(
                              width: 50,
                              height: 50,
                              child: Icon(
                                Icons.edit_note_rounded,
                                color: cPePrimar,
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
