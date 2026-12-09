import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../card_problema.dart';
import '../cautare.dart';
import '../data/probleme_repository.dart';
import '../data/salvari_repository.dart';
import '../data/solutii_repository.dart';
import '../models/problema.dart';
import '../theme.dart';
import 'problem_detail.dart';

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
  late final ProblemeRepository _probleme = widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();
  late final SalvariRepository _salvari = widget.salvari ?? SalvariRepository();

  List<Problema>? _lista; // null = se încarcă
  Map<String, int> _numarSolutii = {};
  bool _eroare = false;

  String? get _email => mounted
      ? context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.utilizator?.email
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
    final email = _email;
    if (email == null) return;
    try {
      final ids = await _salvari.salvate(email);
      final dupaId = {for (final p in await _probleme.toate()) p.id: p};
      final numar = await _solutii.numarPeProbleme();
      if (!mounted) return;
      setState(() {
        _lista = [
          for (final id in ids)
            if (dupaId[id] case final p? when stariCautabile.contains(p.stare)) p,
        ];
        _numarSolutii = numar;
        _eroare = false;
      });
    } catch (_) {
      if (mounted) setState(() => _eroare = true);
    }
  }

  Future<void> _elimina(Problema p) async {
    final email = _email;
    if (email == null) return;
    await _salvari.elimina(email, p.id);
    await _incarca();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Problema a fost eliminată din salvate.'),
        action: SnackBarAction(
          label: 'Anulează',
          textColor: cGold,
          onPressed: () async {
            await _salvari.salveaza(email, p.id);
            await _incarca();
          },
        ),
      ));
  }

  Future<void> _deschide(Problema p) async {
    await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => ProblemDetailScreen(
        problema: p,
        probleme: _probleme,
        solutii: _solutii,
        salvari: _salvari,
      ),
    ));
    await _incarca(); // poate a fost eliminată din detalii
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Salvate', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        color: cBrown,
        onRefresh: _incarca,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
            if (_eroare)
              const _Gol(
                icon: Icons.cloud_off_outlined,
                text: 'Salvările nu au putut fi încărcate. Trage în jos ca să reîncerci.',
              )
            else if (lista == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: cBrown)),
              )
            else if (lista.isEmpty)
              const _Gol(
                icon: Icons.bookmark_border,
                text: 'Nu ai salvat nicio publicație încă.',
                detaliu: 'Apasă pe marcaj în pagina unei probleme ca s-o găsești ușor aici.',
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Text(
                  lista.length == 1 ? '1 problemă salvată' : '${lista.length} probleme salvate',
                  style: const TextStyle(color: cBrownSoft, fontSize: 13),
                ),
              ),
              for (final p in lista)
                CardProblema(
                  key: ValueKey('salvata-${p.id}'),
                  problema: p,
                  numarSolutii: _numarSolutii[p.id] ?? 0,
                  onTap: () => _deschide(p),
                  dreapta: IconButton(
                    tooltip: 'Elimină din salvate',
                    icon: const Icon(Icons.bookmark_remove_outlined, color: cBrownSoft),
                    onPressed: () => _elimina(p),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Gol extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? detaliu;
  const _Gol({required this.icon, required this.text, this.detaliu});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        child: Column(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: cGoldSoft,
              child: Icon(icon, size: 30, color: cBrown),
            ),
            const SizedBox(height: 14),
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (detaliu != null) ...[
              const SizedBox(height: 6),
              Text(detaliu!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: cBrownSoft, fontSize: 14, height: 1.4)),
            ],
          ],
        ),
      );
}
