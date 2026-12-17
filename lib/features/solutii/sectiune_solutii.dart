import 'package:flutter/material.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/core/widgets/avatar.dart';
import 'package:asistenta_casnica/core/widgets/dialog_raportare.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/data/models/comentariu.dart';
import 'package:asistenta_casnica/data/models/evaluare.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/solutie.dart';
import 'package:asistenta_casnica/data/models/vot.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/features/solutii/widgets/solutii_widgets.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/widgets/text_traductibil.dart';

/// Cât durează evidențierea soluției sau comentariului dintr-o notificare.
const durataEvidentiere = Duration(seconds: 2);

/// Soluția (și, opțional, comentariul) la care duce o notificare: secțiunea
/// derulează la ea și o evidențiază scurt.
class TintaSolutie {
  final String idSolutie;
  final String? idComentariu;
  const TintaSolutie(this.idSolutie, {this.idComentariu});
}

/// Secțiunea „Soluții” din ecranul de detalii: lista soluțiilor (sortată
/// după aprecieri sau după dată), cu comentariile strânse sub fiecare,
/// propunerea unei soluții noi și acțiunile autorilor.
/// Soluții și comentarii noi se pot adăuga la problemele publicate sau
/// soluționate.
class SectiuneSolutii extends StatefulWidget {
  final Problema problema;
  final SolutiiRepository solutii;

  /// Unde se salvează raportările soluțiilor și comentariilor.
  final ProblemeRepository? probleme;

  /// Soluția cu comentariile deschise de la început (ex. la deschiderea unui
  /// comentariu raportat).
  final String? discutieDeschisa;

  /// Unde se derulează după încărcare (ex. la apăsarea unei notificări).
  /// Dacă soluția nu mai există (ștearsă sau ascunsă), nu se întâmplă nimic;
  /// dacă doar comentariul lipsește, se derulează la soluție.
  final TintaSolutie? tinta;
  const SectiuneSolutii({
    super.key,
    required this.problema,
    required this.solutii,
    this.probleme,
    this.discutieDeschisa,
    this.tinta,
  });

  @override
  State<SectiuneSolutii> createState() => SectiuneSolutiiState();
}

enum _ActiuneSolutie { modifica, sterge, raporteaza }

enum OrdineSolutii { apreciate, noi }

class SectiuneSolutiiState extends State<SectiuneSolutii> {
  SolutiiRepository get _repo => widget.solutii;
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();

  Future<void> _raporteaza(TipContinut tip, String id, String idUtilizator) =>
      raporteazaContinut(
        context,
        repo: _probleme,
        tip: tip,
        idContinut: id,
        idUtilizator: idUtilizator,
      );

  List<Solutie>? _lista; // null = se încarcă
  Map<String, List<Comentariu>> _comentarii = {};
  Map<String, RezumatEvaluari> _evaluari = {};
  Map<String, RezumatVoturi> _voturiComentarii = {};

  /// Numerele voturilor nu s-au putut citi (ex. fără internet): butoanele
  /// de vot se ascund, comentariile rămân.
  bool _voturiIndisponibile = false;

  /// Mesajul afișat când lista nu a putut fi încărcată (ex. fără internet).
  String? _eroareIncarcare;
  OrdineSolutii _ordine = OrdineSolutii.apreciate;

  // Ciorna rămâne dacă utilizatorul închide formularul fără să publice.
  final _propunere = TextEditingController();

  // O singură soluție se modifică la un moment dat.
  String? _idModificata;
  final _textModificat = TextEditingController();
  String? _eroareModificare;

  // Soluțiile cu discuția deschisă; câmpul de comentariu e unul singur,
  // la soluția [_idComentata].
  final Set<String> _deschise = {};
  String? _idComentata;
  final _comentariu = TextEditingController();
  String? _eroareComentariu;

  bool _lucreaza = false;

  // Ținta din notificare: se tratează o singură dată, după prima încărcare.
  bool _tintaTratata = false;

