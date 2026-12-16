import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/etichete.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/utils/risc.dart';
import 'package:asistenta_casnica/core/widgets/avatar.dart';
import 'package:asistenta_casnica/core/widgets/banner_risc.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/models/comentariu.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/models/solutie.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/features/probleme/widgets/detalii_widgets.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/widgets/text_traductibil.dart';

/// Conținutul unei probleme pentru administrator, doar pentru citire: tot ce
/// conține (inclusiv soluții și comentarii șterse), fără acțiunile
/// utilizatorului (evaluări, soluții noi, comentarii, salvare).
///
/// Cu [raportare] nerezolvată, jos apar motivul și butoanele Păstrează /
/// Ascunde / Elimină. Fără [raportare] (deschis din „Conținut”), o problemă
/// ascunsă, eliminată sau ștearsă se poate restaura. Se închide cu true dacă
/// s-a luat o decizie.
class ContinutAdminScreen extends StatefulWidget {
  final AdministrareRepository repo;
  final TipContinut tip;
  final String idContinut;
  final Raportare? raportare;

  const ContinutAdminScreen({
    super.key,
    required this.repo,
    required this.tip,
    required this.idContinut,
    this.raportare,
  });

  factory ContinutAdminScreen.pentruRaportare(
    AdministrareRepository repo,
    Raportare r,
  ) => ContinutAdminScreen(
    repo: repo,
    tip: r.tip,
    idContinut: r.idContinut,
    raportare: r,
  );

  @override
  State<ContinutAdminScreen> createState() => _ContinutAdminScreenState();
}

class _ContinutAdminScreenState extends State<ContinutAdminScreen> {
  ContinutAdmin? _continut;
  String? _eroare;
  List<String> _fotografii = const [];
  final _motiv = TextEditingController();
  String? _eroareMotiv;
  bool _lucreaza = false;

  Raportare? get _raportare => widget.raportare;
  bool get _deDecis => _raportare?.stare == StareRaportare.inAsteptare;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void dispose() {
    _motiv.dispose();
    super.dispose();
  }

  Future<void> _incarca() async {
    try {
      final c = await widget.repo.continutPentru(widget.tip, widget.idContinut);
      final surse = [
        for (final f in c.problema.problema.fotografii)
          await widget.repo.sursaFotografie(f),
      ];
      if (!mounted) return;
      setState(() {
        _continut = c;
        _fotografii = surse;
        _eroare = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _eroare = mesajAdministrare(e, context.t.adminContinutNeincarcat),
        );
      }
    }
  }

