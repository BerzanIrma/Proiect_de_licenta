import 'dart:io';

import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../avatar.dart';
import '../banner_risc.dart';
import '../categorie_iconita.dart';
import '../data/categorii.dart';
import '../data/probleme_repository.dart';
import '../data/salvari_repository.dart';
import '../data/solutii_repository.dart';
import '../format_data.dart';
import '../risc.dart';
import '../models/problema.dart';
import '../theme.dart';
import '../widgets.dart';
import 'new_problem.dart';
import 'sectiune_solutii.dart';

/// Rezultatul cu care se închide ecranul de detalii după o ștergere.
const rezultatStearsa = 'stearsa';

/// Eticheta pentru starea unei probleme: (text, fundal, text).
(String, Color, Color) etichetaStare(StareProblema s) => switch (s) {
      StareProblema.inCompletare => ('În completare', cGoldSoft, cBrown),
      StareProblema.inVerificare => ('În verificare', cGoldSoft, cBrown),
      StareProblema.publicata => ('Publicată', const Color(0xFFF1E1C8), cBrown),
      StareProblema.rezolvata => ('Soluționată', cGreenBg, cGreenFg),
      StareProblema.ascunsa => ('Ascunsă', cWarnBg, cWarnFg),
      StareProblema.eliminata => ('Ștearsă', cWarnBg, cWarnFg),
    };

const _urgente = <NivelUrgenta, (String, Color)>{
  NivelUrgenta.scazut: ('Urgență scăzută', cGreenFg),
  NivelUrgenta.mediu: ('Urgență medie', cOrange),
  NivelUrgenta.ridicat: ('Urgență ridicată', cWarnFg),
};

enum _Actiune { modifica, rezolvata, publicaDinNou, sterge }

/// Detaliile unei probleme. Autorul are un meniu cu Modifică, Marchează ca
/// rezolvată, Publică din nou (dacă e în completare) și Șterge. Ceilalți
/// utilizatori văd doar detaliile.
/// Se închide cu [rezultatStearsa] după ștergere.
class ProblemDetailScreen extends StatefulWidget {
  final Problema problema;
  final ProblemeRepository? probleme;
  final SolutiiRepository? solutii;
  final SalvariRepository? salvari;
  const ProblemDetailScreen({
    super.key,
    required this.problema,
    this.probleme,
    this.solutii,
    this.salvari,
  });

  @override
  State<ProblemDetailScreen> createState() => _ProblemDetailScreenState();
}

class _ProblemDetailScreenState extends State<ProblemDetailScreen> {
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();
  final _cheieSolutii = GlobalKey<SectiuneSolutiiState>();
  late final SalvariRepository _salvari = widget.salvari ?? SalvariRepository();
  bool? _salvata; // null = se încarcă sau utilizator neautentificat

  String? get _email => mounted
      ? context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.utilizator?.email
      : null;

  Future<void> _citesteSalvarea() async {
    final email = _email;
    if (email == null) return;
    final salvata = await _salvari.esteSalvata(email, _p.id);
    if (mounted) setState(() => _salvata = salvata);
  }

  Future<void> _comutaSalvarea() async {
    final email = _email;
    if (email == null) return;
    try {
      final salvata = await _salvari.comuta(email, _p.id);
      if (!mounted) return;
      setState(() => _salvata = salvata);
      _mesaj(salvata ? 'Problema a fost salvată.' : 'Problema a fost eliminată din salvate.');
    } catch (_) {
      if (mounted) _mesaj('Salvarea nu a reușit. Încearcă din nou.');
    }
  }
  late Problema _p = widget.problema;
  List<String> _fisiere = []; // căile de pe disc ale fotografiilor
  bool _lucreaza = false;

  @override
  void initState() {
    super.initState();
    _rezolvaFotografii();
    _citesteSalvarea();
  }

  Future<void> _rezolvaFotografii() async {
    final rel = _p.fotografii;
    final fisiere = <String>[];
    for (final r in rel) {
      try {
        fisiere.add((await _probleme.fisierFotografie(r)).path);
      } catch (_) {
        fisiere.add(r); // va apărea ca imagine lipsă
      }
    }
    if (mounted && rel == _p.fotografii) setState(() => _fisiere = fisiere);
  }

  /// Citește din nou problema după o modificare.
  Future<void> _reincarca() async {
    final p = (await _probleme.toate()).where((x) => x.id == _p.id).firstOrNull;
    if (!mounted || p == null) return;
    setState(() => _p = p);
    await _rezolvaFotografii();
  }

