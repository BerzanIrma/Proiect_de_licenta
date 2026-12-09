import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../avatar.dart';
import '../config/puncte.dart';
import '../data/probleme_repository.dart';
import '../data/recompense_repository.dart';
import '../data/solutii_repository.dart';
import '../format_data.dart';
import '../models/evaluare.dart';
import '../models/problema.dart';
import '../models/recompensa.dart';
import '../models/solutie.dart';
import '../theme.dart';
import '../widgets.dart';
import 'problem_detail.dart';

(Color, Color) _culoriNivel(Nivel n) => switch (n) {
      Nivel.bronze => (const Color(0xFFF1D3B3), const Color(0xFF8A5A2B)),
      Nivel.silver => (const Color(0xFFE3E3E6), const Color(0xFF5B5E66)),
      Nivel.gold => (cGoldSoft, const Color(0xFF8A6A10)),
    };

/// Profilul utilizatorului conectat: nivel și puncte, statistici,
/// recompense și taburile „Problemele mele” / „Soluțiile mele”.
class ProfileScreen extends StatefulWidget {
  /// Crește când profilul trebuie reîncărcat (ex. la deschiderea tabului).
  final int versiune;
  final ProblemeRepository? probleme;
  final SolutiiRepository? solutii;
  final RecompenseRepository? recompense;

  const ProfileScreen({
    super.key,
    this.versiune = 0,
    this.probleme,
    this.solutii,
    this.recompense,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _DateProfil {
  final List<Problema> probleme;
  final List<Solutie> solutii;
  final Map<String, RezumatEvaluari> evaluari;
  final List<Recompensa> recompense;
  final Map<String, Problema> problemeDupaId; // pentru titluri și deschidere
  const _DateProfil(
      this.probleme, this.solutii, this.evaluari, this.recompense, this.problemeDupaId);

  int get puncte => recompense.fold(0, (s, r) => s + r.puncte);
  int get evaluariBune => recompense.where((r) => r.tip == TipRecompensa.evaluareBuna).length;
}

class _ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  late final ProblemeRepository _probleme = widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();
  late final RecompenseRepository _recompense = widget.recompense ?? RecompenseRepository();
  late final TabController _taburi = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {}));

  _DateProfil? _date;
  bool _eroare = false;
  bool _toateRecompensele = false;
  static const _recompenseVizibile = 5;