  void _mesaj(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  bool _motivBun() {
    final eroare = MotivDecizie.valideaza(_motiv.text);
    setState(() => _eroareMotiv = eroare);
    return eroare == null;
  }

  Future<bool> _confirma(String titlu, String text, String buton) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: cSuprafata,
          title: Text(titlu),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                context.t.butonAnuleaza,
                style: TextStyle(color: cText),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: cRisc),
              child: Text(buton),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _ruleaza(Future<void> Function() actiune, String reusit) async {
    setState(() => _lucreaza = true);
    try {
      await actiune();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(reusit)));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        _mesaj(mesajAdministrare(e, context.t.adminDecizieNesalvata));
      }
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _decide(DecizieModerare decizie) async {
    final r = _raportare;
    if (r == null || !_motivBun()) return;
    if (decizie == DecizieModerare.eliminata &&
        !await _confirma(
          context.t.adminEliminiIntrebare,
          context.t.adminEliminiDetaliu,
          context.t.adminElimina,
        )) {
      return;
    }
    await _ruleaza(
      () => widget.repo.modereaza(r.id, decizie, _motiv.text),
      switch (decizie) {
        DecizieModerare.pastrata => tx.adminContinutPastrat,
        DecizieModerare.ascunsa => tx.adminContinutAscuns,
        DecizieModerare.eliminata => tx.adminContinutEliminat,
      },
    );
  }

  Future<void> _restaureaza() async {
    final c = _continut;
    if (c == null || !_motivBun()) return;
    await _ruleaza(
      () => widget.repo.restaureaza(c.problema.problema.id, _motiv.text),
      context.t.adminProblemaRestaurata,
    );
  }

  bool _evidentiat(TipContinut tip, String id) =>
      _raportare != null && widget.tip == tip && widget.idContinut == id;

  @override
  Widget build(BuildContext context) {
    final c = _continut;
    final restaurare =
        _raportare == null && (c?.problema.sePoateRestaura ?? false);
    final r0 = _raportare;
    final (_, tipIcon) = denumireTip(widget.tip);
    final antet = AntetAdmin(
      inapoi: true,
      titlu: r0 == null
          ? context.t.tipProblema
          : context.t.adminContinutRaportat,
      subtitlu: r0 == null
          ? context.t.adminDoarCitireToate
          : switch (widget.tip) {
              TipContinut.problema => context.t.adminDoarCitireProblema,
              TipContinut.solutie => context.t.adminDoarCitireSolutie,
              TipContinut.comentariu => context.t.adminDoarCitireComentariu,
            },
      icon: r0 == null ? Icons.article_outlined : tipIcon,
    );
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            antet,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: _eroare != null
                  ? StareGoala(
                      icon: Icons.cloud_off_outlined,
                      text: _eroare!,
                      actiune: TextButton(
                        onPressed: () {
                          setState(() => _eroare = null);
                          _incarca();
                        },
                        child: Text(
                          context.t.butonReincearca,
                          style: TextStyle(color: cText),
                        ),
                      ),
                    )
                  : c == null
                  ? const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(
                        child: CircularProgressIndicator(color: cText),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (r0 != null) ...[
                          _CardRaportare(r0),
                          SizedBox(height: 18),
                        ],
                        _StareAdmin(c.problema),
                        SizedBox(height: 10),
                        _Evidentiere(
                          activ: _evidentiat(
                            TipContinut.problema,
                            c.problema.problema.id,
                          ),
                          child: CardDetaliiProblema(
                            problema: c.problema.problema,
                            autor:
                                c.problema.problema.numeAutor ??
                                c.problema.problema.idAutor,
                          ),
                        ),
                        if (areRisc(
                          c.problema.problema.titlu,
                          c.problema.problema.descriere,
                        )) ...[
                          SizedBox(height: 14),
                          BannerRisc(),
                        ],
                        if (_fotografii.isNotEmpty) ...[
                          SizedBox(height: 22),
                          TitluAdmin(
                            context.t.titluFotografii,
                            numar: _fotografii.length,
                          ),
                          _Fotografii(_fotografii),
                        ],
                        SizedBox(height: 22),
                        TitluAdmin(
                          context.t.titluSolutii,
                          numar: c.solutii.length,
                        ),
                        if (c.solutii.isEmpty)
                          Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Text(
                              context.t.adminNiciSolutie,
                              style: TextStyle(color: cTextFin),
                            ),
                          ),
                        for (final sc in c.solutii)
                          _SolutieAdmin(
                            sc,
                            evidentiata: _evidentiat(
                              TipContinut.solutie,
                              sc.solutie.id,
                            ),
                            comentariuEvidentiat:
                                widget.tip == TipContinut.comentariu &&
                                    r0 != null
                                ? widget.idContinut
                                : null,
                          ),
                      ],
                    ),
            ),
          ],
        ),
        bottomNavigationBar: c == null || !(_deDecis || restaurare)
            ? null
            : _PanouDecizie(
                motiv: _motiv,
                eroareMotiv: _eroareMotiv,
                lucreaza: _lucreaza,
                onMotivSchimbat: () {
                  if (_eroareMotiv != null) _motivBun();
                },
                motiveRapide: restaurare
                    ? [
                        context.t.adminMotivRaportareGresita,
                        context.t.adminMotivCorectat,
                        context.t.adminMotivAscunsGresit,
                      ]
                    : [
                        context.t.adminMotivInRegula,
                        context.t.adminMotivSpam,
                        context.t.adminMotivOfensator,
                        context.t.adminMotivPericulos,
                        context.t.adminMotivInselator,
                      ],
                butoane: restaurare
                    ? [
                        _ButonDecizie(
                          key: const Key('restaureaza'),
                          text: context.t.adminRestaureaza,
                          icon: Icons.restore_rounded,
                          culoare: cVerde,
                          plin: true,
                          onTap: _lucreaza ? null : _restaureaza,
                        ),
                      ]
                    : [
                        _ButonDecizie(
                          key: const Key('pastreaza'),
                          text: context.t.adminPastreaza,
                          icon: Icons.check_circle_outline,
                          culoare: cVerde,
                          onTap: _lucreaza
                              ? null
                              : () => _decide(DecizieModerare.pastrata),
                        ),
                        _ButonDecizie(
                          key: const Key('ascunde'),
                          text: context.t.adminAscunde,
                          icon: Icons.visibility_off_outlined,
                          culoare: cAtentie,
                          onTap: _lucreaza
                              ? null
                              : () => _decide(DecizieModerare.ascunsa),
                        ),
                        _ButonDecizie(
                          key: const Key('elimina'),
                          text: context.t.adminElimina,
                          icon: Icons.delete_outline_rounded,
                          culoare: cRisc,
                          plin: true,
                          onTap: _lucreaza
                              ? null
                              : () => _decide(DecizieModerare.eliminata),
                        ),
                      ],
              ),
      ),
    );
  }
}

