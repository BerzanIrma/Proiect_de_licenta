import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../avatar.dart';
import '../data/solutii_repository.dart';
import '../format_data.dart';
import '../models/comentariu.dart';
import '../models/evaluare.dart';
import '../models/problema.dart';
import '../models/solutie.dart';
import '../models/vot.dart';
import '../theme.dart';

/// Secțiunea „Soluții” din ecranul de detalii: lista soluțiilor (sortată
/// după aprecieri sau după dată), cu comentariile strânse sub fiecare,
/// propunerea unei soluții noi și acțiunile autorilor.
/// Soluții și comentarii noi se pot adăuga la problemele publicate sau
/// soluționate.
class SectiuneSolutii extends StatefulWidget {
  final Problema problema;
  final SolutiiRepository solutii;
  const SectiuneSolutii({super.key, required this.problema, required this.solutii});

  @override
  State<SectiuneSolutii> createState() => SectiuneSolutiiState();
}

enum _ActiuneSolutie { modifica, sterge }

enum OrdineSolutii { apreciate, noi }

class SectiuneSolutiiState extends State<SectiuneSolutii> {
  SolutiiRepository get _repo => widget.solutii;

  List<Solutie>? _lista; // null = se încarcă
  Map<String, List<Comentariu>> _comentarii = {};
  Map<String, RezumatEvaluari> _evaluari = {};
  Map<String, RezumatVoturi> _voturiComentarii = {};
  bool _eroareIncarcare = false;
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

  bool get _sePotAdauga => const {StareProblema.publicata, StareProblema.rezolvata}
      .contains(widget.problema.stare);

  // Fără dependență: se apelează și din initState. După închiderea
  // ecranului contextul nu mai e valid, deci nu mai avem utilizator.
  String? get _email => mounted
      ? context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.utilizator?.email
      : null;

