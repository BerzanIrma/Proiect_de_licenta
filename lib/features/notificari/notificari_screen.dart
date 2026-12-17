import 'dart:async';

import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/models/mesaj.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/solutii/sectiune_solutii.dart';
import 'package:asistenta_casnica/data/repositories/mesaje_repository.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/notificari/mesaje_necitite.dart';
import 'package:asistenta_casnica/features/notificari/text_mesaj.dart';

/// Lista „Notificări”, deschisă din clopoțel: mesajele de sistem ale
/// utilizatorului conectat, în limba interfeței. Ca la Facebook, cele
/// necitite sunt evidențiate; apăsarea uneia o marchează citită, iar
/// „Marchează toate ca citite” le marchează pe toate. Deschiderea listei nu
/// marchează nimic. Apăsarea unei notificări legate de o problemă deschide
/// problema (dacă mai e vizibilă); la administrator, raportare_noua deschide
/// fila Raportări. Se actualizează la deschidere, la tragerea în jos și la
/// revenirea aplicației în prim-plan.
class NotificariScreen extends StatefulWidget {
  final MesajeRepository? repository;

  /// Apelat după orice schimbare a numărului de necitite (marcare,
  /// reîmprospătare), pentru insigna clopoțelului.
  final VoidCallback? laSchimbare;

  /// De unde se citește problema legată (implicit: Supabase sau local).
  final ProblemeRepository? probleme;

  /// De unde se citesc soluțiile problemei deschise (implicit: Supabase sau
  /// local).
  final SolutiiRepository? solutii;

  /// La administrator: deschide fila Raportări (lista se închide întâi).
  final VoidCallback? laRaportareNoua;
  const NotificariScreen({
    super.key,
    this.repository,
    this.laSchimbare,
    this.probleme,
    this.solutii,
    this.laRaportareNoua,
  });

  @override
  State<NotificariScreen> createState() => _NotificariScreenState();
}

class _NotificariScreenState extends State<NotificariScreen> {
  late final MesajeRepository _repo = widget.repository ?? MesajeRepository();
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final AppLifecycleListener _ciclu;

  List<Mesaj>? _mesaje;
  bool _eroare = false;
  bool _seIncarca = false;

  @override
  void initState() {
    super.initState();
    _ciclu = AppLifecycleListener(onResume: _incarca);
    WidgetsBinding.instance.addPostFrameCallback((_) => _incarca());
  }

  @override
  void dispose() {
    _ciclu.dispose();
    super.dispose();
  }

  String? get _idUtilizator => AuthScope.of(context).utilizator?.id;

  /// Insigna clopoțelului se recitește din baza de date.
  void _anuntaSchimbarea() {
    widget.laSchimbare?.call();
    if (mounted) MesajeScope.maybeOf(context)?.actualizeaza(_idUtilizator);
  }

  Future<void> _incarca() async {
    if (!mounted || _seIncarca) return;
    final id = _idUtilizator;
    if (id == null) return;
    _seIncarca = true;
    setState(() => _eroare = false);
    try {
      final lista = await _repo.mesaje(id);
      if (!mounted) return;
      setState(() => _mesaje = lista);
      _anuntaSchimbarea();
    } catch (e) {
      debugPrint('Notificările nu au putut fi încărcate: $e');
      if (mounted) setState(() => _eroare = true);
    } finally {
      _seIncarca = false;
    }
  }