(String, IconData) denumireTip(TipContinut t) => switch (t) {
  TipContinut.problema => (tx.tipProblema, Icons.report_outlined),
  TipContinut.solutie => (tx.tipSolutie, Icons.lightbulb_outline),
  TipContinut.comentariu => (tx.tipComentariu, Icons.chat_bubble_outline),
};

/// Rezumatul raportării, deasupra conținutului.
class _CardRaportare extends StatelessWidget {
  final Raportare r;
  const _CardRaportare(this.r);

  @override
  Widget build(BuildContext context) {
    final restanta = r.restanta(DateTime.now());
    final culoare = restanta
        ? cRisc
        : r.stare.rezolvata
        ? cVerde
        : cAccentCald;
    return Container(
      decoration: BoxDecoration(
        color: cSuprafata,
        borderRadius: BorderRadius.circular(22),
        boxShadow: umbraCard(),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            color: culoare.withAlpha(36),
            child: Row(
              children: [
                Icon(Icons.flag_rounded, size: 18, color: culoare),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.motiv.denumire,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: restanta ? cRisc : cText,
                    ),
                  ),
                ),
                if (restanta)
                  Pill(
                    context.t.adminRestantaEticheta,
                    bg: cRiscFundal,
                    fg: cRisc,
                  )
                else
                  Pill(
                    r.stare.denumire,
                    bg: cSuprafata,
                    fg: r.stare.rezolvata ? cVerde : cAtentie,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.format_quote_rounded,
                      size: 22,
                      color: cAccentCald,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        r.text ?? context.t.faraDetalii,
                        style: TextStyle(
                          height: 1.45,
                          color: r.text == null ? cTextFin : cText,
                          fontStyle: r.text == null ? FontStyle.italic : null,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: cTextFin,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        context.t.raportataLa(
                          timpRelativ(r.data),
                          dataSiOra(r.data),
                        ),
                        style: const TextStyle(color: cTextFin, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                if (r.stare.rezolvata) ...[
                  const Divider(height: 22, color: cContur),
                  Row(
                    children: [
                      const Icon(Icons.gavel_rounded, size: 16, color: cVerde),
                      const SizedBox(width: 6),
                      Text(
                        context.t.decizieEticheta(
                          r.decizie?.denumire ?? r.stare.denumire,
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  if (r.motivDecizie != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      r.motivDecizie!,
                      style: const TextStyle(color: cTextFin, height: 1.4),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Starea reală a problemei, cum o vede doar administratorul.
class _StareAdmin extends StatelessWidget {
  final ProblemaAdmin p;
  const _StareAdmin(this.p);

  @override
  Widget build(BuildContext context) {
    final (text, fundal, culoare) = etichetaStare(p.stare);
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        Pill(text, bg: fundal, fg: culoare),
        if (p.stearsaDeAutor)
          Pill(context.t.adminStearsaDeAutor, bg: cRiscFundal, fg: cRisc),
      ],
    );
  }
}

/// Chenar roșu și eticheta „Raportat” în jurul conținutului raportat.
class _Evidentiere extends StatelessWidget {
  final bool activ;
  final Widget child;
  const _Evidentiere({required this.activ, required this.child});

  @override
  Widget build(BuildContext context) => !activ
      ? child
      : Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: const Key('evidentiat'),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                border: Border.all(color: cRisc, width: 2),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: cRisc.withAlpha(40),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: child,
            ),
            const Positioned(top: -10, right: 18, child: _EtichetaRaportat()),
          ],
        );
}

class _EtichetaRaportat extends StatelessWidget {
  const _EtichetaRaportat();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: cRisc,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.flag_rounded, size: 12, color: Colors.white),
        SizedBox(width: 4),
        Text(
          context.t.adminRaportat,
          style: TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ],
    ),
  );
}

class _Fotografii extends StatelessWidget {
  final List<String> surse;
  const _Fotografii(this.surse);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 104,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: surse.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, i) => GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => GalerieFotografii(fisiere: surse, initiala: i),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: ImagineProblema(surse[i], latura: 104, cacheWidth: 312),
        ),
      ),
    ),
  );
}

