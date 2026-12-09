import 'dart:io';

import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../data/categorii.dart';
import '../data/probleme_repository.dart';
import '../models/problema.dart';
import '../theme.dart';
import '../widgets.dart';
import 'new_problem.dart';

/// Rezultatul cu care se închide ecranul de detalii după o ștergere.
const rezultatStearsa = 'stearsa';

const _luni = [
  'ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie',
  'iulie', 'august', 'septembrie', 'octombrie', 'noiembrie', 'decembrie',
];

/// „9 decembrie 2026”.
String dataInRomana(DateTime d) => '${d.day} ${_luni[d.month - 1]} ${d.year}';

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
  const ProblemDetailScreen({super.key, required this.problema, this.probleme});

  @override
  State<ProblemDetailScreen> createState() => _ProblemDetailScreenState();
}

class _ProblemDetailScreenState extends State<ProblemDetailScreen> {
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late Problema _p = widget.problema;
  List<String> _fisiere = []; // căile de pe disc ale fotografiilor
  bool _lucreaza = false;

  @override
  void initState() {
    super.initState();
    _rezolvaFotografii();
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
            StareProblema.rezolvata,
            'Problema a fost marcată ca rezolvată.',
          );
        }
      case _Actiune.publicaDinNou:
        await _schimbaStarea(
          StareProblema.publicata,
          'Problema a fost publicată din nou.',
        );
      case _Actiune.sterge:
        await _sterge();
    }
  }

  Future<void> _schimbaStarea(StareProblema stare, String mesaj) async {
    setState(() => _lucreaza = true);
    try {
      final p = await _probleme.modifica(_p.copyWith(stare: stare));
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
    final eAutor = auth.utilizator?.email == _p.idAutor;
    final autor = auth.numeDupaEmail(_p.idAutor) ?? _p.idAutor;
    final (textStare, fundalStare, culoareStare) = etichetaStare(_p.stare);
    final (textUrgenta, culoareUrgenta) = _urgente[_p.urgenta]!;

    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(
          actions: [
            if (eAutor)
              PopupMenuButton<_Actiune>(
                tooltip: 'Acțiuni',
                enabled: !_lucreaza,
                color: cCream,
                onSelected: _executa,
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _Actiune.modifica,
                    child: Text('Modifică'),
                  ),
                  const PopupMenuItem(
                    value: _Actiune.rezolvata,
                    child: Text('Marchează ca rezolvată'),
                  ),
                  if (_p.stare == StareProblema.inCompletare)
                    const PopupMenuItem(
                      value: _Actiune.publicaDinNou,
                      child: Text('Publică din nou'),
                    ),
                  const PopupMenuItem(
                    value: _Actiune.sterge,
                    child: Text('Șterge', style: TextStyle(color: cWarnFg)),
                  ),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            Text(
              _p.titlu,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Pill(categoriaDupaId(_p.idCategorie)?.denumire ?? 'Fără categorie'),
                Pill(textStare, bg: fundalStare, fg: culoareStare),
                Text(
                  '● $textUrgenta',
                  style: TextStyle(color: culoareUrgenta, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const CircleAvatar(
                  radius: 16,
                  backgroundColor: cGold,
                  child: Icon(Icons.person, size: 18, color: cBrown),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        autor,
                        key: const Key('autor'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (_p.dataPublicarii != null)
                        Text(
                          'Publicată pe ${dataInRomana(_p.dataPublicarii!)}',
                          style: const TextStyle(color: cBrownSoft, fontSize: 13),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SoftCard(
              child: Text(
                _p.descriere,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
            ),
            if (_fisiere.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Fotografii (${_fisiere.length})',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 110,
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
                        borderRadius: BorderRadius.circular(14),
                        child: _Imagine(_fisiere[i], latura: 110, cacheWidth: 330),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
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
