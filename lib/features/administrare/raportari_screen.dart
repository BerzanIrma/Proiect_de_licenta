import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/core/widgets/animatii/intrare_cascada.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/continut_admin_screen.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Fila Raportări a administratorului: raportările de la cea mai veche
/// (cele nerezolvate întâi), cele de peste 48 de ore evidențiate. Apăsarea
/// deschide conținutul raportat, cu deciziile.
class RaportariScreen extends StatefulWidget {
  final AdministrareRepository repo;

  /// Crește când lista trebuie reîncărcată (ex. la deschiderea filei).
  final int versiune;

  /// Numărul de raportări nerezolvate, după fiecare încărcare.
  final ValueChanged<int>? onNerezolvate;

  /// Ora curentă (în teste se fixează).
  final DateTime Function() acum;

  const RaportariScreen({
    super.key,
    required this.repo,
    this.versiune = 0,
    this.onNerezolvate,
    this.acum = DateTime.now,
  });

  @override
  State<RaportariScreen> createState() => _RaportariScreenState();
}

class _RaportariScreenState extends State<RaportariScreen> {
  List<Raportare>? _lista; // null = se încarcă
  String? _eroare;
  bool _rezolvate = false; // fila „Rezolvate”

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(RaportariScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) _incarca();
  }

  Future<void> _incarca() async {
    try {
      final lista = await widget.repo.raportari();
      if (!mounted) return;
      setState(() {
        _lista = lista;
        _eroare = null;
      });
      widget.onNerezolvate?.call(lista.where((r) => !r.stare.rezolvata).length);
    } catch (e) {
      if (mounted) {
        setState(
          () => _eroare = mesajAdministrare(
            e,
            context.t.adminRaportariNeincarcate,
          ),
        );
      }
    }
  }

  Future<void> _deschide(Raportare r) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContinutAdminScreen.pentruRaportare(widget.repo, r),
      ),
    );
    await _incarca();
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    final acum = widget.acum();
    final deschise = lista?.where((r) => !r.stare.rezolvata) ?? const [];
    // Restantele întâi (păstrând ordinea, de la cea mai veche), apoi restul.
    final nerezolvate = [
      ...deschise.where((r) => r.restanta(acum)),
      ...deschise.where((r) => !r.restanta(acum)),
    ];
    final restante = nerezolvate.where((r) => r.restanta(acum)).length;
    final afisate = _rezolvate
        ? lista?.where((r) => r.stare.rezolvata).toList() ?? []
        : nerezolvate;

    final rezolvate = (lista?.length ?? 0) - nerezolvate.length;
    String nr(int n) => lista == null ? '–' : '$n';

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
              titlu: context.t.adminRaportari,
              subtitlu: context.t.adminRaportariSubtitlu,
              icon: Icons.flag_rounded,
              jos: Row(
                children: [
                  PlacaStatistica(
                    valoare: nr(nerezolvate.length),
                    eticheta: context.t.adminDeRezolvat,
                    icon: Icons.inbox_rounded,
                    cheieValoare: const Key('numar_nerezolvate'),
                  ),
                  const SizedBox(width: 10),
                  PlacaStatistica(
                    valoare: nr(restante),
                    eticheta: context.t.adminPeste48,
                    icon: Icons.timer_outlined,
                    accent: restante > 0
                        ? const Color(0xFFFF9C7A)
                        : cAccentCaldDeschis,
                  ),
                  const SizedBox(width: 10),
                  PlacaStatistica(
                    valoare: nr(rezolvate),
                    eticheta: context.t.adminRezolvate,
                    icon: Icons.task_alt_rounded,
                    accent: const Color(0xFFA9D99F),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_eroare case final eroare?)
                    StareEroareAdmin(
                      mesaj: eroare,
                      onReincearca: () {
                        setState(() => _eroare = null);
                        _incarca();
                      },
                    )
                  else if (lista == null)
                    const ScheletLista(key: Key('schelet_raportari'))
                  else ...[
                    Comutator<bool>(
                      ales: _rezolvate,
                      onAles: (v) => setState(() => _rezolvate = v),
                      optiuni: [
                        (
                          false,
                          '${context.t.adminDeRezolvat} · ${nerezolvate.length}',
                        ),
                        (true, '${context.t.adminRezolvate} · $rezolvate'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (!_rezolvate && restante > 0)
                      BandaAlerta(
                        context.t.adminRestante(restante),
                        key: const Key('numar_restante'),
                      ),
                    if (afisate.isEmpty)
                      StareGoala(
                        icon: _rezolvate
                            ? Icons.history_rounded
                            : Icons.verified_outlined,
                        text: _rezolvate
                            ? context.t.adminNiciRezolvata
                            : context.t.adminNiciDeRezolvat,
                        detaliu: _rezolvate
                            ? null
                            : context.t.adminTotulInOrdine,
                      )
                    else
                      for (final (i, r) in afisate.indexed) ...[
                        // Nerezolvatele, pe grupe: întâi cele restante
                        // (cele mai vechi), apoi restul.
                        if (!_rezolvate && restante > 0)
                          if (i == 0)
                            TitluAdmin(
                              context.t.adminRestanteGrup,
                              key: const Key('grup_restante'),
                              numar: restante,
                            )
                          else if (i == restante)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: TitluAdmin(
                                context.t.adminDeRezolvatGrup,
                                key: const Key('grup_de_rezolvat'),
                                numar: afisate.length - restante,
                              ),
                            ),
                        IntrareCascada(
                          index: i,
                          child: CardRaportare(
                            key: ValueKey('raportare-${r.id}'),
                            raportare: r,
                            restanta: r.restanta(acum),
                            onTap: () => _deschide(r),
                          ),
                        ),
                      ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Culoarea unei raportări: roșu = restantă, auriu = de rezolvat, apoi
/// după decizie.
Color culoareRaportare(Raportare r, {bool restanta = false}) {
  if (restanta) return cRisc;
  return switch (r.decizie) {
    null when !r.stare.rezolvata => cAccentCald,
    DecizieModerare.pastrata => cVerde,
    DecizieModerare.ascunsa => cAtentie,
    DecizieModerare.eliminata => cRisc,
    null => cTextFin,
  };
}

/// O raportare în listă; [restanta] (nerezolvată de peste 48 h) are
/// chenar roșu și eticheta „> 48 h”.
class CardRaportare extends StatelessWidget {
  final Raportare raportare;
  final bool restanta;
  final VoidCallback onTap;
  const CardRaportare({
    super.key,
    required this.raportare,
    required this.restanta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = raportare;
    final (tip, icon) = denumireTip(r.tip);
    final culoare = culoareRaportare(r, restanta: restanta);
    final card = CardCuDunga(
      culoare: culoare,
      evidentiat: restanta,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconitaPatrat(
                icon,
                culoare: restanta ? cRisc : cPrimar,
                fundal: restanta ? cRiscFundal : cPrimarFin,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tip,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.motiv.denumire,
                      style: TextStyle(
                        color: restanta ? cRisc : cTextFin,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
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
                  r.decizie?.denumire ?? r.stare.denumire,
                  bg: culoare.withAlpha(40),
                  fg: r.stare.rezolvata ? culoare : cAtentie,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: cFundal,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              r.text ?? context.t.faraDetalii,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: r.text == null ? cTextFin : cText,
                fontStyle: r.text == null ? FontStyle.italic : null,
              ),
            ),
          ),
          if (r.stare.rezolvata && r.motivDecizie != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.gavel_rounded, size: 15, color: culoare),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    r.motivDecizie!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: cText),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 14, color: cTextFin),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '${timpRelativ(r.data)} · ${dataSiOra(r.data)}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: cTextFin, fontSize: 12),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: cTextFin,
              ),
            ],
          ),
        ],
      ),
    );
    if (!restanta) return card;
    return KeyedSubtree(key: ValueKey('restanta-${r.id}'), child: card);
  }
}