/// O soluție cu comentariile ei, doar text; cele șterse sunt marcate.
class _SolutieAdmin extends StatelessWidget {
  final SolutieCuComentarii sc;
  final bool evidentiata;
  final String? comentariuEvidentiat;
  const _SolutieAdmin(
    this.sc, {
    required this.evidentiata,
    required this.comentariuEvidentiat,
  });

  @override
  Widget build(BuildContext context) {
    final Solutie s = sc.solutie;
    final card = Container(
      key: ValueKey('solutie-admin-${s.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.stearsa ? cSuprafata.withAlpha(170) : cSuprafata,
        borderRadius: BorderRadius.circular(20),
        border: evidentiata ? Border.all(color: cRisc, width: 2) : null,
        boxShadow: umbraCard(evidentiata ? 1.4 : 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Autor(
            nume: s.numeAutor ?? s.idAutor,
            id: s.idAutor,
            data: s.data,
            sters: s.stearsa,
          ),
          const SizedBox(height: 8),
          Text(s.text, style: const TextStyle(height: 1.45)),
          TraducereLaCerere(
            key: ValueKey('traducere-solutie-${s.id}'),
            text: s.text,
          ),
          if (sc.comentarii.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.chat_bubble_outline,
                  size: 14,
                  color: cTextFin,
                ),
                const SizedBox(width: 5),
                Text(
                  context.t.numarComentarii(sc.comentarii.length),
                  style: const TextStyle(color: cTextFin, fontSize: 12),
                ),
              ],
            ),
          ],
          for (final c in sc.comentarii)
            _ComentariuAdmin(c, evidentiat: c.id == comentariuEvidentiat),
        ],
      ),
    );
    if (!evidentiata) return card;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        const Positioned(top: -9, right: 16, child: _EtichetaRaportat()),
      ],
    );
  }
}

class _ComentariuAdmin extends StatelessWidget {
  final Comentariu c;
  final bool evidentiat;
  const _ComentariuAdmin(this.c, {required this.evidentiat});

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('comentariu-admin-${c.id}'),
    margin: const EdgeInsets.only(top: 8, left: 12),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: evidentiat ? cRiscFundal.withAlpha(120) : cFundal,
      borderRadius: BorderRadius.circular(14),
      border: evidentiat
          ? Border.all(color: cRisc, width: 2)
          : const Border(left: BorderSide(color: cContur, width: 3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Autor(
          nume: c.numeAutor ?? c.idAutor,
          id: c.idAutor,
          data: c.data,
          sters: c.sters,
          mic: true,
        ),
        const SizedBox(height: 4),
        Text(c.text, style: const TextStyle(fontSize: 14)),
        TraducereLaCerere(
          key: ValueKey('traducere-comentariu-${c.id}'),
          text: c.text,
          padding: const EdgeInsets.only(top: 4),
        ),
        if (evidentiat) ...[
          const SizedBox(height: 6),
          const _EtichetaRaportat(),
        ],
      ],
    ),
  );
}