  void _mesaj(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _executa(_Actiune a) async {
    switch (a) {
      case _Actiune.modifica:
        final salvat = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => NewProblemScreen(probleme: _probleme, problema: _p),
          ),
        );
        if (salvat != true || !mounted) return;
        await _reincarca();
        if (mounted) {
          _mesaj('Modificările au fost salvate. Problema este acum în completare.');
        }
      case _Actiune.rezolvata:
        if (_p.stare == StareProblema.rezolvata) {
          _mesaj('Problema este deja marcată ca rezolvată.');
        } else if (_p.stare != StareProblema.publicata) {
          _mesaj('Poți marca drept rezolvată doar o problemă publicată.');
        } else {
          await _schimbaStarea(
            () => _probleme.marcheazaRezolvata(_p.id),
            'Problema a fost marcată ca rezolvată.',
          );
        }
      case _Actiune.publicaDinNou:
        await _schimbaStarea(
          () => _probleme.modifica(_p.copyWith(stare: StareProblema.publicata)),
          'Problema a fost publicată din nou.',
        );
      case _Actiune.sterge:
        await _sterge();
    }
  }

  Future<void> _schimbaStarea(Future<Problema> Function() operatie, String mesaj) async {
    setState(() => _lucreaza = true);
    try {
      final p = await operatie();
      if (!mounted) return;
      setState(() => _p = p);
      _mesaj(mesaj);
    } catch (_) {
      if (mounted) _mesaj('Modificarea nu a putut fi salvată. Încearcă din nou.');
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _sterge() async {
    final confirmat = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cCream,
        title: const Text('Ștergi problema?'),
        content: const Text('Nu va mai apărea în liste.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anulează', style: TextStyle(color: cBrown)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: cWarnFg),
            child: const Text('Șterge'),
          ),
        ],
      ),
    );
    if (confirmat != true || !mounted) return;
    setState(() => _lucreaza = true);
    try {
      await _probleme.elimina(_p.id);
      if (mounted) Navigator.of(context).pop(rezultatStearsa);
    } catch (_) {
      if (!mounted) return;
      setState(() => _lucreaza = false);
      _mesaj('Problema nu a putut fi ștearsă. Încearcă din nou.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final email = auth.utilizator?.email;
    final eAutor = email == _p.idAutor;
    final poatePropune = email != null &&
        const {StareProblema.publicata, StareProblema.rezolvata}.contains(_p.stare);

    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Detalii problemă',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          actions: [
            if (email != null && _salvata != null)
              IconButton(
                tooltip: _salvata! ? 'Elimină din salvate' : 'Salvează',
                icon: Icon(
                  _salvata! ? Icons.bookmark : Icons.bookmark_border,
                  color: _salvata! ? cGoldDeep : cBrown,
                ),
                onPressed: _comutaSalvarea,
              ),
            if (eAutor)
              PopupMenuButton<_Actiune>(
                tooltip: 'Acțiuni',
                enabled: !_lucreaza,
                color: cCream,
                onSelected: _executa,
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _Actiune.modifica,
                    child: _ElementMeniu(Icons.edit_outlined, 'Modifică'),
                  ),
                  const PopupMenuItem(
                    value: _Actiune.rezolvata,
                    child: _ElementMeniu(Icons.task_alt, 'Marchează ca rezolvată'),
                  ),
                  if (_p.stare == StareProblema.inCompletare)
                    const PopupMenuItem(
                      value: _Actiune.publicaDinNou,
                      child: _ElementMeniu(Icons.publish_outlined, 'Publică din nou'),
                    ),
                  const PopupMenuItem(
                    value: _Actiune.sterge,
                    child: _ElementMeniu(Icons.delete_outline, 'Șterge', culoare: cWarnFg),
                  ),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _CardProblema(
              problema: _p,
              autor: auth.numeDupaEmail(_p.idAutor) ?? _p.idAutor,
            ),
            if (areRisc(_p.titlu, _p.descriere)) ...[
              const SizedBox(height: 14),
              const BannerRisc(),
            ],
            if (_fisiere.isNotEmpty) ...[
              const SizedBox(height: 20),
              _TitluSectiune('Fotografii', numar: _fisiere.length),
              const SizedBox(height: 10),
              SizedBox(
                height: 104,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _fisiere.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, i) => Semantics(
                    button: true,
                    label: 'Mărește fotografia ${i + 1}',
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          fullscreenDialog: true,
                          builder: (_) =>
                              GalerieFotografii(fisiere: _fisiere, initiala: i),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: _Imagine(_fisiere[i], latura: 104, cacheWidth: 312),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            SectiuneSolutii(key: _cheieSolutii, problema: _p, solutii: _solutii),
          ],
        ),
        bottomNavigationBar: poatePropune
            ? _BaraPropunere(
                nume: auth.utilizator!.nume,
                email: email,
                onTap: () => _cheieSolutii.currentState?.deschidePropunere(),
              )
            : null,
      ),
    );
  }
}

