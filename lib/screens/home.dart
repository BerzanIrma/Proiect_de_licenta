import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../data/categorii.dart';
import '../data/probleme_repository.dart';
import '../data/solutii_repository.dart';
import '../models/categorie.dart';
import '../models/problema.dart';
import '../theme.dart';
import '../widgets.dart';
import 'problem_detail.dart';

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

  const HomeScreen(
      {super.key, this.versiune = 0, this.probleme, this.solutii, this.onCauta});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ProblemeRepository _probleme = widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();

  List<Problema>? _lista; // null = încă se încarcă
  Map<String, int> _numarSolutii = {};
  bool _eroare = false;
  Categorie? _filtru; // null = Toate
  Sortare _sortare = Sortare.celeMaiNoi;
  bool _ro = true; // doar aspectul comutatorului; traducerea vine mai târziu

  static const _vizibile = {StareProblema.publicata, StareProblema.rezolvata};

  /// Problemele în completare le vede doar autorul lor.
  static bool _vizibila(Problema p, String? emailUtilizator) =>
      _vizibile.contains(p.stare) ||
      (p.stare == StareProblema.inCompletare && p.idAutor == emailUtilizator);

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
          .where((p) => _vizibile.contains(p.stare) || p.stare == StareProblema.inCompletare)
          .toList();
      if (!mounted) return;
      setState(() {
        _lista = vizibile;
        _numarSolutii = numar;
        _eroare = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lista = [];
        _eroare = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final utilizator = AuthScope.of(context).utilizator;
    final prenume = utilizator?.nume.trim().split(RegExp(r'\s+')).first ?? '';

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: cBrown,
        onRefresh: _incarca,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            Row(children: [
              Expanded(
                child: Text(prenume.isEmpty ? 'Bună ziua!' : 'Bună ziua, $prenume!',
                    style: const TextStyle(color: cBrownSoft, fontSize: 16)),
              ),
              // Doar iconița; ecranul de notificări vine mai târziu.
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.notifications_none, color: cBrown, semanticLabel: 'Notificări'),
              ),
              Container(
                decoration: BoxDecoration(color: cCream, borderRadius: BorderRadius.circular(24)),
                padding: const EdgeInsets.all(4),
                child: Row(children: [
                  _limba('RO', _ro, () => setState(() => _ro = true)),
                  _limba('RU', !_ro, () => setState(() => _ro = false)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            const Text('Ce s-a stricat azi?',
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w300)),
            const SizedBox(height: 20),
            SoftCard(
              onTap: widget.onCauta,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: const Row(children: [
                Icon(Icons.search, color: cBrownSoft),
                SizedBox(width: 10),
                Expanded(child: Text('Caută o problemă…', style: TextStyle(color: cBrownSoft))),
              ]),
            ),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                _chip('Toate', _filtru == null, () => setState(() => _filtru = null)),
                for (final c in categorii)
                  _chip(c.denumire, _filtru == c, () => setState(() => _filtru = c)),
              ]),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Sortează:', style: TextStyle(color: cBrownSoft, fontSize: 14)),
                _optiuneSortare('Cele mai noi', Sortare.celeMaiNoi),
                _optiuneSortare('Cele mai urgente', Sortare.celeMaiUrgente),
              ],
            ),
            const SizedBox(height: 16),
            ..._continut(),
          ],
        ),
      ),
    );
  }

  Future<void> _deschide(Problema p) async {
    final rezultat = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => ProblemDetailScreen(problema: p, probleme: _probleme),
    ));
    if (!mounted) return;
    if (rezultat == rezultatStearsa) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Problema a fost ștearsă.')));
    }
    await _incarca();
  }

  List<Widget> _continut() {
    final email = AuthScope.of(context).utilizator?.email;
    final lista = _lista?.where((p) => _vizibila(p, email)).toList();
    if (lista == null) {
      return const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator(color: cBrown)),
        ),
      ];
    }
    if (_eroare) return [_mesaj('Problemele nu au putut fi încărcate. Trage în jos ca să reîncerci.')];
    if (lista.isEmpty) return [_mesaj('Nicio problemă încă. Apasă + ca să publici prima.')];

    final filtrate =
        _filtru == null ? lista : lista.where((p) => p.idCategorie == _filtru!.id).toList();
    if (filtrate.isEmpty) return [_mesaj('Nu există probleme în această categorie.')];
    _sorteaza(filtrate);

    return [
      for (final p in filtrate)
        _CardProblema(
          problema: p,
          numarSolutii: _numarSolutii[p.id] ?? 0,
          onTap: () => _deschide(p),
        ),
    ];
  }

  void _sorteaza(List<Problema> lista) {
    int dupaData(Problema a, Problema b) =>
        (b.dataPublicarii ?? DateTime(0)).compareTo(a.dataPublicarii ?? DateTime(0));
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
    return GestureDetector(
      onTap: () => setState(() => _sortare = valoare),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: activ ? cGoldSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: activ ? cGold : cBrownSoft.withAlpha(90)),
        ),
        child: Text(text,
            style: TextStyle(
                color: cBrown,
                fontSize: 13,
                fontWeight: activ ? FontWeight.w600 : FontWeight.normal)),
      ),
    );
  }

  Widget _limba(String t, bool activ, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
              color: activ ? cBrown : Colors.transparent, borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: TextStyle(color: activ ? Colors.white : cBrownSoft)),
        ),
      );

  Widget _mesaj(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: cBrownSoft, fontSize: 16)),
      );

  Widget _chip(String t, bool activ, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: activ ? cBrown : cCream, borderRadius: BorderRadius.circular(22)),
            child: Text(t, style: TextStyle(color: activ ? Colors.white : cBrown)),
          ),
        ),
      );
}

