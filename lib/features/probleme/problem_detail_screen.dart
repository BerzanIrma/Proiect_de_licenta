import 'package:flutter/material.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/core/widgets/banner_risc.dart';
import 'package:asistenta_casnica/core/widgets/dialog_raportare.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/salvari_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/core/utils/risc.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/probleme/new_problem_screen.dart';
import 'package:asistenta_casnica/features/solutii/sectiune_solutii.dart';
import 'package:asistenta_casnica/features/probleme/widgets/detalii_widgets.dart';

/// Rezultatul cu care se închide ecranul de detalii după o ștergere.
const rezultatStearsa = 'stearsa';

enum _Actiune { modifica, rezolvata, publicaDinNou, sterge }

/// Detaliile unei probleme. Autorul are un meniu cu Modifică, Marchează ca
/// rezolvată, Publică din nou (dacă e în completare) și Șterge. Ceilalți
/// utilizatori conectați pot raporta problema.
/// Se închide cu [rezultatStearsa] după ștergere.
class ProblemDetailScreen extends StatefulWidget {
  final Problema problema;
  final ProblemeRepository? probleme;
  final SolutiiRepository? solutii;
  final SalvariRepository? salvari;

  /// Soluția ale cărei comentarii apar deschise de la început.
  final String? discutieDeschisa;
  const ProblemDetailScreen({
    super.key,
    required this.problema,
    this.probleme,
    this.solutii,
    this.salvari,
    this.discutieDeschisa,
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

  String? get _idUtilizator => mounted
      ? context
            .getInheritedWidgetOfExactType<AuthScope>()
            ?.notifier
            ?.utilizator
            ?.id
      : null;

  Future<void> _citesteSalvarea() async {
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null) return;
    try {
      final salvata = await _salvari.esteSalvata(idUtilizator, _p.id);
      if (mounted) setState(() => _salvata = salvata);
    } catch (_) {
      // Fără internet marcajul rămâne gol; apăsarea lui arată eroarea.
    }
  }

  Future<void> _comutaSalvarea() async {
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null) return;
    try {
      final salvata = await _salvari.comuta(idUtilizator, _p.id);
      if (!mounted) return;
      setState(() => _salvata = salvata);
      _mesaj(
        salvata
            ? 'Problema a fost salvată.'
            : 'Problema a fost eliminată din salvate.',
      );
    } catch (e) {
      if (mounted) {
        _mesaj(mesajSalvari(e, 'Salvarea nu a reușit. Încearcă din nou.'));
      }
    }
  }

  late Problema _p = widget.problema;
  List<String> _fisiere = []; // adresele sau căile fotografiilor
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
        fisiere.add(await _probleme.sursaFotografie(r));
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
          _mesaj(
            'Modificările au fost salvate. Problema este acum în completare.',
          );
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

  Future<void> _schimbaStarea(
    Future<Problema> Function() operatie,
    String mesaj,
  ) async {
    setState(() => _lucreaza = true);
    try {
      final p = await operatie();
      if (!mounted) return;
      setState(() => _p = p);
      _mesaj(mesaj);
    } catch (e) {
      if (mounted) {
        _mesaj(
          mesajEroare(
            e,
            'Modificarea nu a putut fi salvată. Încearcă din nou.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _sterge() async {
    final confirmat = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cSuprafata,
        title: const Text('Ștergi problema?'),
        content: const Text('Nu va mai apărea în liste.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anulează', style: TextStyle(color: cText)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: cRisc),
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
    } catch (e) {
      if (!mounted) return;
      setState(() => _lucreaza = false);
      _mesaj(
        mesajEroare(e, 'Problema nu a putut fi ștearsă. Încearcă din nou.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final idUtilizator = auth.utilizator?.id;
    final eAutor = idUtilizator == _p.idAutor;
    final poatePropune =
        idUtilizator != null &&
        const {
          StareProblema.publicata,
          StareProblema.rezolvata,
        }.contains(_p.stare);

    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Detalii problemă',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          actions: [
            if (idUtilizator != null && _salvata != null)
              IconButton(
                tooltip: _salvata! ? 'Elimină din salvate' : 'Salvează',
                icon: Icon(
                  _salvata! ? Icons.bookmark : Icons.bookmark_border,
                  color: _salvata! ? cStea : cText,
                ),
                onPressed: _comutaSalvarea,
              ),
            if (idUtilizator != null && !eAutor)
              IconButton(
                key: const Key('raporteaza_problema'),
                tooltip: 'Raportează',
                icon: const Icon(Icons.outlined_flag, color: cText),
                onPressed: () => raporteazaContinut(
                  context,
                  repo: _probleme,
                  tip: TipContinut.problema,
                  idContinut: _p.id,
                  idUtilizator: idUtilizator,
                ),
              ),
            if (eAutor)
              PopupMenuButton<_Actiune>(
                tooltip: 'Acțiuni',
                enabled: !_lucreaza,
                color: cSuprafata,
                onSelected: _executa,
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _Actiune.modifica,
                    child: ElementMeniu(Icons.edit_outlined, 'Modifică'),
                  ),
                  const PopupMenuItem(
                    value: _Actiune.rezolvata,
                    child: ElementMeniu(
                      Icons.task_alt,
                      'Marchează ca rezolvată',
                    ),
                  ),
                  if (_p.stare == StareProblema.inCompletare)
                    const PopupMenuItem(
                      value: _Actiune.publicaDinNou,
                      child: ElementMeniu(
                        Icons.publish_outlined,
                        'Publică din nou',
                      ),
                    ),
                  const PopupMenuItem(
                    value: _Actiune.sterge,
                    child: ElementMeniu(
                      Icons.delete_outline,
                      'Șterge',
                      culoare: cRisc,
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            CardDetaliiProblema(
              problema: _p,
              autor: _p.numeAutor ?? auth.numeDupaId(_p.idAutor) ?? _p.idAutor,
            ),
            if (areRisc(_p.titlu, _p.descriere)) ...[
              const SizedBox(height: 14),
              const BannerRisc(),
            ],
            if (_fisiere.isNotEmpty) ...[
              const SizedBox(height: 20),
              TitluSectiune('Fotografii', numar: _fisiere.length),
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
                        child: ImagineProblema(
                          _fisiere[i],
                          latura: 104,
                          cacheWidth: 312,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            SectiuneSolutii(
              key: _cheieSolutii,
              problema: _p,
              solutii: _solutii,
              probleme: _probleme,
              discutieDeschisa: widget.discutieDeschisa,
            ),
          ],
        ),
        bottomNavigationBar: poatePropune
            ? BaraPropunere(
                nume: auth.utilizator!.nume,
                email: idUtilizator,
                onTap: () => _cheieSolutii.currentState?.deschidePropunere(),
              )
            : null,
      ),
    );
  }
}
