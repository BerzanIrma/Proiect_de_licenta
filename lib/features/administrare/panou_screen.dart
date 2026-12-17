import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/models/statistici_admin.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/features/administrare/widgets/grafic_zile.dart';

/// „12 345”: cifrele grupate câte trei, cu spațiu.
String cuMii(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

String _nr(int? n) => n == null ? '–' : cuMii(n);

/// Prima pagină a administratorului: cifre agregate (statistici_admin()),
/// fără persoane. Cardul raportărilor deschide fila Raportări.
class PanouScreen extends StatefulWidget {
  final AdministrareRepository repo;
  final int versiune;
  final VoidCallback? onDeschideRaportari;
  const PanouScreen({
    super.key,
    required this.repo,
    this.versiune = 0,
    this.onDeschideRaportari,
  });

  @override
  State<PanouScreen> createState() => _PanouScreenState();
}

class _PanouScreenState extends State<PanouScreen> {
  StatisticiAdmin? _s;
  String? _eroare;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(PanouScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) _incarca();
  }

  Future<void> _incarca() async {
    try {
      final s = await widget.repo.statistici();
      if (!mounted) return;
      setState(() {
        _s = s;
        _eroare = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _eroare = mesajAdministrare(e, context.t.adminPanouNeincarcat),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final t = context.t;
    final ora = s?.calculatLa?.toLocal();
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
              titlu: t.adminPanou,
              subtitlu: ora == null
                  ? t.adminPanouSubtitlu
                  : t.adminActualizatLa(
                      '${ora.hour.toString().padLeft(2, '0')}:'
                      '${ora.minute.toString().padLeft(2, '0')}',
                    ),
              icon: Icons.space_dashboard_rounded,
              jos: Row(
                children: [
                  PlacaStatistica(
                    valoare: _nr(s?.utilizatoriTotal),
                    eticheta: t.adminStatUtilizatori,
                    icon: Icons.people_alt_outlined,
                    cheieValoare: const Key('panou_utilizatori'),
                  ),
                  const SizedBox(width: 10),
                  PlacaStatistica(
                    valoare: _nr(s?.problemeTotal),
                    eticheta: t.adminStatProbleme,
                    icon: Icons.assignment_outlined,
                    cheieValoare: const Key('panou_probleme'),
                  ),
                  const SizedBox(width: 10),
                  PlacaStatistica(
                    valoare: _nr(s?.raportariNerezolvate),
                    eticheta: t.adminDeRezolvat,
                    icon: Icons.flag_outlined,
                    accent: (s?.raportariRestante ?? 0) > 0
                        ? const Color(0xFFFF9C7A)
                        : cAccentCaldDeschis,
                    cheieValoare: const Key('panou_nerezolvate'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: _eroare != null
                  ? StareEroareAdmin(
                      mesaj: _eroare!,
                      onReincearca: () {
                        setState(() => _eroare = null);
                        _incarca();
                      },
                    )
                  : s == null
                  ? const ScheletLista(key: Key('schelet_panou'), numar: 4)
                  : _Continut(
                      s,
                      onDeschideRaportari: widget.onDeschideRaportari,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Continut extends StatelessWidget {
  final StatisticiAdmin s;
  final VoidCallback? onDeschideRaportari;
  const _Continut(this.s, {this.onDeschideRaportari});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CardRaportari(s, onTap: onDeschideRaportari),
        const SizedBox(height: 22),
        TitluAdmin(t.adminPanouActivitate),
        _Saptamana(s),
        const SizedBox(height: 12),
        _CardProbleme(s),
        const SizedBox(height: 12),
        _Interactiuni(s),
        const SizedBox(height: 22),
        TitluAdmin(t.adminGraficTitlu),
        _Card(child: GraficZile(s.peZile)),
        const SizedBox(height: 22),
        TitluAdmin(t.adminPanouCategorii),
        _Card(child: _BareCategorii(s.peCategorii)),
        const SizedBox(height: 22),
        TitluAdmin(t.adminPanouTraduceri),
        _Card(child: _Traduceri(s.traduceri)),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
    decoration: BoxDecoration(
      color: cSuprafata,
      borderRadius: BorderRadius.circular(22),
      boxShadow: umbraCard(),
    ),
    child: child,
  );
}

/// Raportările de rezolvat: roșu dacă există restante, verde dacă nu e
/// nimic de făcut. Deschide fila Raportări.
class _CardRaportari extends StatelessWidget {
  final StatisticiAdmin s;
  final VoidCallback? onTap;
  const _CardRaportari(this.s, {this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final nerezolvate = s.raportariNerezolvate ?? 0;
    final restante = s.raportariRestante ?? 0;
    final culoare = restante > 0
        ? cRisc
        : nerezolvate > 0
        ? cAccentCald
        : cVerde;
    return CardCuDunga(
      key: const Key('card_raportari'),
      culoare: culoare,
      evidentiat: restante > 0,
      onTap: onTap,
      child: Row(
        children: [
          IconitaPatrat(
            nerezolvate == 0 ? Icons.verified_outlined : Icons.flag_rounded,
            culoare: culoare == cAccentCald ? cAtentie : culoare,
            fundal: culoare.withAlpha(36),
            latura: 46,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.adminPanouRaportariTitlu,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                if (nerezolvate == 0)
                  Text(
                    t.adminPanouRaportariOk,
                    style: TextStyle(color: cTextFin, fontSize: 13),
                  )
                else
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        cuMii(nerezolvate),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (restante > 0)
                        Pill(
                          t.adminPanouRaportariRestante(restante),
                          bg: cRiscFundal,
                          fg: cRisc,
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Tooltip(
            message: t.adminPanouDeschideRaportari,
            child: Icon(Icons.chevron_right_rounded, color: cTextFin),
          ),
        ],
      ),
    );
  }
}

/// Noutățile săptămânii: un card auriu cu două cifre mari („+12”).
class _Saptamana extends StatelessWidget {
  final StatisticiAdmin s;
  const _Saptamana(this.s);

  // Iconița și cifra pe un rând, eticheta dedesubt, pe toată lățimea
  // jumătății (în rusă etichetele sunt lungi).
  Widget _cifra(IconData icon, int? valoare, String eticheta, Key cheie) =>
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(120),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: cPeAuriu),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      valoare == null ? '–' : '+${cuMii(valoare)}',
                      key: cheie,
                      style: TextStyle(
                        color: cPeAuriu,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              eticheta,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cPeAuriu.withAlpha(190),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      key: const Key('panou_saptamana'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        gradient: gradientAccentCald,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: cAuriuInchis.withAlpha(70),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.trending_up_rounded, size: 18, color: cPeAuriu),
              const SizedBox(width: 6),
              Text(
                t.adminUltimele7Zile.toUpperCase(),
                style: TextStyle(
                  color: cPeAuriu,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _cifra(
                Icons.fiber_new_rounded,
                s.probleme7Zile,
                t.adminStatNoi7Zile,
                const Key('panou_noi_7_zile'),
              ),
              const SizedBox(width: 10),
              _cifra(
                Icons.person_add_alt_1_rounded,
                s.utilizatori7Zile,
                t.adminStatUtilizatoriNoi,
                const Key('panou_utilizatori_noi'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Problemele după stare: o bară împărțită în culori și legenda ei.
class _CardProbleme extends StatelessWidget {
  final StatisticiAdmin s;
  const _CardProbleme(this.s);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final parti = [
      (
        cPrimar,
        Icons.public_rounded,
        t.adminStatPublicate,
        s.problemePublicate,
      ),
      (
        cVerde,
        Icons.task_alt_rounded,
        t.adminStatRezolvate,
        s.problemeRezolvate,
      ),
      (
        cAtentie,
        Icons.visibility_off_outlined,
        t.adminStatAscunseEliminate,
        s.problemeAscunseEliminate,
      ),
      (
        cTextFin,
        Icons.delete_sweep_outlined,
        t.adminStatSterseAutor,
        s.problemeSterseAutor,
      ),
    ];
    final suma = parti.fold<int>(0, (a, p) => a + (p.$4 ?? 0));
    return _Card(
      child: Column(
        key: const Key('panou_probleme_stari'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconitaPatrat(Icons.assignment_outlined, latura: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t.adminStatProbleme,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                _nr(s.problemeTotal),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Bara împărțită: fiecare stare cât ocupă din total.
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: suma == 0
                  ? Container(color: cContur.withAlpha(120))
                  : Row(
                      children: [
                        for (final (culoare, _, _, n) in parti)
                          if ((n ?? 0) > 0)
                            Expanded(
                              flex: n!,
                              child: Container(
                                margin: const EdgeInsets.only(right: 2),
                                color: culoare,
                              ),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) => Wrap(
              runSpacing: 10,
              children: [
                for (final (culoare, icon, eticheta, n) in parti)
                  SizedBox(
                    width: c.maxWidth / 2,
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: culoare.withAlpha(30),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, size: 14, color: culoare),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _nr(n),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  height: 1.1,
                                ),
                              ),
                              Text(
                                eticheta,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: cTextFin,
                                  fontSize: 11.5,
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
          ),
        ],
      ),
    );
  }
}

/// Soluții, comentarii, evaluări: trei plăci colorate, una lângă alta.
class _Interactiuni extends StatelessWidget {
  final StatisticiAdmin s;
  const _Interactiuni(this.s);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final placi = [
      (Icons.lightbulb_rounded, cAuriuInchis, t.adminStatSolutii, s.solutii),
      (
        Icons.chat_bubble_rounded,
        cPortocaliu,
        t.adminStatComentarii,
        s.comentarii,
      ),
      (Icons.star_rounded, cVerde, t.adminStatEvaluari, s.evaluari),
    ];
    return Row(
      key: const Key('panou_interactiuni'),
      children: [
        for (final (i, (icon, culoare, eticheta, n)) in placi.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
              decoration: BoxDecoration(
                color: cSuprafata,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: culoare.withAlpha(60)),
                boxShadow: umbraCard(0.6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [culoare.withAlpha(60), culoare.withAlpha(25)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 18, color: culoare),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _nr(n),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    eticheta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cTextFin, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Bare orizontale, de la categoria cu cele mai multe probleme.
class _BareCategorii extends StatelessWidget {
  final List<CategorieStatistica> categorii;
  const _BareCategorii(this.categorii);

  @override
  Widget build(BuildContext context) {
    if (categorii.isEmpty) {
      return Text(
        context.t.adminPanouIndisponibil,
        style: TextStyle(color: cTextFin),
      );
    }
    final maxim = categorii.fold<int>(1, (m, c) => c.numar > m ? c.numar : m);
    final ru = limbaCurenta == Limba.ru;
    return Column(
      children: [
        for (final c in categorii)
          Padding(
            key: ValueKey('panou-categorie-${c.cod ?? c.id}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  iconitaCategorie(c.cod ?? 'cat_${c.id}'),
                  size: 18,
                  color: c.activa ? cPrimar : cTextFin,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ru && (c.denumireRu?.isNotEmpty ?? false)
                                  ? c.denumireRu!
                                  : c.denumire,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: c.activa ? cText : cTextFin,
                              ),
                            ),
                          ),
                          if (!c.activa) ...[
                            const SizedBox(width: 6),
                            Pill(
                              context.t.adminCategorieAscunsaEticheta,
                              bg: cAtentieFundal,
                              fg: cAtentie,
                            ),
                          ],
                          const SizedBox(width: 8),
                          Text(
                            cuMii(c.numar),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: c.numar / maxim,
                          minHeight: 7,
                          color: c.activa ? cPrimar : cTextFin,
                          backgroundColor: cContur.withAlpha(120),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Caracterele trimise către DeepL din limita globală.
class _Traduceri extends StatelessWidget {
  final TraduceriStatistica? traduceri;
  const _Traduceri(this.traduceri);

  @override
  Widget build(BuildContext context) {
    final tr = traduceri;
    if (tr == null) {
      return Row(
        key: const Key('traduceri_indisponibil'),
        children: [
          Icon(Icons.translate_rounded, color: cTextFin),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t.adminPanouIndisponibil,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  context.t.adminPanouTraduceriLipsa,
                  style: TextStyle(color: cTextFin, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      );
    }
    final culoare = switch (tr.nivel) {
      NivelTraduceri.normal => cPrimar,
      NivelTraduceri.atentie => cPortocaliu,
      NivelTraduceri.risc => cRisc,
    };
    return Column(
      key: const Key('traduceri'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.translate_rounded, color: culoare),
            const SizedBox(width: 10),
            Text(
              '${tr.procent}%',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: culoare,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            key: const Key('bara_traduceri'),
            value: tr.proportie,
            minHeight: 10,
            color: culoare,
            backgroundColor: cContur.withAlpha(120),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.t.adminPanouTraduceriText(
            cuMii(tr.folosite),
            cuMii(tr.plafon),
            tr.procent,
          ),
          style: TextStyle(color: cTextFin, fontSize: 13),
        ),
      ],
    );
  }
}