class _CardProblema extends StatelessWidget {
  final Problema problema;
  final int numarSolutii;
  final VoidCallback onTap;
  const _CardProblema(
      {required this.problema, required this.numarSolutii, required this.onTap});

  static const _iconite = <String, IconData>{
    'electrocasnice': Icons.local_laundry_service_outlined,
    'instalatii_sanitare': Icons.water_drop_outlined,
    'electricitate': Icons.bolt_outlined,
    'incalzire_climatizare': Icons.thermostat_outlined,
    'reparatii_intretinere': Icons.handyman_outlined,
    'curatenie_igiena': Icons.cleaning_services_outlined,
  };

  static const _urgenta = <NivelUrgenta, (String, Color)>{
    NivelUrgenta.scazut: ('Urgență scăzută', cGreenFg),
    NivelUrgenta.mediu: ('Urgență medie', cOrange),
    NivelUrgenta.ridicat: ('Urgență ridicată', cWarnFg),
  };

  @override
  Widget build(BuildContext context) {
    final categorie = categoriaDupaId(problema.idCategorie);
    final (eticheta, culoare) = _urgenta[problema.urgenta]!;
    final rezolvata = problema.stare == StareProblema.rezolvata;

    return SoftCard(
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [cGoldSoft, cGold]),
              borderRadius: BorderRadius.circular(18)),
          child: Icon(_iconite[problema.idCategorie] ?? Icons.home_repair_service_outlined,
              size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(problema.titlu,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Pill(categorie?.denumire ?? 'Fără categorie'),
                if (rezolvata) const Pill('Soluționată', bg: cGreenBg, fg: cGreenFg),
                if (problema.stare == StareProblema.inCompletare)
                  const Pill('În completare', bg: cGoldSoft),
                Text('● $eticheta', style: TextStyle(color: culoare, fontSize: 13)),
                Text(_textSolutii(numarSolutii),
                    style: const TextStyle(color: cBrownSoft, fontSize: 13)),
              ],
            ),
          ]),
        ),
      ]),
    );
  }

  static String _textSolutii(int n) => switch (n) {
        0 => 'Nicio soluție',
        1 => '1 soluție',
        < 20 => '$n soluții',
        _ => '$n de soluții',
      };
}