  String? get _email => mounted
      ? context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.utilizator?.email
      : null;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(ProfileScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) _incarca();
  }

  @override
  void dispose() {
    _taburi.dispose();
    super.dispose();
  }

  Future<void> _incarca() async {
    final email = _email;
    if (email == null) return;
    try {
      final toate = await _probleme.toate();
      final solutii = await _solutii.solutiileAutorului(email);
      final evaluari = await _solutii.evaluariPentru(solutii.map((s) => s.id), email);
      final recompense = await _recompense.alUtilizatorului(email);
      if (!mounted) return;
      setState(() {
        _date = _DateProfil(
          toate.where((p) => p.idAutor == email && p.stare != StareProblema.eliminata).toList()
            ..sort((a, b) => (b.dataPublicarii ?? DateTime(0))
                .compareTo(a.dataPublicarii ?? DateTime(0))),
          solutii,
          evaluari,
          recompense,
          {for (final p in toate) p.id: p},
        );
        _eroare = false;
      });
    } catch (_) {
      if (mounted) setState(() => _eroare = true);
    }
  }

  Future<void> _deschide(Problema p) async {
    await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => ProblemDetailScreen(problema: p, probleme: _probleme, solutii: _solutii),
    ));
    await _incarca();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final u = auth.utilizator;
    final date = _date;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Profil', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'Deconectare',
            icon: const Icon(Icons.logout),
            onPressed: auth.logout,
          ),
        ],
      ),
      body: u == null
          ? const SizedBox.shrink()
          : RefreshIndicator(
              color: cBrown,
              onRefresh: _incarca,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                children: [
                  if (_eroare)
                    const _Mesaj('Profilul nu a putut fi încărcat. Trage în jos ca să reîncerci.')
                  else if (date == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator(color: cBrown)),
                    )
                  else ...[
                    _CardNivel(utilizator: u, puncte: date.puncte),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _Statistica('${date.probleme.length}', 'Probleme', Icons.report_outlined),
                        const SizedBox(width: 10),
                        _Statistica('${date.solutii.length}', 'Soluții', Icons.lightbulb_outline),
                        const SizedBox(width: 10),
                        _Statistica('${date.evaluariBune}', 'Evaluări 4–5', Icons.star_outline_rounded),
                      ],
                    ),
                    const SizedBox(height: 22),
                    _titlu('Recompense', date.recompense.length),
                    const SizedBox(height: 10),
                    ..._recompenseWidget(date),
                    const SizedBox(height: 22),
                    Container(
                      decoration: BoxDecoration(
                        color: cCream.withAlpha(200),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: TabBar(
                        controller: _taburi,
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: cBrown,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: cBrown,
                        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
                        tabs: const [
                          Tab(height: 40, text: 'Problemele mele'),
                          Tab(height: 40, text: 'Soluțiile mele'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Conținutul tabului e în aceeași listă (nu TabBarView), ca
                    // tot profilul să se deruleze împreună.
                    ...(_taburi.index == 0 ? _problemeleMele(date) : _solutiileMele(date)),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _titlu(String text, int numar) => Row(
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

  List<Widget> _recompenseWidget(_DateProfil date) {
    if (date.recompense.isEmpty) {
      return const [
        _Mesaj(
          'Încă nu ai recompense. Primești $puncteEvaluareBuna puncte când o soluție de-a ta '
          'primește nota $notaMinimaPentruPuncte sau 5 și $puncteProblemaRezolvata puncte '
          'când îți marchezi o problemă ca rezolvată.',
        ),
      ];
    }
    final vizibile = _toateRecompensele
        ? date.recompense
        : date.recompense.take(_recompenseVizibile).toList();
    return [
      Container(
        decoration: BoxDecoration(
          color: cCream.withAlpha(235),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            for (final (i, r) in vizibile.indexed) ...[
              if (i > 0) Divider(height: 1, indent: 64, color: cBrownSoft.withAlpha(40)),
              _RandRecompensa(r, titluProblema: date.problemeDupaId[r.idProblema]?.titlu),
            ],
          ],
        ),
      ),
      if (date.recompense.length > _recompenseVizibile)
        Align(
          child: TextButton(
            onPressed: () => setState(() => _toateRecompensele = !_toateRecompensele),
            child: Text(
              _toateRecompensele ? 'Arată mai puține' : 'Vezi toate (${date.recompense.length})',
              style: const TextStyle(color: cBrown),
            ),
          ),
        ),
    ];
  }

  List<Widget> _problemeleMele(_DateProfil date) {
    if (date.probleme.isEmpty) {
      return const [_Mesaj('Nu ai publicat încă nicio problemă. Apasă + ca să publici prima.')];
    }
    return [
      for (final p in date.probleme)
        SoftCard(
          key: ValueKey('problema-${p.id}'),
          onTap: () => _deschide(p),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.titlu, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    if (p.dataPublicarii != null)
                      Text(dataInRomana(p.dataPublicarii!),
                          style: const TextStyle(color: cBrownSoft, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Builder(builder: (_) {
                final (text, fundal, culoare) = etichetaStare(p.stare);
                return Pill(text, bg: fundal, fg: culoare);
              }),
            ],
          ),
        ),
    ];
  }

  List<Widget> _solutiileMele(_DateProfil date) {
    if (date.solutii.isEmpty) {
      return const [_Mesaj('Nu ai propus încă nicio soluție. Deschide o problemă și ajută.')];
    }
    return [
      for (final s in date.solutii)
        Builder(builder: (_) {
          final p = date.problemeDupaId[s.idProblema];
          final ev = date.evaluari[s.id] ?? RezumatEvaluari.gol;
          // O soluție la o problemă ștearsă rămâne în listă, dar nu se deschide.
          final deschisa = p != null && p.stare != StareProblema.eliminata;
          return SoftCard(
            key: ValueKey('solutie-${s.id}'),
            onTap: deschisa ? () => _deschide(p) : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  deschisa ? 'La: ${p.titlu}' : 'La o problemă ștearsă',
                  style: const TextStyle(color: cBrownSoft, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(s.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, height: 1.35)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(ev.numar == 0 ? Icons.star_border_rounded : Icons.star_rounded,
                        size: 18, color: cGoldDeep),
                    const SizedBox(width: 4),
                    Text(
                      ev.numar == 0
                          ? 'Nicio evaluare'
                          : '${ev.medie.toStringAsFixed(1).replaceAll('.', ',')} · '
                              '${ev.numar == 1 ? '1 evaluare' : '${ev.numar} evaluări'}',
                      style: const TextStyle(color: cBrownSoft, fontSize: 13),
                    ),
                    const Spacer(),
                    Text(timpRelativ(s.data),
                        style: const TextStyle(color: cBrownSoft, fontSize: 12)),
                  ],
                ),
              ],
            ),
          );
        }),
    ];
  }
}

class _CardNivel extends StatelessWidget {
  final Utilizator utilizator;
  final int puncte;
  const _CardNivel({required this.utilizator, required this.puncte});

  @override
  Widget build(BuildContext context) {
    final nivel = nivelPentru(puncte);
    final urm = nivel.urmatorul;
    final (fundal, culoare) = _culoriNivel(nivel);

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
              AvatarInitiale(nume: utilizator.nume, email: utilizator.email, raza: 32),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(utilizator.nume,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    Text('Membru din ${lunaSiAnul(utilizator.membruDin)}',
                        style: const TextStyle(color: cBrownSoft)),
                    const SizedBox(height: 8),
                    Container(
                      key: const Key('nivel'),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(14)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.military_tech_outlined, size: 16, color: culoare),
                          const SizedBox(width: 4),
                          Text(nivel.denumire,
                              style: TextStyle(color: culoare, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$puncte',
                  key: const Key('puncte'),
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1)),
              const SizedBox(width: 6),
              const Text('puncte', style: TextStyle(color: cBrownSoft)),
              const Spacer(),
              Flexible(
                child: Text(
                  urm == null
                      ? 'Nivel maxim'
                      : '${urm.prag - puncte} până la ${urm.denumire}',
                  key: const Key('pana_la_urmatorul'),
                  textAlign: TextAlign.end,
                  style: const TextStyle(color: cBrownSoft, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: urm == null
                ? 'Nivel maxim atins'
                : 'Progres spre ${urm.denumire}: $puncte din ${urm.prag} puncte',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                key: const Key('progres_nivel'),
                value: progresSpreUrmatorul(puncte),
                minHeight: 10,
                color: cGold,
                backgroundColor: const Color(0xFFEADFCB),
              ),
            ),
          ),
          if (urm != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(nivel.denumire, style: const TextStyle(color: cBrownSoft, fontSize: 12)),
                const Spacer(),
                Text('${urm.denumire} · ${urm.prag}',
                    style: const TextStyle(color: cBrownSoft, fontSize: 12)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Statistica extends StatelessWidget {
  final String numar;
  final String eticheta;
  final IconData icon;
  const _Statistica(this.numar, this.eticheta, this.icon);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Semantics(
          label: '$eticheta: $numar',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: cCream.withAlpha(235),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Icon(icon, size: 20, color: cBrownSoft),
                const SizedBox(height: 4),
                Text(numar, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                Text(eticheta,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: cBrownSoft, fontSize: 12)),
              ],
            ),
          ),
        ),
      );
}

class _RandRecompensa extends StatelessWidget {
  final Recompensa r;
  final String? titluProblema;
  const _RandRecompensa(this.r, {required this.titluProblema});

  @override
  Widget build(BuildContext context) {
    final titlu = titluProblema == null ? 'o problemă' : '„$titluProblema”';
    final (icon, text) = switch (r.tip) {
      TipRecompensa.evaluareBuna => (
          Icons.star_rounded,
          'Soluția ta la $titlu a primit nota ${r.nota ?? notaMinimaPentruPuncte}'
        ),
      TipRecompensa.problemaRezolvata => (Icons.task_alt, 'Ai rezolvat problema $titlu'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: cGoldSoft,
            child: Icon(icon, size: 20, color: cBrown),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: const TextStyle(fontSize: 14, height: 1.3)),
                Text(timpRelativ(r.data),
                    style: const TextStyle(color: cBrownSoft, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text('+${r.puncte}',
              style: const TextStyle(
                  color: cGreenFg, fontWeight: FontWeight.w700, fontSize: 16)),
        ],
      ),
    );
  }
}

class _Mesaj extends StatelessWidget {
  final String text;
  const _Mesaj(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: cBrownSoft, fontSize: 14, height: 1.4)),
      );
}