  /// Cheia elementului evidențiat: `solutie-ID` sau `comentariu-ID`.
  String? _evidentiat;
  final _cheieTinta = GlobalKey();

  bool get _sePotAdauga => const {
    StareProblema.publicata,
    StareProblema.rezolvata,
  }.contains(widget.problema.stare);

  // Fără dependență: se apelează și din initState. După închiderea
  // ecranului contextul nu mai e valid, deci nu mai avem utilizator.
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
    final discutie = widget.discutieDeschisa;
    if (discutie != null) _deschise.add(discutie);
    _incarca();
  }

  @override
  void dispose() {
    _propunere.dispose();
    _textModificat.dispose();
    _comentariu.dispose();
    super.dispose();
  }

  // ---- Date ----

  Future<void> _incarca() async {
    try {
      final lista = await _repo.solutiiPentru(widget.problema.id);
      final comentarii = {
        for (final s in lista) s.id: await _repo.comentariiPentru(s.id),
      };
      if (!mounted) return;
      final evaluari = await _repo.evaluariPentru(
        lista.map((s) => s.id),
        _idUtilizator,
      );
      Map<String, RezumatVoturi>? voturi;
      try {
        voturi = await _citesteVoturiComentarii(comentarii);
      } catch (e) {
        debugPrint('Voturile nu au putut fi citite: $e');
      }
      if (!mounted) return;
      setState(() {
        _lista = lista;
        _comentarii = comentarii;
        _evaluari = evaluari;
        _voturiComentarii = voturi ?? const {};
        _voturiIndisponibile = voturi == null;
        _eroareIncarcare = null;
      });
      _mergiLaTinta(lista, comentarii);
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _eroareIncarcare = mesajSolutii(e, context.t.solutiiNeincarcate),
        );
      }
    }
  }

  /// Deschide discuția (dacă e cazul), derulează la soluția sau la
  /// comentariul din [SectiuneSolutii.tinta] și îl evidențiază.
  void _mergiLaTinta(
    List<Solutie> lista,
    Map<String, List<Comentariu>> comentarii,
  ) {
    final tinta = widget.tinta;
    if (tinta == null || _tintaTratata) return;
    _tintaTratata = true;
    // Soluția ștearsă sau ascunsă nu vine din server: rămâne doar problema.
    if (!lista.any((s) => s.id == tinta.idSolutie)) return;
    final idComentariu = tinta.idComentariu;
    final cuComentariu =
        idComentariu != null &&
        (comentarii[tinta.idSolutie] ?? const []).any(
          (c) => c.id == idComentariu,
        );
    setState(() {
      if (cuComentariu) {
        _deschise.add(tinta.idSolutie);
        _evidentiat = 'comentariu-$idComentariu';
      } else {
        _evidentiat = 'solutie-${tinta.idSolutie}';
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _cheieTinta.currentContext;
      if (!mounted || ctx == null) return;
      final fara = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.2,
        duration: fara ? Duration.zero : const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  /// Învelește soluția sau comentariul cu evidențierea (activă doar pentru
  /// ținta din notificare).
  Widget _evidentiere(String cheie, BorderRadius raza, Widget child) {
    final activ = _evidentiat == cheie;
    return EvidentiereScurta(
      key: activ ? _cheieTinta : null,
      cheieFundal: ValueKey('evidentiere-$cheie'),
      activ: activ,
      raza: raza,
      child: child,
    );
  }

  // Like/dislike au rămas doar la comentarii; soluțiile au note 1–5.
  Future<Map<String, RezumatVoturi>> _citesteVoturiComentarii(
    Map<String, List<Comentariu>> comentarii,
  ) => _repo.voturiPentru(
    TipTinta.comentariu,
    comentarii.values.expand((l) => l).map((c) => c.id),
    _idUtilizator,
  );

  RezumatEvaluari _ev(Solutie s) => _evaluari[s.id] ?? RezumatEvaluari.gol;

  /// Ordinea „cele mai apreciate”: media mai mare, apoi mai multe evaluări,
  /// apoi cea mai veche (a venit prima cu ideea).
  int _comparaAprecierea(Solutie a, Solutie b) {
    final ea = _ev(a), eb = _ev(b);
    final m = eb.medie.compareTo(ea.medie);
    if (m != 0) return m;
    final n = eb.numar.compareTo(ea.numar);
    return n != 0 ? n : a.data.compareTo(b.data);
  }

  List<Solutie> _sortate(List<Solutie> lista) {
    final l = List.of(lista);
    switch (_ordine) {
      case OrdineSolutii.apreciate:
        l.sort(_comparaAprecierea);
      case OrdineSolutii.noi:
        l.sort((a, b) => b.data.compareTo(a.data));
    }
    return l;
  }

  /// Soluția cu cea mai bună medie, dacă are evaluări și nu e singura.
  String? _ceaMaiApreciata(List<Solutie> lista) {
    if (lista.length < 2) return null;
    final best = (List.of(lista)..sort(_comparaAprecierea)).first;
    return _ev(best).numar > 0 ? best.id : null;
  }

  Future<void> _evalueaza(Solutie s, int nota) async {
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null || _lucreaza) return;
    if (_ev(s).notaMea != null) {
      _mesaj(const EvaluareExistentaException().toString());
      return;
    }
    setState(() => _lucreaza = true);
    try {
      await _repo.evalueaza(
        idSolutie: s.id,
        idEvaluator: idUtilizator,
        nota: nota,
      );
      final evaluari = await _repo.evaluariPentru(
        (_lista ?? const []).map((x) => x.id),
        idUtilizator,
      );
      if (!mounted) return;
      setState(() => _evaluari = evaluari);
      _mesaj(tx.aiDatNota(nota));
    } on VotPropriuException {
      if (mounted) _mesaj(context.t.evaluarePropriu);
    } on EvaluareExistentaException catch (e) {
      // Nota există deja pe server (ex. dată de pe alt dispozitiv): o arătăm.
      if (mounted) _mesaj(e.toString());
      await _incarca();
    } catch (e) {
      if (mounted) {
        _mesaj(mesajSolutii(e, context.t.evaluareNesalvata));
      }
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  void _mesaj(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Rulează o operație pe repository și reîncarcă lista. Întoarce true dacă
  /// a reușit; erorile de validare le arată [laEroareText].
  Future<bool> _ruleaza(
    Future<void> Function() operatie, {
    required String reusit,
    void Function(String)? laEroareText,
  }) async {
    setState(() => _lucreaza = true);
    try {
      await operatie();
      await _incarca();
      if (mounted) _mesaj(reusit);
      return true;
    } on TextInvalidException catch (e) {
      laEroareText?.call(e.mesaj);
      return false;
    } catch (e) {
      if (mounted) {
        _mesaj(mesajSolutii(e, context.t.operatieEsuata));
      }
      return false;
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<bool> _confirma(String titlu, String text) async =>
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
              child: Text(context.t.butonSterge),
            ),
          ],
        ),
      ) ==
      true;

  // ---- Propunere ----

  /// Deschide formularul pentru o soluție nouă (din bara de jos sau din
  /// mesajul „Nicio soluție încă”).
  Future<void> deschidePropunere() async {
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null || !_sePotAdauga) return;
    final publicata = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cSuprafata,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => FormularPropunere(
        controller: _propunere,
        publica: (text) async {
          try {
            await _repo.adaugaSolutie(
              idProblema: widget.problema.id,
              idAutor: idUtilizator,
              text: text,
            );
            return null;
          } catch (e) {
            return mesajSolutii(e, tx.solutieNepublicata);
          }
        },
      ),
    );
    if (publicata != true || !mounted) return;
    _propunere.clear();
    // Soluția nouă trebuie să se vadă imediat, deci trecem la „cele mai noi”.
    setState(() => _ordine = OrdineSolutii.noi);
    await _incarca();
    if (mounted) _mesaj(context.t.solutiePublicata);
  }

  // ---- Acțiuni pe soluții și comentarii ----

  Future<void> _actiuneSolutie(Solutie s, _ActiuneSolutie a) async {
    switch (a) {
      case _ActiuneSolutie.modifica:
        setState(() {
          _idModificata = s.id;
          _textModificat.text = s.text;
          _eroareModificare = null;
        });
      case _ActiuneSolutie.sterge:
        if (!await _confirma(
          context.t.stergiSolutia,
          context.t.stergiSolutiaDetaliu,
        )) {
          return;
        }
        await _ruleaza(
          () => _repo.stergeSolutie(s.id),
          reusit: tx.solutieStearsa,
        );
      case _ActiuneSolutie.raporteaza:
        final idUtilizator = AuthScope.of(context).utilizator?.id;
        if (idUtilizator != null) {
          await _raporteaza(TipContinut.solutie, s.id, idUtilizator);
        }
    }
  }

  Future<void> _salveazaModificarea(Solutie s) async {
    final eroare = ValidariSolutie.solutie(_textModificat.text);
    if (eroare != null) {
      setState(() => _eroareModificare = eroare);
      return;
    }
    final ok = await _ruleaza(
      () => _repo.modificaSolutie(s.id, _textModificat.text),
      reusit: context.t.solutieModificata,
      laEroareText: (m) => setState(() => _eroareModificare = m),
    );
    if (ok && mounted) setState(() => _idModificata = null);
  }

  void _comutaDiscutia(Solutie s) => setState(() {
    if (_deschise.remove(s.id)) {
      if (_idComentata == s.id) _idComentata = null;
    } else {
      _deschise.add(s.id);
      if (_idComentata != s.id) {
        _idComentata = s.id;
        _comentariu.clear();
        _eroareComentariu = null;
      }
    }
  });

  Future<void> _trimiteComentariu(Solutie s, String idUtilizator) async {
    final eroare = ValidariSolutie.comentariu(_comentariu.text);
    if (eroare != null) {
      setState(() => _eroareComentariu = eroare);
      return;
    }
    final ok = await _ruleaza(
      () => _repo.adaugaComentariu(
        idSolutie: s.id,
        idAutor: idUtilizator,
        text: _comentariu.text,
      ),
      reusit: context.t.comentariuPublicat,
      laEroareText: (m) => setState(() => _eroareComentariu = m),
    );
    if (ok && mounted) {
      setState(() {
        _comentariu.clear();
        _eroareComentariu = null;
      });
    }
  }

  Future<void> _stergeComentariu(Comentariu c) async {
    if (!await _confirma(
      context.t.stergiComentariul,
      context.t.stergiComentariulDetaliu,
    )) {
      return;
    }
    await _ruleaza(
      () => _repo.stergeComentariu(c.id),
      reusit: tx.comentariuSters,
    );
  }

  Future<void> _voteaza(TipTinta tip, String id, bool like) async {
    final idUtilizator = _idUtilizator;
    if (idUtilizator == null || _lucreaza) return;
    setState(() => _lucreaza = true);
    try {
      final votulMeu = await _repo.voteaza(
        tip: tip,
        idTinta: id,
        idUtilizator: idUtilizator,
        like: like,
      );
      Map<String, RezumatVoturi> voturi;
      try {
        voturi = await _citesteVoturiComentarii(_comentarii);
      } catch (_) {
        // Votul s-a salvat; dacă numerele nu se pot citi din nou, le
        // actualizăm aici.
        voturi = {
          ..._voturiComentarii,
          id: _dupaVot(_voturiComentarii[id] ?? RezumatVoturi.gol, votulMeu),
        };
      }
      if (!mounted) return;
      setState(() => _voturiComentarii = voturi);
    } on VotPropriuException {
      if (mounted) {
        _mesaj(context.t.votPropriuAmbele);
      }
    } catch (e) {
      if (mounted) {
        _mesaj(mesajSolutii(e, context.t.votNesalvat));
      }
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  /// Numerele după ce votul meu a devenit [votNou] (null = retras).
  static RezumatVoturi _dupaVot(RezumatVoturi r, bool? votNou) {
    int ajusteaza(int n, bool valoare) =>
        n - (r.votulMeu == valoare ? 1 : 0) + (votNou == valoare ? 1 : 0);
    return RezumatVoturi(
      likes: ajusteaza(r.likes, true),
      dislikes: ajusteaza(r.dislikes, false),
      votulMeu: votNou,
    );
  }

  Widget _butoaneVot(
    TipTinta tip,
    String id,
    String idAutor,
    String? idUtilizator, {
    bool mic = false,
  }) {
    if (_voturiIndisponibile) return const SizedBox(height: 32);
    final rezumat = _voturiComentarii[id] ?? RezumatVoturi.gol;
    // Vizitatorii neautentificați văd doar numerele.
    if (idUtilizator == null) {
      return Voturi(rezumat: rezumat, mic: mic, onLike: null, onDislike: null);
    }
    // Autorul nu-și poate vota conținutul; îi spunem de ce, nu ignorăm apăsarea.
    if (idUtilizator == idAutor) {
      void explica() => _mesaj(
        tip == TipTinta.solutie
            ? tx.votPropriuSolutie
            : tx.votPropriuComentariu,
      );
      return Voturi(
        rezumat: rezumat,
        mic: mic,
        onLike: explica,
        onDislike: explica,
      );
    }
    return Voturi(
      rezumat: rezumat,
      mic: mic,
      onLike: () => _voteaza(tip, id, true),
      onDislike: () => _voteaza(tip, id, false),
    );
  }

  // ---- Interfață ----

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final idUtilizator = auth.utilizator?.id;
    final lista = _lista;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              context.t.titluSolutii,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            if (lista != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: cPrimarFin,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${lista.length}',
                  key: const Key('numar_solutii'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        if (lista != null && lista.length > 1) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _optiuneOrdine(
                context.t.ordineApreciate,
                OrdineSolutii.apreciate,
              ),
              _optiuneOrdine(context.t.sortareNoi, OrdineSolutii.noi),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (idUtilizator != null && !_sePotAdauga) ...[
          InformatieSolutii(
            widget.problema.stare == StareProblema.inCompletare
                ? context.t.solutiiInCompletare
                : context.t.solutiiInchise,
          ),
          const SizedBox(height: 12),
        ],
        if (_eroareIncarcare case final eroare?) ...[
          InformatieSolutii(eroare),
          Align(
            child: TextButton.icon(
              key: const Key('reincarca_solutii'),
              onPressed: () {
                setState(() => _eroareIncarcare = null);
                _incarca();
              },
              style: TextButton.styleFrom(foregroundColor: cText),
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(context.t.butonReincearca),
            ),
          ),
        ] else if (lista == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(color: cText)),
          )
        else if (lista.isEmpty)
          StareGoalaSolutii(
            onPropune: idUtilizator != null && _sePotAdauga
                ? deschidePropunere
                : null,
          )
        else ...[
          for (final s in _sortate(lista))
            _solutie(
              s,
              auth,
              idUtilizator,
              ceaMaiApreciata: s.id == _ceaMaiApreciata(lista),
            ),
        ],
      ],
    );
  }

  Widget _optiuneOrdine(String text, OrdineSolutii valoare) {
    final activ = _ordine == valoare;
    return Semantics(
      button: true,
      selected: activ,
      child: GestureDetector(
        onTap: () => setState(() => _ordine = valoare),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: activ ? cPrimar : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: activ ? cPrimar : cTextFin.withAlpha(90)),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: activ ? Colors.white : cText,
              fontSize: 13,
              fontWeight: activ ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _timp(DateTime d, {bool modificata = false}) => Tooltip(
    message: dataSiOra(d),
    child: Text(
      timpRelativ(d) + (modificata ? ' · ${context.t.modificata}' : ''),
      style: const TextStyle(color: cTextFin, fontSize: 12),
    ),
  );

  Widget _solutie(
    Solutie s,
    AuthService auth,
    String? idUtilizator, {
    required bool ceaMaiApreciata,
  }) {
    final eAutor = s.idAutor == idUtilizator;
    final seModifica = _idModificata == s.id;
    final comentarii = _comentarii[s.id] ?? const [];
    final deschisa = _deschise.contains(s.id);
    final nume = s.numeAutor ?? auth.numeDupaId(s.idAutor) ?? s.idAutor;
    final autorulProblemei = s.idAutor == widget.problema.idAutor;

    return Padding(
      key: ValueKey('solutie-${s.id}'),
      padding: const EdgeInsets.only(bottom: 14),
      child: _evidentiere(
        'solutie-${s.id}',
        BorderRadius.circular(24),
        _cardSolutie(
          s,
          idUtilizator,
          comentarii,
          auth,
          eAutor: eAutor,
          seModifica: seModifica,
          deschisa: deschisa,
          nume: nume,
          autorulProblemei: autorulProblemei,
          ceaMaiApreciata: ceaMaiApreciata,
        ),
      ),
    );
  }

  Widget _cardSolutie(
    Solutie s,
    String? idUtilizator,
    List<Comentariu> comentarii,
    AuthService auth, {
    required bool eAutor,
    required bool seModifica,
    required bool deschisa,
    required String nume,
    required bool autorulProblemei,
    required bool ceaMaiApreciata,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cSuprafata.withAlpha(240),
        borderRadius: BorderRadius.circular(24),
        border: ceaMaiApreciata
            ? Border.all(color: cVerde.withAlpha(110), width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
            color: cPrimar.withAlpha(20),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 4, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarInitiale(nume: nume, email: s.idAutor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 1),
                      Text(nume, style: TextStyle(fontWeight: FontWeight.w600)),
                      _timp(s.data, modificata: s.dataModificarii != null),
                    ],
                  ),
                ),
                if (eAutor && !seModifica)
                  PopupMenuButton<_ActiuneSolutie>(
                    tooltip: context.t.actiuniSolutie,
                    enabled: !_lucreaza,
                    color: cSuprafata,
                    icon: Icon(Icons.more_horiz, color: cTextFin),
                    onSelected: (a) => _actiuneSolutie(s, a),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: _ActiuneSolutie.modifica,
                        child: Text(context.t.butonModifica),
                      ),
                      PopupMenuItem(
                        value: _ActiuneSolutie.sterge,
                        child: Text(
                          context.t.butonSterge,
                          style: TextStyle(color: cRisc),
                        ),
                      ),
                    ],
                  )
                else if (idUtilizator != null && !eAutor)
                  PopupMenuButton<_ActiuneSolutie>(
                    key: ValueKey('actiuni-solutie-${s.id}'),
                    tooltip: context.t.maiMulte,
                    color: cSuprafata,
                    icon: Icon(Icons.more_horiz, color: cTextFin),
                    onSelected: (a) => _actiuneSolutie(s, a),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: _ActiuneSolutie.raporteaza,
                        child: Text(context.t.butonRaporteaza),
                      ),
                    ],
                  )
                else
                  const SizedBox(width: 12),
              ],
            ),
          ),
          if (ceaMaiApreciata || autorulProblemei)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (ceaMaiApreciata)
                    Insigna(
                      Icons.workspace_premium_outlined,
                      context.t.ceaMaiApreciata,
                      fundal: cVerdeFundal,
                      culoare: cVerde,
                    ),
                  if (autorulProblemei)
                    Insigna(
                      Icons.person_pin_outlined,
                      context.t.autorulProblemei,
                      fundal: cPrimarFin,
                      culoare: cText,
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: seModifica
                ? _editorSolutie(s)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.text,
                        style: const TextStyle(fontSize: 15, height: 1.5),
                      ),
                      TraducereLaCerere(
                        key: ValueKey('traducere-solutie-${s.id}'),
                        text: s.text,
                      ),
                    ],
                  ),
          ),
          if (!seModifica) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(child: MediaEvaluari(_ev(s))),
                  if (comentarii.isNotEmpty ||
                      (idUtilizator != null && _sePotAdauga))
                    // Flexible: pe ecrane înguste sau cu text mărit, eticheta
                    // se scurtează în loc să iasă din card.
                    Flexible(
                      child: TextButton.icon(
                        onPressed: () => _comutaDiscutia(s),
                        style: TextButton.styleFrom(foregroundColor: cText),
                        icon: Icon(
                          deschisa
                              ? Icons.expand_less
                              : Icons.chat_bubble_outline,
                          size: 18,
                        ),
                        label: Text(
                          context.t.numarComentarii(comentarii.length),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Autorul nu-și evaluează soluția, deci nu vede stelele active.
            if (idUtilizator != null && !eAutor)
              NotaMea(
                nota: _ev(s).notaMea,
                onNota: _lucreaza ? null : (n) => _evalueaza(s, n),
              ),
            if (deschisa) _discutie(s, comentarii, auth, idUtilizator),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _editorSolutie(Solutie s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('modifica_solutie'),
        controller: _textModificat,
        minLines: 3,
        maxLines: 8,
        maxLength: ValidariSolutie.solutieMax,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) {
          if (_eroareModificare != null) {
            setState(
              () => _eroareModificare = ValidariSolutie.solutie(
                _textModificat.text,
              ),
            );
          }
        },
        decoration: InputDecoration(
          errorText: _eroareModificare,
          errorMaxLines: 2,
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => setState(() => _idModificata = null),
            child: Text(
              context.t.butonAnuleaza,
              style: TextStyle(color: cText),
            ),
          ),
          const SizedBox(width: 4),
          FilledButton(
            onPressed: _lucreaza ? null : () => _salveazaModificarea(s),
            style: FilledButton.styleFrom(backgroundColor: cPrimar),
            child: Text(context.t.butonSalveaza),
          ),
        ],
      ),
      const SizedBox(height: 8),
    ],
  );

  /// Comentariile unei soluții, cu o linie verticală care le leagă de ea,
  /// și câmpul pentru un comentariu nou.
  Widget _discutie(
    Solutie s,
    List<Comentariu> comentarii,
    AuthService auth,
    String? idUtilizator,
  ) => Container(
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
    padding: const EdgeInsets.only(left: 12),
    decoration: const BoxDecoration(
      border: Border(left: BorderSide(color: cPrimarFin, width: 3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in comentarii) _comentariuWidget(c, auth, idUtilizator),
        if (idUtilizator != null && _sePotAdauga && _idComentata == s.id)
          _campComentariu(s, auth, idUtilizator),
      ],
    ),
  );

  Widget _comentariuWidget(
    Comentariu c,
    AuthService auth,
    String? idUtilizator,
  ) {
    final nume = c.numeAutor ?? auth.numeDupaId(c.idAutor) ?? c.idAutor;
    return Padding(
      key: ValueKey('comentariu-${c.id}'),
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarInitiale(nume: nume, email: c.idAutor, raza: 13),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _evidentiere(
                  'comentariu-${c.id}',
                  _razaComentariu,
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    decoration: BoxDecoration(
                      color: cFundal,
                      borderRadius: _razaComentariu,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                nume,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const Text(
                              '  ·  ',
                              style: TextStyle(color: cTextFin, fontSize: 12),
                            ),
                            _timp(c.data),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          c.text,
                          style: const TextStyle(fontSize: 14, height: 1.4),
                        ),
                        TraducereLaCerere(
                          key: ValueKey('traducere-comentariu-${c.id}'),
                          text: c.text,
                          padding: const EdgeInsets.only(top: 4),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    _butoaneVot(
                      TipTinta.comentariu,
                      c.id,
                      c.idAutor,
                      idUtilizator,
                      mic: true,
                    ),
                    const Spacer(),
                    if (c.idAutor == idUtilizator)
                      IconButton(
                        tooltip: context.t.stergeComentariul,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: cTextFin,
                        ),
                        onPressed: _lucreaza
                            ? null
                            : () => _stergeComentariu(c),
                      )
                    else if (idUtilizator != null)
                      IconButton(
                        key: ValueKey('raporteaza-comentariu-${c.id}'),
                        tooltip: context.t.raporteazaComentariul,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.outlined_flag,
                          size: 18,
                          color: cTextFin,
                        ),
                        onPressed: () => _raporteaza(
                          TipContinut.comentariu,
                          c.id,
                          idUtilizator,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _razaComentariu = BorderRadius.only(
    topRight: Radius.circular(16),
    bottomLeft: Radius.circular(16),
    bottomRight: Radius.circular(16),
    topLeft: Radius.circular(4),
  );

  Widget _campComentariu(Solutie s, AuthService auth, String idUtilizator) =>
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AvatarInitiale(
                nume: auth.utilizator?.nume ?? idUtilizator,
                email: idUtilizator,
                raza: 13,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('comentariu'),
                controller: _comentariu,
                minLines: 1,
                maxLines: 4,
                maxLength: ValidariSolutie.comentariuMax,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 14),
                onChanged: (_) {
                  if (_eroareComentariu != null) {
                    setState(
                      () => _eroareComentariu = ValidariSolutie.comentariu(
                        _comentariu.text,
                      ),
                    );
                  }
                },
                decoration: InputDecoration(
                  isDense: true,
                  hintText: context.t.scrieComentariu,
                  errorText: _eroareComentariu,
                  counterText: '',
                  filled: true,
                  fillColor: cFundal,
                  contentPadding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: cPrimar, width: 1.5),
                  ),
                  suffixIcon: IconButton(
                    tooltip: context.t.trimiteComentariul,
                    icon: const Icon(
                      Icons.send_rounded,
                      color: cPrimar,
                      size: 20,
                    ),
                    onPressed: _lucreaza
                        ? null
                        : () => _trimiteComentariu(s, idUtilizator),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Un fundal colorat peste [child] care se estompează în
/// [durataEvidentiere], pornit când [activ] devine true.
class EvidentiereScurta extends StatefulWidget {
  final bool activ;
  final BorderRadius raza;
  final Widget child;

  /// Cheia stratului colorat (pentru teste).
  final Key? cheieFundal;
  const EvidentiereScurta({
    super.key,
    required this.activ,
    required this.raza,
    required this.child,
    this.cheieFundal,
  });

  @override
  State<EvidentiereScurta> createState() => _EvidentiereScurtaState();
}

class _EvidentiereScurtaState extends State<EvidentiereScurta>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: durataEvidentiere,
    value: 0,
  );

  @override
  void initState() {
    super.initState();
    if (widget.activ) _c.reverse(from: 1);
  }

  @override
  void didUpdateWidget(EvidentiereScurta vechi) {
    super.didUpdateWidget(vechi);
    if (widget.activ && !vechi.activ) _c.reverse(from: 1);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) => DecoratedBox(
      key: widget.cheieFundal,
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        color: cPrimar.withValues(
          alpha: 0.22 * Curves.easeIn.transform(_c.value),
        ),
        borderRadius: widget.raza,
      ),
      child: child,
    ),
  );
}