  /// Marchează ca citite notificările [ids] (doar data citirii se
  /// schimbă). Lista se actualizează imediat; dacă serverul refuză,
  /// revine la starea de dinainte, cu un mesaj.
  Future<void> _marcheaza(Iterable<String> ids) async {
    final id = _idUtilizator;
    final inainte = _mesaje;
    if (id == null || inainte == null) return;
    final deMarcat = {
      for (final m in inainte)
        if (m.necitit && ids.contains(m.id)) m.id,
    };
    if (deMarcat.isEmpty) return;
    final acum = DateTime.now();
    setState(
      () => _mesaje = [
        for (final m in inainte) deMarcat.contains(m.id) ? m.citit(acum) : m,
      ],
    );
    try {
      await _repo.marcheazaCitite(id, deMarcat);
    } catch (e) {
      debugPrint('Notificările nu au putut fi marcate ca citite: $e');
      if (!mounted) return;
      setState(() => _mesaje = inainte);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t.notificariEroareMarcare)),
      );
      return;
    }
    _anuntaSchimbarea();
  }

  /// Notificarea are unde să ducă la apăsare.
  bool _areDestinatie(Mesaj m) =>
      (m.tip == TipMesaj.raportareNoua && widget.laRaportareNoua != null) ||
      m.idProblema != null;

  /// Apăsarea: marchează notificarea citită, apoi deschide ce ține de ea.
  Future<void> _apasa(Mesaj m) async {
    unawaited(_marcheaza([m.id]));
    if (m.tip == TipMesaj.raportareNoua && widget.laRaportareNoua != null) {
      Navigator.of(context).pop();
      widget.laRaportareNoua!();
      return;
    }
    final idProblema = m.idProblema;
    if (idProblema == null) return;
    final idUtilizator = _idUtilizator;
    final mesager = ScaffoldMessenger.of(context);
    final t = context.t;
    Problema? p;
    try {
      p = await _probleme.gaseste(idProblema);
    } catch (e) {
      debugPrint('Problema nu a putut fi deschisă: $e');
      mesager.showSnackBar(SnackBar(content: Text(t.notificariEroareDetaliu)));
      return;
    }
    if (!mounted) return;
    // Ca în liste: publicată sau rezolvată; autorul își vede oricum
    // problema (dacă nu a șters-o).
    final vizibila =
        p != null &&
        (_stariPublice.contains(p.stare) ||
            (p.idAutor == idUtilizator && p.stare != StareProblema.eliminata));
    if (!vizibila) {
      mesager.showSnackBar(
        SnackBar(content: Text(t.notificareProblemaIndisponibila)),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProblemDetailScreen(
          problema: p!,
          probleme: _probleme,
          solutii: widget.solutii,
          // Notificările vechi (fără soluție) deschid doar problema.
          tinta: switch (m.idSolutie) {
            final idSolutie? when m.tip.cuSolutie => TintaSolutie(
              idSolutie,
              idComentariu: m.tip.cuComentariu ? m.idComentariu : null,
            ),
            _ => null,
          },
        ),
      ),
    );
  }

  static const _stariPublice = {
    StareProblema.publicata,
    StareProblema.rezolvata,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final mesaje = _mesaje;
    final necitite = [
      for (final m in mesaje ?? const <Mesaj>[])
        if (m.necitit) m.id,
    ];
    final Widget corp;
    if (_eroare && mesaje == null) {
      corp = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          StareGoala(
            key: const Key('notificari_eroare'),
            icon: Icons.cloud_off_rounded,
            text: t.notificariEroare,
            detaliu: t.notificariEroareDetaliu,
            actiune: FilledButton.icon(
              key: const Key('notificari_reincearca'),
              onPressed: _incarca,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(t.butonReincearca),
            ),
          ),
        ],
      );
    } else if (mesaje == null) {
      corp = const Center(child: CircularProgressIndicator(color: cPrimar));
    } else if (mesaje.isEmpty) {
      corp = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          StareGoala(
            key: const Key('notificari_gol'),
            icon: Icons.notifications_none_rounded,
            text: t.notificariGol,
            detaliu: t.notificariGolDetaliu,
          ),
        ],
      );
    } else {
      corp = ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        itemCount: mesaje.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) => _Notificare(
          mesaje[i],
          onTap: mesaje[i].necitit || _areDestinatie(mesaje[i])
              ? () => _apasa(mesaje[i])
              : null,
        ),
      );
    }
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            t.notificariTitlu,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          actions: [
            if (necitite.isNotEmpty)
              TextButton(
                key: const Key('marcheaza_toate'),
                style: TextButton.styleFrom(foregroundColor: cPrimar),
                onPressed: () => _marcheaza(necitite),
                child: Text(t.notificariMarcheazaToate),
              ),
          ],
        ),
        body: RefreshIndicator(color: cText, onRefresh: _incarca, child: corp),
      ),
    );
  }
}

/// O notificare din listă: necitită = fundal colorat și punct portocaliu.
class _Notificare extends StatelessWidget {
  final Mesaj mesaj;
  final VoidCallback? onTap;
  const _Notificare(this.mesaj, {required this.onTap});

  (IconData, Color, Color) get _aspect => switch (mesaj.tip) {
    TipMesaj.continutAscuns => (
      Icons.visibility_off_outlined,
      cAtentie,
      cAtentieFundal,
    ),
    TipMesaj.continutEliminat => (
      Icons.delete_outline_rounded,
      cRisc,
      cRiscFundal,
    ),
    TipMesaj.continutRestaurat => (Icons.restore_rounded, cVerde, cVerdeFundal),
    TipMesaj.raportareRezolvataActiune || TipMesaj.raportareRezolvataPastrata =>
      (Icons.flag_outlined, cPrimar, cPrimarFin),
    TipMesaj.raportareNoua => (Icons.flag_rounded, cRisc, cRiscFundal),
    TipMesaj.solutieNoua => (
      Icons.lightbulb_outline_rounded,
      cPrimar,
      cPrimarFin,
    ),
    TipMesaj.comentariuNou || TipMesaj.comentariuLaProblema => (
      Icons.chat_bubble_outline_rounded,
      cPrimar,
      cPrimarFin,
    ),
    TipMesaj.evaluareNoua => (Icons.star_rounded, cAtentie, cAtentieFundal),
    TipMesaj.likeComentariu => (
      Icons.thumb_up_alt_outlined,
      cVerde,
      cVerdeFundal,
    ),
    TipMesaj.nivelNou => (
      Icons.workspace_premium_rounded,
      cAccentCald,
      cAccentCaldDeschis,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final (titlu: titlu, text: text) = textMesaj(t, mesaj);
    final (icon, culoare, fundal) = _aspect;
    final necitit = mesaj.necitit;
    return Material(
      key: ValueKey('notificare-${mesaj.id}'),
      color: necitit ? cPrimarFin.withAlpha(150) : cSuprafata,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: fundal,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: culoare, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titlu,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: necitit ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      text,
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                    if (mesaj.motiv case final motiv?) ...[
                      const SizedBox(height: 8),
                      Container(
                        key: const Key('mesaj_motiv'),
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                        decoration: BoxDecoration(
                          color: cFundal,
                          borderRadius: BorderRadius.circular(12),
                          border: const Border(
                            left: BorderSide(color: cAccentCald, width: 3),
                          ),
                        ),
                        child: Text(
                          t.mesajMotiv(motiv),
                          style: const TextStyle(fontSize: 13.5, height: 1.35),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      timpRelativ(mesaj.creatLa),
                      style: TextStyle(
                        color: necitit ? cPrimar : cTextFin,
                        fontSize: 12,
                        fontWeight: necitit ? FontWeight.w600 : null,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 18,
                child: necitit
                    ? Padding(
                        padding: const EdgeInsets.only(top: 16, left: 6),
                        child: Container(
                          key: const Key('punct_necitit'),
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: cPortocaliu,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
