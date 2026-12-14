import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/animatii/intrare_cascada.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/core/widgets/card_problema.dart';
import 'package:asistenta_casnica/core/utils/cautare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/salvari_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';

/// Problemele salvate de utilizatorul curent, de la cea salvată cel mai
/// recent, cu eliminare. Apar doar cele încă publicate sau rezolvate;
/// marcajul rămâne și pentru celelalte, ca să reapară dacă sunt republicate.
class SavedScreen extends StatefulWidget {
  /// Crește când ecranul e deschis, ca lista să se reîncarce.
  final int versiune;
  final ProblemeRepository? probleme;
  final SolutiiRepository? solutii;
  final SalvariRepository? salvari;
  const SavedScreen({
    super.key,
    this.versiune = 0,
    this.probleme,
    this.solutii,
    this.salvari,
  });

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();
  late final SalvariRepository _salvari = widget.salvari ?? SalvariRepository();

  List<Problema>? _lista; // null = se încarcă
  Map<String, int> _numarSolutii = {};

  /// Mesajul afișat când lista nu a putut fi încărcată.
  String? _eroare;

  String? get _idUtilizator => mounted
      ? context
            .getInheritedWidgetOfExactType<AuthScope>()
            ?.notifier
            ?.utilizator
            ?.id
      : null;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(SavedScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) _incarca();
  }

  Future<void> _incarca() async {
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null) return;
    try {
      final ids = await _salvari.salvate(idUtilizator);
      final dupaId = {for (final p in await _probleme.toate()) p.id: p};
      final numar = await _solutii.numarPeProbleme();
      if (!mounted) return;
      setState(() {
        _lista = [
          for (final id in ids)
            if (dupaId[id] case final p? when stariCautabile.contains(p.stare))
              p,
        ];
        _numarSolutii = numar;
        _eroare = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _eroare = mesajSalvari(
            e,
            mesajEroare(e, 'Salvările nu au putut fi încărcate.'),
          ),
        );
      }
    }
  }

  Future<void> _elimina(Problema p) async {
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null) return;
    try {
      await _salvari.elimina(idUtilizator, p.id);
    } catch (e) {
      _mesaj(mesajSalvari(e, 'Salvarea nu a putut fi eliminată.'));
      return;
    }
    await _incarca();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Problema a fost eliminată din salvate.'),
          action: SnackBarAction(
            label: 'Anulează',
            textColor: cPrimar,
            onPressed: () async {
              try {
                await _salvari.salveaza(idUtilizator, p.id);
              } catch (e) {
                _mesaj(mesajSalvari(e, 'Problema nu a putut fi salvată.'));
                return;
              }
              await _incarca();
            },
          ),
        ),
      );
  }

  void _mesaj(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _deschide(Problema p) async {
    await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProblemDetailScreen(
          problema: p,
          probleme: _probleme,
          solutii: _solutii,
          salvari: _salvari,
        ),
      ),
    );
    await _incarca(); // poate a fost eliminată din detalii
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text(
          'Salvate',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: RefreshIndicator(
        color: cText,
        onRefresh: _incarca,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
            if (_eroare case final eroare?)
              StareGoala(
                icon: Icons.cloud_off_outlined,
                text: '$eroare Trage în jos ca să reîncerci.',
              )
            else if (lista == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: cText)),
              )
            else if (lista.isEmpty)
              const StareGoala(
                icon: Icons.bookmark_border,
                text: 'Nu ai salvat nicio publicație încă.',
                detaliu: 'Apasă pe marcaj în pagina unei probleme ca s-o găsești ușor aici.',
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Text(
                  lista.length == 1
                      ? '1 problemă salvată'
                      : '${lista.length} probleme salvate',
                  style: const TextStyle(color: cTextFin, fontSize: 13),
                ),
              ),
              for (final (i, p) in lista.indexed)
                IntrareCascada(
                  key: ValueKey('intrare-${p.id}'),
                  index: i,
                  child: CardProblema(
                    key: ValueKey('salvata-${p.id}'),
                    problema: p,
                    numarSolutii: _numarSolutii[p.id] ?? 0,
                    onTap: () => _deschide(p),
                    dreapta: IconButton(
                      tooltip: 'Elimină din salvate',
                      icon: const Icon(
                        Icons.bookmark_remove_outlined,
                        color: cTextFin,
                      ),
                      onPressed: () => _elimina(p),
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