/// Titlul unei secțiuni, cu numărul de elemente într-o bulină.
class _TitluSectiune extends StatelessWidget {
  final String text;
  final int numar;
  const _TitluSectiune(this.text, {required this.numar});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: cGoldSoft, borderRadius: BorderRadius.circular(10)),
            child: Text('$numar',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      );
}

class _ElementMeniu extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color culoare;
  const _ElementMeniu(this.icon, this.text, {this.culoare = cBrown});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: culoare),
          const SizedBox(width: 12),
          Flexible(child: Text(text, style: TextStyle(color: culoare))),
        ],
      );
}

/// Cardul de sus: categoria, titlul, starea, urgența, descrierea și autorul.
class _CardProblema extends StatelessWidget {
  final Problema problema;
  final String autor;
  const _CardProblema({required this.problema, required this.autor});

  @override
  Widget build(BuildContext context) {
    final p = problema;
    final (textStare, fundalStare, culoareStare) = etichetaStare(p.stare);
    final (textUrgenta, culoareUrgenta) = _urgente[p.urgenta]!;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cCream.withAlpha(240),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: Colors.brown.withAlpha(25), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [cGoldSoft, cGold]),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(iconitaCategorie(p.idCategorie), size: 22, color: cBrown),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  categoriaDupaId(p.idCategorie)?.denumire ?? 'Fără categorie',
                  style: const TextStyle(
                      color: cBrownSoft, fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ),
              Pill(textStare, bg: fundalStare, fg: culoareStare),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            p.titlu,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.2),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.circle, size: 9, color: culoareUrgenta),
              const SizedBox(width: 6),
              Text(textUrgenta,
                  style: TextStyle(color: culoareUrgenta, fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 16),
          Text(p.descriere, style: const TextStyle(fontSize: 15, height: 1.5)),
          const SizedBox(height: 18),
          Divider(height: 1, color: cBrownSoft.withAlpha(50)),
          const SizedBox(height: 14),
          Row(
            children: [
              AvatarInitiale(nume: autor, email: p.idAutor, raza: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(autor,
                        key: const Key('autor'),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (p.dataPublicarii != null)
                      Text(
                        'Publicată pe ${dataInRomana(p.dataPublicarii!)}',
                        style: const TextStyle(color: cBrownSoft, fontSize: 13),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bara fixă de jos, ca într-o aplicație de mesaje: deschide formularul
/// pentru o soluție nouă.
class _BaraPropunere extends StatelessWidget {
  final String nume;
  final String email;
  final VoidCallback onTap;
  const _BaraPropunere({required this.nume, required this.email, required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: cCream,
          boxShadow: [
            BoxShadow(color: Colors.brown.withAlpha(30), blurRadius: 16, offset: const Offset(0, -4)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                AvatarInitiale(nume: nume, email: email, raza: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Propune o soluție',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      child: InkWell(
                        key: const Key('bara_propunere'),
                        borderRadius: BorderRadius.circular(24),
                        onTap: onTap,
                        child: const Padding(
                          padding: EdgeInsets.fromLTRB(18, 8, 6, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('Propune o soluție…',
                                    style: TextStyle(color: cBrownSoft, fontSize: 15)),
                              ),
                              CircleAvatar(
                                radius: 17,
                                backgroundColor: cBrown,
                                child: Icon(Icons.lightbulb_outline, size: 18, color: cGold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _Imagine extends StatelessWidget {
  final String cale;
  final double? latura;
  final int? cacheWidth;
  const _Imagine(this.cale, {this.latura, this.cacheWidth});

  @override
  Widget build(BuildContext context) => Image.file(
        File(cale),
        width: latura,
        height: latura,
        fit: latura == null ? BoxFit.contain : BoxFit.cover,
        cacheWidth: cacheWidth,
        errorBuilder: (_, _, _) => Container(
          width: latura ?? 120,
          height: latura ?? 120,
          color: cCream,
          child: const Icon(Icons.broken_image_outlined, color: cBrownSoft),
        ),
      );
}

/// Fotografiile pe tot ecranul: glisare între ele și mărire cu două degete.
class GalerieFotografii extends StatefulWidget {
  final List<String> fisiere;
  final int initiala;
  const GalerieFotografii({super.key, required this.fisiere, this.initiala = 0});

  @override
  State<GalerieFotografii> createState() => _GalerieFotografiiState();
}

class _GalerieFotografiiState extends State<GalerieFotografii> {
  late final _pagini = PageController(initialPage: widget.initiala);
  late int _curenta = widget.initiala;

  @override
  void dispose() {
    _pagini.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Închide',
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            '${_curenta + 1} din ${widget.fisiere.length}',
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
        ),
        body: PageView.builder(
          controller: _pagini,
          itemCount: widget.fisiere.length,
          onPageChanged: (i) => setState(() => _curenta = i),
          itemBuilder: (_, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Center(child: _Imagine(widget.fisiere[i])),
          ),
        ),
      );
}