  @override
  void initState() {
    super.initState();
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
      final evaluari = await _repo.evaluariPentru(lista.map((s) => s.id), _email);
      final voturi = await _citesteVoturiComentarii(comentarii);
      if (!mounted) return;
      setState(() {
        _lista = lista;
        _comentarii = comentarii;
        _evaluari = evaluari;
        _voturiComentarii = voturi;
        _eroareIncarcare = false;
      });
    } catch (_) {
      if (mounted) setState(() => _eroareIncarcare = true);
    }
  }

  // Like/dislike au rămas doar la comentarii; soluțiile au note 1–5.
  Future<Map<String, RezumatVoturi>> _citesteVoturiComentarii(
    Map<String, List<Comentariu>> comentarii,
  ) =>
      _repo.voturiPentru(
        TipTinta.comentariu,
        comentarii.values.expand((l) => l).map((c) => c.id),
        _email,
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
    final email = _email;
    if (email == null || _lucreaza) return;
    setState(() => _lucreaza = true);
    try {
      await _repo.evalueaza(idSolutie: s.id, idEvaluator: email, nota: nota);
      final evaluari = await _repo.evaluariPentru((_lista ?? const []).map((x) => x.id), email);
      if (!mounted) return;
      setState(() => _evaluari = evaluari);
      _mesaj('Ai dat nota $nota.');
    } on VotPropriuException {
      if (mounted) _mesaj('Nu îți poți evalua propria soluție.');
    } catch (_) {
      if (mounted) _mesaj('Evaluarea nu a putut fi salvată. Încearcă din nou.');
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
    } catch (_) {
      if (mounted) _mesaj('Operația nu a reușit. Încearcă din nou.');
      return false;
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<bool> _confirma(String titlu, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: cCream,
          title: Text(titlu),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Anulează', style: TextStyle(color: cBrown)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: cWarnFg),
              child: const Text('Șterge'),
            ),
          ],
        ),
      ) ==
      true;

  // ---- Propunere ----

  /// Deschide formularul pentru o soluție nouă (din bara de jos sau din
  /// mesajul „Nicio soluție încă”).
  Future<void> deschidePropunere() async {
    final email = _email;
    if (email == null || !_sePotAdauga) return;
    final publicata = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cCream,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _FormularPropunere(
        controller: _propunere,
        publica: (text) async {
          try {
            await _repo.adaugaSolutie(
              idProblema: widget.problema.id,
              idAutor: email,
              text: text,
            );
            return null;
          } on TextInvalidException catch (e) {
            return e.mesaj;
          }
        },
      ),
    );
    if (publicata != true || !mounted) return;
    _propunere.clear();
    // Soluția nouă trebuie să se vadă imediat, deci trecem la „cele mai noi”.
    setState(() => _ordine = OrdineSolutii.noi);
    await _incarca();
    if (mounted) _mesaj('Soluția a fost publicată.');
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
        if (!await _confirma('Ștergi soluția?', 'Soluția și comentariile ei nu vor mai apărea.')) {
          return;
        }
        await _ruleaza(() => _repo.stergeSolutie(s.id), reusit: 'Soluția a fost ștearsă.');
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
      reusit: 'Soluția a fost modificată.',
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

  Future<void> _trimiteComentariu(Solutie s, String email) async {
    final eroare = ValidariSolutie.comentariu(_comentariu.text);
    if (eroare != null) {
      setState(() => _eroareComentariu = eroare);
      return;
    }
    final ok = await _ruleaza(
      () => _repo.adaugaComentariu(idSolutie: s.id, idAutor: email, text: _comentariu.text),
      reusit: 'Comentariul a fost publicat.',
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
    if (!await _confirma('Ștergi comentariul?', 'Comentariul nu va mai apărea.')) return;
    await _ruleaza(() => _repo.stergeComentariu(c.id), reusit: 'Comentariul a fost șters.');
  }

  Future<void> _voteaza(TipTinta tip, String id, bool like) async {
    final email = _email;
    if (email == null || _lucreaza) return;
    setState(() => _lucreaza = true);
    try {
      await _repo.voteaza(tip: tip, idTinta: id, idUtilizator: email, like: like);
      final voturi = await _citesteVoturiComentarii(_comentarii);
      if (!mounted) return;
      setState(() => _voturiComentarii = voturi);
    } on VotPropriuException {
      if (mounted) _mesaj('Nu îți poți vota propria soluție sau propriul comentariu.');
    } catch (_) {
      if (mounted) _mesaj('Votul nu a putut fi salvat. Încearcă din nou.');
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Widget _butoaneVot(TipTinta tip, String id, String idAutor, String? email, {bool mic = false}) {
    final rezumat = _voturiComentarii[id] ?? RezumatVoturi.gol;
    // Vizitatorii neautentificați văd doar numerele.
    if (email == null) {
      return _Voturi(rezumat: rezumat, mic: mic, onLike: null, onDislike: null);
    }
    // Autorul nu-și poate vota conținutul; îi spunem de ce, nu ignorăm apăsarea.
    if (email == idAutor) {
      void explica() => _mesaj(tip == TipTinta.solutie
          ? 'Nu îți poți vota propria soluție.'
          : 'Nu îți poți vota propriul comentariu.');
      return _Voturi(rezumat: rezumat, mic: mic, onLike: explica, onDislike: explica);
    }
    return _Voturi(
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
    final email = auth.utilizator?.email;
    final lista = _lista;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text('Soluții', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            if (lista != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration:
                    BoxDecoration(color: cGoldSoft, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  '${lista.length}',
                  key: const Key('numar_solutii'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        if (lista != null && lista.length > 1) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _optiuneOrdine('Cele mai apreciate', OrdineSolutii.apreciate),
              _optiuneOrdine('Cele mai noi', OrdineSolutii.noi),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (email != null && !_sePotAdauga) ...[
          _Informatie(widget.problema.stare == StareProblema.inCompletare
              ? 'Problema este în completare. Soluțiile se pot propune după ce '
                  'e publicată din nou.'
              : 'Nu se pot propune soluții la această problemă.'),
          const SizedBox(height: 12),
        ],
        if (_eroareIncarcare)
          const _Informatie('Soluțiile nu au putut fi încărcate.')
        else if (lista == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(color: cBrown)),
          )
        else if (lista.isEmpty)
          _StareGoala(onPropune: email != null && _sePotAdauga ? deschidePropunere : null)
        else ...[
          for (final s in _sortate(lista))
            _solutie(s, auth, email, ceaMaiApreciata: s.id == _ceaMaiApreciata(lista)),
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
            color: activ ? cBrown : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: activ ? cBrown : cBrownSoft.withAlpha(90)),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: activ ? Colors.white : cBrown,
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
          timpRelativ(d) + (modificata ? ' · modificată' : ''),
          style: const TextStyle(color: cBrownSoft, fontSize: 12),
        ),
      );

  Widget _solutie(Solutie s, AuthService auth, String? email, {required bool ceaMaiApreciata}) {
    final eAutor = s.idAutor == email;
    final seModifica = _idModificata == s.id;
    final comentarii = _comentarii[s.id] ?? const [];
    final deschisa = _deschise.contains(s.id);
    final nume = auth.numeDupaEmail(s.idAutor) ?? s.idAutor;
    final autorulProblemei = s.idAutor == widget.problema.idAutor;

    return Container(
      key: ValueKey('solutie-${s.id}'),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: cCream.withAlpha(240),
        borderRadius: BorderRadius.circular(24),
        border: ceaMaiApreciata ? Border.all(color: cGreenFg.withAlpha(110), width: 1.5) : null,
        boxShadow: [
          BoxShadow(color: Colors.brown.withAlpha(20), blurRadius: 14, offset: const Offset(0, 4)),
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
                      const SizedBox(height: 1),
                      Text(nume, style: const TextStyle(fontWeight: FontWeight.w600)),
                      _timp(s.data, modificata: s.dataModificarii != null),
                    ],
                  ),
                ),
                if (eAutor && !seModifica)
                  PopupMenuButton<_ActiuneSolutie>(
                    tooltip: 'Acțiuni soluție',
                    enabled: !_lucreaza,
                    color: cCream,
                    icon: const Icon(Icons.more_horiz, color: cBrownSoft),
                    onSelected: (a) => _actiuneSolutie(s, a),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: _ActiuneSolutie.modifica, child: Text('Modifică')),
                      PopupMenuItem(
                        value: _ActiuneSolutie.sterge,
                        child: Text('Șterge', style: TextStyle(color: cWarnFg)),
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
                    const _Insigna(Icons.workspace_premium_outlined, 'Cea mai apreciată',
                        fundal: cGreenBg, culoare: cGreenFg),
                  if (autorulProblemei)
                    const _Insigna(Icons.person_pin_outlined, 'Autorul problemei',
                        fundal: cGoldSoft, culoare: cBrown),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: seModifica
                ? _editorSolutie(s)
                : Text(s.text, style: const TextStyle(fontSize: 15, height: 1.5)),
          ),
          if (!seModifica) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(child: _MediaEvaluari(_ev(s))),
                  if (comentarii.isNotEmpty || (email != null && _sePotAdauga))
                    // Flexible: pe ecrane înguste sau cu text mărit, eticheta
                    // se scurtează în loc să iasă din card.
                    Flexible(
                      child: TextButton.icon(
                        onPressed: () => _comutaDiscutia(s),
                        style: TextButton.styleFrom(foregroundColor: cBrown),
                        icon: Icon(
                          deschisa ? Icons.expand_less : Icons.chat_bubble_outline,
                          size: 18,
                        ),
                        label: Text(
                          switch (comentarii.length) {
                            0 => 'Comentează',
                            1 => '1 comentariu',
                            < 20 && final n => '$n comentarii',
                            final n => '$n de comentarii',
                          },
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Autorul nu-și evaluează soluția, deci nu vede stelele active.
            if (email != null && !eAutor)
              _NotaMea(
                nota: _ev(s).notaMea,
                onNota: _lucreaza ? null : (n) => _evalueaza(s, n),
              ),
            if (deschisa) _discutie(s, comentarii, auth, email),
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
                setState(() => _eroareModificare = ValidariSolutie.solutie(_textModificat.text));
              }
            },
            decoration: InputDecoration(errorText: _eroareModificare, errorMaxLines: 2),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => setState(() => _idModificata = null),
                child: const Text('Anulează', style: TextStyle(color: cBrown)),
              ),
              const SizedBox(width: 4),
              FilledButton(
                onPressed: _lucreaza ? null : () => _salveazaModificarea(s),
                style: FilledButton.styleFrom(backgroundColor: cBrown),
                child: const Text('Salvează'),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      );

  /// Comentariile unei soluții, cu o linie verticală care le leagă de ea,
  /// și câmpul pentru un comentariu nou.
  Widget _discutie(Solutie s, List<Comentariu> comentarii, AuthService auth, String? email) =>
      Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        padding: const EdgeInsets.only(left: 12),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: cGoldSoft, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in comentarii) _comentariuWidget(c, auth, email),
            if (email != null && _sePotAdauga && _idComentata == s.id)
              _campComentariu(s, auth, email),
          ],
        ),
      );

  Widget _comentariuWidget(Comentariu c, AuthService auth, String? email) {
    final nume = auth.numeDupaEmail(c.idAutor) ?? c.idAutor;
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
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(190),
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                      topLeft: Radius.circular(4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(nume,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                          ),
                          const Text('  ·  ', style: TextStyle(color: cBrownSoft, fontSize: 12)),
                          _timp(c.data),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(c.text, style: const TextStyle(fontSize: 14, height: 1.4)),
                    ],
                  ),
                ),
                Row(
                  children: [
                    _butoaneVot(TipTinta.comentariu, c.id, c.idAutor, email, mic: true),
                    const Spacer(),
                    if (c.idAutor == email)
                      IconButton(
                        tooltip: 'Șterge comentariul',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline, size: 18, color: cBrownSoft),
                        onPressed: _lucreaza ? null : () => _stergeComentariu(c),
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

  Widget _campComentariu(Solutie s, AuthService auth, String email) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AvatarInitiale(
                  nume: auth.utilizator?.nume ?? email, email: email, raza: 13),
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
                    setState(() => _eroareComentariu = ValidariSolutie.comentariu(_comentariu.text));
                  }
                },
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Scrie un comentariu…',
                  errorText: _eroareComentariu,
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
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
                    borderSide: const BorderSide(color: cGold, width: 1.5),
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Trimite comentariul',
                    icon: const Icon(Icons.send_rounded, color: cBrown, size: 20),
                    onPressed: _lucreaza ? null : () => _trimiteComentariu(s, email),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Formularul din foaia de jos pentru o soluție nouă. [publica] întoarce
/// mesajul de eroare sau null dacă a reușit; atunci foaia se închide cu true.
class _FormularPropunere extends StatefulWidget {
  final TextEditingController controller;
  final Future<String?> Function(String text) publica;
  const _FormularPropunere({required this.controller, required this.publica});

  @override
  State<_FormularPropunere> createState() => _FormularPropunereState();
}

class _FormularPropunereState extends State<_FormularPropunere> {
  String? _eroare;
  bool _sePublica = false;

  Future<void> _trimite() async {
    final eroare = ValidariSolutie.solutie(widget.controller.text);
    if (eroare != null) {
      setState(() => _eroare = eroare);
      return;
    }
    setState(() => _sePublica = true);
    String? rezultat;
    try {
      rezultat = await widget.publica(widget.controller.text);
    } catch (_) {
      rezultat = 'Soluția nu a putut fi publicată. Încearcă din nou.';
    }
    if (!mounted) return;
    if (rezultat == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _sePublica = false;
        _eroare = rezultat;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Propune o soluție',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                'Descrie pașii concret: ce să verifice, ce unelte trebuie, la ce să fie atent.',
                style: TextStyle(color: cBrownSoft, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('propune_solutie'),
                controller: widget.controller,
                autofocus: true,
                minLines: 5,
                maxLines: 10,
                maxLength: ValidariSolutie.solutieMax,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (_eroare != null) {
                    setState(() => _eroare = ValidariSolutie.solutie(widget.controller.text));
                  }
                },
                decoration: InputDecoration(
                  hintText: 'Ex.: Închide robinetul de sub chiuvetă, apoi…',
                  errorText: _eroare,
                  errorMaxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _sePublica ? null : _trimite,
                style: FilledButton.styleFrom(
                  backgroundColor: cBrown,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
                icon: _sePublica
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded),
                label: const Text('Publică soluția', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      );
}

class _StareGoala extends StatelessWidget {
  final VoidCallback? onPropune;
  const _StareGoala({required this.onPropune});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        decoration: BoxDecoration(
          color: cCream.withAlpha(170),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cGoldSoft, width: 1.5),
        ),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 28,
              backgroundColor: cGoldSoft,
              child: Icon(Icons.lightbulb_outline, color: cBrown, size: 28),
            ),
            const SizedBox(height: 14),
            const Text(
              'Nicio soluție încă. Fii primul care ajută.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (onPropune != null) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onPropune,
                style: OutlinedButton.styleFrom(
                  foregroundColor: cBrown,
                  side: const BorderSide(color: cBrown),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Propune o soluție'),
              ),
            ],
          ],
        ),
      );
}

