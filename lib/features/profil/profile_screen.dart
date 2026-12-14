import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/animatii/fundal_plan.dart';

import 'package:asistenta_casnica/core/utils/etichete.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/core/widgets/avatar.dart';
import 'package:asistenta_casnica/core/config/puncte.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/recompense_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/data/models/evaluare.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/recompensa.dart';
import 'package:asistenta_casnica/data/models/solutie.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/administrare/raportari_screen.dart';

(Color, Color) _culoriNivel(Nivel n) => switch (n) {
  Nivel.bronze => (const Color(0xFFF6E1CF), const Color(0xFF9A5B2B)),
  Nivel.silver => (const Color(0xFFE3E3E6), const Color(0xFF5B5E66)),
  // Gold rămâne auriu: e o medalie, nu culoarea aplicației.
  Nivel.gold => (const Color(0xFFFFF1C9), const Color(0xFF8A6A10)),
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

  /// Pe server: `profiluri.puncte`, acordate de trigger-e. Nivelul se
  /// calculează din ele cu [nivelPentru].
  final int puncte;
  final ReguliPuncte reguli;
  const _DateProfil(
    this.probleme,
    this.solutii,
    this.evaluari,
    this.recompense,
    this.problemeDupaId,
    this.puncte,
    this.reguli,
  );

  int get evaluariBune =>
      recompense.where((r) => r.tip == TipRecompensa.evaluareBuna).length;
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();
  late final RecompenseRepository _recompense =
      widget.recompense ?? RecompenseRepository();
  late final TabController _taburi = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {}));

  _DateProfil? _date;

  /// Mesajul afișat când profilul nu a putut fi încărcat.
  String? _eroare;
  bool _toateRecompensele = false;
  static const _recompenseVizibile = 5;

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
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null) return;
    try {
      final toate = await _probleme.toate();
      final solutii = await _solutii.solutiileAutorului(idUtilizator);
      final evaluari = await _solutii.evaluariPentru(
        solutii.map((s) => s.id),
        idUtilizator,
      );
      final recompense = await _recompense.alUtilizatorului(idUtilizator);
      final puncte = await _recompense.puncte(idUtilizator);
      final reguli = await _recompense.reguliPuncte();
      if (!mounted) return;
      setState(() {
        _date = _DateProfil(
          toate
              .where(
                (p) =>
                    p.idAutor == idUtilizator &&
                    p.stare != StareProblema.eliminata,
              )
              .toList()
            ..sort(
              (a, b) => (b.dataPublicarii ?? DateTime(0)).compareTo(
                a.dataPublicarii ?? DateTime(0),
              ),
            ),
          solutii,
          evaluari,
          recompense,
          {for (final p in toate) p.id: p},
          puncte,
          reguli,
        );
        _eroare = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _eroare = mesajSolutii(
            e,
            mesajEroare(e, 'Profilul nu a putut fi încărcat.'),
          ),
        );
      }
    }
  }

  Future<void> _deschide(Problema p) async {
    await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProblemDetailScreen(
          problema: p,
          probleme: _probleme,
          solutii: _solutii,
        ),
      ),
    );
    await _incarca();
  }

  Future<void> _deschideRaportari() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RaportariScreen(probleme: _probleme, solutii: _solutii),
      ),
    );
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
        title: const Text(
          'Profil',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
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
              color: cText,
              onRefresh: _incarca,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                children: [
                  if (_eroare case final eroare?)
                    _Mesaj('$eroare Trage în jos ca să reîncerci.')
                  else if (date == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(
                        child: CircularProgressIndicator(color: cText),
                      ),
                    )
                  else ...[
                    _CardNivel(utilizator: u, puncte: date.puncte),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _Statistica(
                          '${date.probleme.length}',
                          'Probleme',
                          Icons.report_outlined,
                        ),
                        const SizedBox(width: 10),
                        _Statistica(
                          '${date.solutii.length}',
                          'Soluții',
                          Icons.lightbulb_outline,
                        ),
                        const SizedBox(width: 10),
                        _Statistica(
                          '${date.evaluariBune}',
                          'Evaluări 4–5',
                          Icons.star_outline_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    _titlu('Recompense', date.recompense.length),
                    const SizedBox(height: 10),
                    ..._recompenseWidget(date),
                    if (u.esteAdministrator) ...[
                      const SizedBox(height: 22),
                      _SectiuneAdministrare(onRaportari: _deschideRaportari),
                    ],
                    const SizedBox(height: 22),
                    Container(
                      decoration: BoxDecoration(
                        color: cSuprafata.withAlpha(200),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: TabBar(
                        controller: _taburi,
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: cText,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: cText,
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                        tabs: const [
                          Tab(height: 40, text: 'Problemele mele'),
                          Tab(height: 40, text: 'Soluțiile mele'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Conținutul tabului e în aceeași listă (nu TabBarView), ca
                    // tot profilul să se deruleze împreună.
                    ...(_taburi.index == 0
                        ? _problemeleMele(date)
                        : _solutiileMele(date)),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _titlu(String text, int numar) => Row(
    children: [
      Text(
        text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(
          color: cPrimarFin,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$numar',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );

  List<Widget> _recompenseWidget(_DateProfil date) {
    if (date.recompense.isEmpty) {
      return [
        _Mesaj(
          'Încă nu ai recompense. Primești ${date.reguli.solutieUtila} puncte '
          'când o soluție de-a ta primește nota $notaMinimaPentruPuncte sau 5 '
          'și ${date.reguli.problemaRezolvata} puncte când îți marchezi o '
          'problemă ca rezolvată.',
        ),
      ];
    }
    final vizibile = _toateRecompensele
        ? date.recompense
        : date.recompense.take(_recompenseVizibile).toList();
    return [
      Container(
        decoration: BoxDecoration(
          color: cSuprafata.withAlpha(235),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            for (final (i, r) in vizibile.indexed) ...[
              if (i > 0)
                Divider(height: 1, indent: 64, color: cTextFin.withAlpha(40)),
              _RandRecompensa(
                r,
                titluProblema: date.problemeDupaId[r.idProblema]?.titlu,
              ),
            ],
          ],
        ),
      ),
      if (date.recompense.length > _recompenseVizibile)
        Align(
          child: TextButton(
            onPressed: () =>
                setState(() => _toateRecompensele = !_toateRecompensele),
            child: Text(
              _toateRecompensele
                  ? 'Arată mai puține'
                  : 'Vezi toate (${date.recompense.length})',
              style: const TextStyle(color: cText),
            ),
          ),
        ),
    ];
  }

  List<Widget> _problemeleMele(_DateProfil date) {
    if (date.probleme.isEmpty) {
      return const [
        _Mesaj(
          'Nu ai publicat încă nicio problemă. Apasă + ca să publici prima.',
        ),
      ];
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
                    Text(
                      p.titlu,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (p.dataPublicarii != null)
                      Text(
                        dataInRomana(p.dataPublicarii!),
                        style: const TextStyle(color: cTextFin, fontSize: 12),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Builder(
                builder: (_) {
                  final (text, fundal, culoare) = etichetaStare(p.stare);
                  return Pill(text, bg: fundal, fg: culoare);
                },
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _solutiileMele(_DateProfil date) {
    if (date.solutii.isEmpty) {
      return const [
        _Mesaj(
          'Nu ai propus încă nicio soluție. Deschide o problemă și ajută.',
        ),
      ];
    }
    return [
      for (final s in date.solutii)
        Builder(
          builder: (_) {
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
                    style: const TextStyle(color: cTextFin, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, height: 1.35),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        ev.numar == 0
                            ? Icons.star_border_rounded
                            : Icons.star_rounded,
                        size: 18,
                        color: cStea,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        ev.numar == 0
                            ? 'Nicio evaluare'
                            : '${ev.medie.toStringAsFixed(1).replaceAll('.', ',')} · '
                                  '${ev.numar == 1 ? '1 evaluare' : '${ev.numar} evaluări'}',
                        style: const TextStyle(color: cTextFin, fontSize: 13),
                      ),
                      const Spacer(),
                      Text(
                        timpRelativ(s.data),
                        style: const TextStyle(color: cTextFin, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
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
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: gradientPrimar,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: cPrimar.withAlpha(70),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      // Textul e alb pe gradient; cercul decorativ e în spate.
      child: Stack(
        children: [
          Positioned.fill(
            child: FundalPlan(
              lumini: [Colors.white.withAlpha(110), cAuriuInchis.withAlpha(80)],
              culoareDesen: cUnelteAnimate,
              iconite: 5,
              perioada: const Duration(seconds: 34),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: cPeGradient),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Color(0x40FFFFFF),
                          shape: BoxShape.circle,
                        ),
                        child: AvatarInitiale(
                          nume: utilizator.nume,
                          email: utilizator.email,
                          raza: 32,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              utilizator.nume,
                              style: const TextStyle(
                                color: cPeGradient,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Membru din ${lunaSiAnul(utilizator.membruDin)}',
                              style: const TextStyle(color: cPeGradientFin),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              key: const Key('nivel'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: fundal,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.military_tech_outlined,
                                    size: 16,
                                    color: culoare,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    nivel.denumire,
                                    style: TextStyle(
                                      color: culoare,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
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
                      Text(
                        '$puncte',
                        key: const Key('puncte'),
                        style: const TextStyle(
                          color: cPeGradient,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'puncte',
                        style: TextStyle(color: cPeGradientFin),
                      ),
                      const Spacer(),
                      Flexible(
                        child: Text(
                          urm == null
                              ? 'Nivel maxim'
                              : '${urm.prag - puncte} până la ${urm.denumire}',
                          key: const Key('pana_la_urmatorul'),
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: cPeGradient,
                            fontSize: 13,
                          ),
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
                        color: cPrimar,
                        backgroundColor: cPrimar.withAlpha(40),
                      ),
                    ),
                  ),
                  if (urm != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          nivel.denumire,
                          style: const TextStyle(
                            color: cPeGradientFin,
                            fontSize: 12,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${urm.denumire} · ${urm.prag}',
                          style: const TextStyle(
                            color: cPeGradientFin,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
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
          color: cSuprafata,
          borderRadius: BorderRadius.circular(20),
          boxShadow: umbraCard(),
        ),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: cPrimarFin,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: cPrimar),
            ),
            const SizedBox(height: 4),
            Text(
              numar,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            Text(
              eticheta,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: cTextFin, fontSize: 12),
            ),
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
        'Soluția ta la $titlu a primit nota ${r.nota ?? notaMinimaPentruPuncte}',
      ),
      TipRecompensa.problemaRezolvata => (
        Icons.task_alt,
        'Ai rezolvat problema $titlu',
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: cPrimarFin,
            child: Icon(icon, size: 20, color: cPrimar),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: const TextStyle(fontSize: 14, height: 1.3)),
                Text(
                  timpRelativ(r.data),
                  style: const TextStyle(color: cTextFin, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '+${r.puncte}',
            style: const TextStyle(
              color: cVerde,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

/// Secțiunea vizibilă doar administratorilor: intrarea spre „Raportări”.
class _SectiuneAdministrare extends StatelessWidget {
  final VoidCallback onRaportari;
  const _SectiuneAdministrare({required this.onRaportari});

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('administrare'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(Icons.admin_panel_settings_outlined, color: cText),
          SizedBox(width: 8),
          Text(
            'Administrare',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: 10),
      SoftCard(
        key: const Key('deschide_raportari'),
        onTap: onRaportari,
        child: const Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: cPrimarFin,
              child: Icon(Icons.outlined_flag, size: 20, color: cPrimar),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Raportări',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Conținutul raportat de utilizatori',
                    style: TextStyle(color: cTextFin, fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: cTextFin),
          ],
        ),
      ),
    ],
  );
}

class _Mesaj extends StatelessWidget {
  final String text;
  const _Mesaj(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: cTextFin, fontSize: 14, height: 1.4),
    ),
  );
}