class _Autor extends StatelessWidget {
  final String nume;
  final String id;
  final DateTime data;
  final bool sters;
  final bool mic;
  const _Autor({
    required this.nume,
    required this.id,
    required this.data,
    required this.sters,
    this.mic = false,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AvatarInitiale(nume: nume, email: id, raza: mic ? 12 : 16),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          '$nume · ${timpRelativ(data)}',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: mic ? 12.5 : 14,
          ),
        ),
      ),
      if (sters) Pill(context.t.adminSters, bg: cRiscFundal, fg: cRisc),
    ],
  );
}

/// Panoul de jos: motivul deciziei (scris sau ales rapid) și butoanele.
class _PanouDecizie extends StatelessWidget {
  final TextEditingController motiv;
  final String? eroareMotiv;
  final bool lucreaza;
  final VoidCallback onMotivSchimbat;
  final List<String> motiveRapide;
  final List<Widget> butoane;
  const _PanouDecizie({
    required this.motiv,
    required this.eroareMotiv,
    required this.lucreaza,
    required this.onMotivSchimbat,
    required this.motiveRapide,
    required this.butoane,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: cSuprafata,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      boxShadow: [
        BoxShadow(
          color: cPrimarInchis.withAlpha(40),
          blurRadius: 24,
          offset: const Offset(0, -6),
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          12 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cContur,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.gavel_rounded, size: 18, color: cPrimar),
                SizedBox(width: 8),
                Text(
                  context.t.adminDeciziaTa,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final m in motiveRapide)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(m),
                        labelStyle: const TextStyle(
                          fontSize: 12.5,
                          color: cText,
                          fontWeight: FontWeight.w600,
                        ),
                        backgroundColor: cPrimarFin.withAlpha(120),
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        visualDensity: VisualDensity.compact,
                        onPressed: lucreaza
                            ? null
                            : () {
                                motiv.text = m;
                                motiv.selection = TextSelection.collapsed(
                                  offset: m.length,
                                );
                                onMotivSchimbat();
                              },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('motiv_decizie'),
              controller: motiv,
              enabled: !lucreaza,
              maxLength: MotivDecizie.maxim,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => onMotivSchimbat(),
              decoration: InputDecoration(
                hintText: context.t.adminMotivDeciziei,
                prefixIcon: const Icon(Icons.edit_note_rounded),
                errorText: eroareMotiv,
                counterText: '',
                fillColor: cFundal,
              ),
            ),
            const SizedBox(height: 12),
            if (lucreaza)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  color: cPrimar,
                  backgroundColor: cContur,
                ),
              ),
            Row(
              children: [
                for (final (i, b) in butoane.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: b),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Buton de decizie: iconiță deasupra textului, colorat după efect.
class _ButonDecizie extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color culoare;
  final bool plin;
  final VoidCallback? onTap;
  const _ButonDecizie({
    super.key,
    required this.text,
    required this.icon,
    required this.culoare,
    required this.onTap,
    this.plin = false,
  });

  @override
  Widget build(BuildContext context) {
    final activ = onTap != null;
    final fundal = plin ? culoare : culoare.withAlpha(28);
    final text0 = plin ? Colors.white : culoare;
    return Semantics(
      button: true,
      enabled: activ,
      label: text,
      excludeSemantics: true,
      child: Opacity(
        opacity: activ ? 1 : 0.5,
        child: Material(
          color: fundal,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: text0, size: 22),
                  const SizedBox(height: 4),
                  Text(
                    text,
                    style: TextStyle(
                      color: text0,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