class _Informatie extends StatelessWidget {
  final String text;
  const _Informatie(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cGoldSoft.withAlpha(150),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, size: 20, color: cBrown),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.4))),
          ],
        ),
      );
}

class _Insigna extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color fundal;
  final Color culoare;
  const _Insigna(this.icon, this.text, {required this.fundal, required this.culoare});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: culoare),
            const SizedBox(width: 4),
            Text(text,
                style: TextStyle(color: culoare, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

/// 👍 n   👎 n — butonul plin arată votul utilizatorului.
class _Voturi extends StatelessWidget {
  final RezumatVoturi rezumat;
  final VoidCallback? onLike;
  final VoidCallback? onDislike;
  final bool mic;
  const _Voturi({
    required this.rezumat,
    required this.onLike,
    required this.onDislike,
    this.mic = false,
  });

  @override
  Widget build(BuildContext context) {
    final marime = mic ? 16.0 : 20.0;
    Widget buton({
      required bool activ,
      required IconData plin,
      required IconData gol,
      required int numar,
      required String eticheta,
      required Color culoare,
      required VoidCallback? onTap,
    }) =>
        Semantics(
          button: onTap != null,
          selected: activ,
          label: '$eticheta: $numar',
          excludeSemantics: true,
          child: Tooltip(
            message: eticheta,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: mic ? 4 : 6),
                decoration: BoxDecoration(
                  color: activ ? culoare.withAlpha(30) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(activ ? plin : gol, size: marime, color: activ ? culoare : cBrownSoft),
                    const SizedBox(width: 5),
                    Text(
                      '$numar',
                      style: TextStyle(
                        fontSize: mic ? 12 : 14,
                        color: activ ? culoare : cBrownSoft,
                        fontWeight: activ ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        buton(
          activ: rezumat.votulMeu == true,
          plin: Icons.thumb_up,
          gol: Icons.thumb_up_outlined,
          numar: rezumat.likes,
          eticheta: 'Îmi place',
          culoare: cGreenFg,
          onTap: onLike,
        ),
        const SizedBox(width: 2),
        buton(
          activ: rezumat.votulMeu == false,
          plin: Icons.thumb_down,
          gol: Icons.thumb_down_outlined,
          numar: rezumat.dislikes,
          eticheta: 'Nu îmi place',
          culoare: cWarnFg,
          onTap: onDislike,
        ),
      ],
    );
  }
}

/// „★ 4,3 · 12 evaluări” sau „Nicio evaluare”.
class _MediaEvaluari extends StatelessWidget {
  final RezumatEvaluari ev;
  const _MediaEvaluari(this.ev);

  @override
  Widget build(BuildContext context) {
    final text = switch (ev.numar) {
      0 => 'Nicio evaluare',
      1 => '1 evaluare',
      < 20 && final n => '$n evaluări',
      final n => '$n de evaluări',
    };
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        children: [
          Icon(ev.numar == 0 ? Icons.star_border_rounded : Icons.star_rounded,
              size: 20, color: cGoldDeep),
          const SizedBox(width: 4),
          if (ev.numar > 0) ...[
            Text(
              ev.medie.toStringAsFixed(1).replaceAll('.', ','),
              key: const Key('media_evaluari'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const Text('  ·  ', style: TextStyle(color: cBrownSoft)),
          ],
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: cBrownSoft, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// „Nota ta:” și cinci stele; stelele pline arată nota dată.
class _NotaMea extends StatelessWidget {
  final int? nota;
  final void Function(int)? onNota;
  const _NotaMea({required this.nota, required this.onNota});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
        child: Row(
          children: [
            Text(nota == null ? 'Evaluează:' : 'Nota ta:',
                style: const TextStyle(color: cBrownSoft, fontSize: 13)),
            const SizedBox(width: 4),
            for (var i = 1; i <= 5; i++)
              Semantics(
                button: true,
                selected: (nota ?? 0) >= i,
                label: 'Nota $i',
                excludeSemantics: true,
                child: Tooltip(
                  message: 'Nota $i',
                  child: InkResponse(
                    radius: 20,
                    onTap: onNota == null ? null : () => onNota!(i),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        (nota ?? 0) >= i ? Icons.star_rounded : Icons.star_border_rounded,
                        size: 28,
                        color: cGoldDeep,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}
