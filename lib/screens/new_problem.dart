import 'dart:io';

import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../banner_risc.dart';
import '../categorie_iconita.dart';
import '../data/categorii.dart';
import '../data/probleme_repository.dart';
import '../data/selector_fotografii.dart';
import '../data/solutii_repository.dart';
import '../data/sugestie_categorie.dart';
import '../models/problema.dart';
import '../risc.dart';
import '../similare.dart';
import '../theme.dart';
import '../widgets.dart';
import 'problem_detail.dart';

/// Regulile pentru câmpurile formularului „Problemă nouă”.
class ValidariProblema {
  static const titluMin = 5, titluMax = 100;
  static const descriereMin = 20, descriereMax = 2000;
  static const fotografiiMax = 5;

  static String? titlu(String? v) {
    final n = v?.trim().length ?? 0;
    if (n == 0) return 'Scrie un titlu.';
    if (n < titluMin) {
      return 'Titlul trebuie să aibă cel puțin $titluMin caractere.';
    }
    if (n > titluMax) {
      return 'Titlul poate avea cel mult $titluMax de caractere.';
    }
    return null;
  }

  static String? descriere(String? v) {
    final n = v?.trim().length ?? 0;
    if (n == 0) return 'Descrie problema.';
    if (n < descriereMin) {
      return 'Descrierea trebuie să aibă cel puțin $descriereMin de caractere.';
    }
    if (n > descriereMax) {
      return 'Descrierea poate avea cel mult $descriereMax de caractere.';
    }
    return null;
  }
}

/// Formularul pentru publicarea unei probleme noi sau, cu [problema],
/// pentru modificarea uneia existente (care trece apoi „în completare”).
/// Se închide cu rezultatul `true` după ce problema a fost salvată.
class NewProblemScreen extends StatefulWidget {
  final ProblemeRepository? probleme;
  final SelectorFotografii? selector;
  final SolutiiRepository? solutii;
  final Problema? problema;
  const NewProblemScreen({
    super.key,
    this.probleme,
    this.selector,
    this.solutii,
    this.problema,
  });

  @override
  State<NewProblemScreen> createState() => _NewProblemScreenState();
}

class _NewProblemScreenState extends State<NewProblemScreen> {
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final SelectorFotografii _selector =
      widget.selector ?? SelectorFotografii();
  final _form = GlobalKey<FormState>();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();

  // Pentru „Probleme similare”: toate problemele, citite o dată la deschidere.
  List<Problema> _existente = const [];
  Map<String, int> _numarSolutii = const {};
  // Căi temporare (poze noi) sau căi relative deja salvate (la modificare).
  final List<String> _fotografii = [];
  // Calea relativă -> fișierul de pe disc, pentru miniaturile pozelor salvate.
  final Map<String, String> _caiSalvate = {};

  bool get _modificare => widget.problema != null;
  final _titlu = TextEditingController();
  final _descriere = TextEditingController();

  String?
  _categorieAleasa; // aleasă de utilizator; are prioritate față de sugestie
  String? _sugestie; // calculată din titlu și descriere
  NivelUrgenta? _urgenta;
  bool _seSalveaza = false;
  AutovalidateMode _validare = AutovalidateMode.disabled;

  String? get _categorie => _categorieAleasa ?? _sugestie;

  Future<void> _incarcaExistente() async {
    try {
      final toate = await _probleme.toate();
      final numar = await _solutii.numarPeProbleme();
      if (!mounted) return;
      setState(() {
        _existente = toate;
        _numarSolutii = numar;
      });
    } catch (_) {
      // Fără sugestii de probleme similare; formularul merge în continuare.
    }
  }

  Future<void> _deschideSimilara(Problema p) async {
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => ProblemDetailScreen(problema: p, probleme: _probleme, solutii: _solutii),
    ));
  }

  @override
  void initState() {
    super.initState();
    _incarcaExistente();
    final p = widget.problema;
    if (p == null) return;
    _titlu.text = p.titlu;
    _descriere.text = p.descriere;
    _categorieAleasa = p.idCategorie;
    _urgenta = p.urgenta;
    _fotografii.addAll(p.fotografii);
    _rezolvaCai(p.fotografii);
  }

  Future<void> _rezolvaCai(List<String> relative) async {
    for (final rel in relative) {
      try {
        final f = await _probleme.fisierFotografie(rel);
        if (!mounted) return;
        setState(() => _caiSalvate[rel] = f.path);
      } catch (_) {
        // Miniatura va arăta iconița de imagine lipsă.
      }
    }
  }

  @override
  void dispose() {
    _titlu.dispose();
    _descriere.dispose();
    super.dispose();
  }

  // Reconstruim la fiecare literă: sugestia și bifele secțiunilor depind de text.
  void _textSchimbat(String _) =>
      setState(() => _sugestie = sugereazaCategorie(_titlu.text, _descriere.text));

  bool get _titluBun => ValidariProblema.titlu(_titlu.text) == null;
  bool get _descriereBuna => ValidariProblema.descriere(_descriere.text) == null;

  /// Câte dintre cele 4 câmpuri obligatorii sunt completate corect.
  int get _completate => [_titluBun, _descriereBuna, _categorie != null, _urgenta != null]
      .where((x) => x)
      .length;

  void _mesaj(String text, {SnackBarAction? actiune}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: actiune,
          duration: Duration(seconds: actiune == null ? 4 : 8),
        ),
      );
  }

  Future<void> _alegeSursa() async {
    final sursa = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: cCream,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: cBrown),
              title: const Text('Fă o poză'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: cBrown),
              title: const Text('Alege din galerie'),
              onTap: () => Navigator.pop(ctx, 'galerie'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (sursa == 'camera') await _faPoza();
    if (sursa == 'galerie') await _alegeDinGalerie();
  }

  int get _locuriLibere =>
      ValidariProblema.fotografiiMax - _fotografii.length;

  Future<void> _faPoza() async {
    await _adauga(() async {
      final p = await _selector.faPoza();
      return p == null ? <String>[] : [p];
    });
  }

  Future<void> _alegeDinGalerie() async {
    await _adauga(() => _selector.alegeDinGalerie(_locuriLibere));
  }

  Future<void> _adauga(Future<List<String>> Function() alege) async {
    if (_locuriLibere <= 0) return;
    try {
      final noi = await alege();
      if (!mounted || noi.isEmpty) return;
      final libere = _locuriLibere;
      setState(() => _fotografii.addAll(noi.take(libere)));
      if (noi.length > libere) {
        _mesaj(
          'Poți atașa cel mult ${ValidariProblema.fotografiiMax} fotografii. '
          'Am păstrat primele $libere.',
        );
      }
    } on AccesRefuzatException catch (e) {
      if (!mounted) return;
      if (e.camera) {
        _mesaj(
          'Aplicația nu are acces la cameră. Poți alege o fotografie din '
          'galerie sau poți permite accesul la cameră din Setări.',
          actiune: SnackBarAction(
            label: 'Alege din galerie',
            textColor: cGold,
            onPressed: _alegeDinGalerie,
          ),
        );
      } else {
        _mesaj(
          'Aplicația nu are acces la galerie. Poți permite accesul din Setări '
          'sau poți face o poză cu camera.',
        );
      }
    } on NuEsteImagineException {
      if (mounted) {
        _mesaj(
          'Fișierul ales nu este o imagine. '
          'Alege o fotografie (JPG, PNG sau HEIC).',
        );
      }
    } catch (_) {
      if (mounted) {
        _mesaj('Fotografia nu a putut fi adăugată. Încearcă din nou.');
      }
    }
  }

  Future<void> _publica() async {
    // După prima încercare, mesajele se actualizează pe măsură ce scrii.
    setState(() => _validare = AutovalidateMode.onUserInteraction);
    if (!_form.currentState!.validate()) return;

    final autor = AuthScope.of(context).utilizator;
    // Nu ar trebui să se întâmple: ecranul e disponibil doar după autentificare.
    if (autor == null) return;

    FocusScope.of(context).unfocus();
    setState(() => _seSalveaza = true);
    try {
      final existenta = widget.problema;
      if (existenta != null) {
        await _probleme.modifica(
          existenta.copyWith(
            titlu: _titlu.text.trim(),
            descriere: _descriere.text.trim(),
            idCategorie: _categorie!,
            urgenta: _urgenta!,
            stare: StareProblema.inCompletare,
          ),
          fotografii: List.of(_fotografii),
        );
      } else {
        await _probleme.adauga(
          Problema(
            id: '', // îl generează repository-ul
            titlu: _titlu.text.trim(),
            descriere: _descriere.text.trim(),
            idCategorie: _categorie!,
            urgenta: _urgenta!,
            stare: StareProblema.publicata,
            idAutor: autor.email,
            dataPublicarii: DateTime.now(),
          ),
          fotografii: List.of(_fotografii),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _seSalveaza = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Problema nu a putut fi salvată. Încearcă din nou.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _modificare ? 'Modifică problema' : 'Problemă nouă',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        body: Form(
          key: _form,
          autovalidateMode: _validare,
          // Nu ListView: acela distruge câmpurile ieșite din ecran, iar
          // Form.validate() nu le-ar mai verifica.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Antet(modificare: _modificare, completate: _completate),
                const SizedBox(height: 16),
                _CardSectiune(
                  numar: 1,
                  titlu: 'Titlu',
                  indiciu: 'Pe scurt: ce s-a stricat și unde.',
                  complet: _titluBun,
                  child: TextFormField(
                    key: const Key('titlu'),
                    controller: _titlu,
                    maxLength: ValidariProblema.titluMax,
                    validator: ValidariProblema.titlu,
                    onChanged: _textSchimbat,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 16, color: cBrown),
                    decoration: _decoratie('Ex.: Robinetul din bucătărie picură'),
                  ),
                ),
                _CardSectiune(
                  numar: 2,
                  titlu: 'Descriere',
                  indiciu: 'Ce se întâmplă, de când și ce ai încercat deja.',
                  complet: _descriereBuna,
                  child: TextFormField(
                    key: const Key('descriere'),
                    controller: _descriere,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: ValidariProblema.descriereMax,
                    validator: ValidariProblema.descriere,
                    onChanged: _textSchimbat,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 16, color: cBrown, height: 1.4),
                    decoration: _decoratie(
                      'Ex.: Picură de ieri seară, chiar și cu robinetul strâns tare. '
                      'Am verificat garnitura…',
                    ),
                  ),
                ),
                if (areRisc(_titlu.text, _descriere.text)) ...[
                  const BannerRisc(),
                  const SizedBox(height: 14),
                ],
                _ProblemeSimilare(
                  // Fără cuvinte-cheie încă: secțiunea nu apare deloc.
                  arata: cuvinteCheie('${_titlu.text} ${_descriere.text}').isNotEmpty,
                  probleme: problemeSimilare(
                    _existente,
                    titlu: _titlu.text,
                    descriere: _descriere.text,
                    exclude: widget.problema?.id,
                  ),
                  numarSolutii: _numarSolutii,
                  onDeschide: _deschideSimilara,
                ),
                _CardSectiune(
                  numar: 3,
                  titlu: 'Categorie',
                  complet: _categorie != null,
                  child: FormField<String>(
                    validator: (_) => _categorie == null ? 'Alege o categorie.' : null,
                    builder: (stare) => _CuEroare(
                      eroare: stare.errorText,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_sugestie != null && _categorieAleasa == null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: cGoldSoft.withAlpha(160),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.auto_awesome, color: cGoldDeep, size: 18),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Am sugerat o categorie după text. Poți alege alta.',
                                      style: TextStyle(fontSize: 13, height: 1.3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          LayoutBuilder(
                            builder: (context, c) {
                              const spatiu = 10.0;
                              final latime = (c.maxWidth - spatiu) / 2;
                              return Wrap(
                                spacing: spatiu,
                                runSpacing: spatiu,
                                children: [
                                  for (final cat in categorii)
                                    SizedBox(
                                      width: latime,
                                      child: _PlacaCategorie(
                                        text: cat.denumire,
                                        icon: iconitaCategorie(cat.id),
                                        selectata: _categorie == cat.id,
                                        sugerata: _categorieAleasa == null &&
                                            _sugestie == cat.id,
                                        onTap: () {
                                          setState(() => _categorieAleasa = cat.id);
                                          stare.didChange(cat.id);
                                        },
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _CardSectiune(
                  numar: 4,
                  titlu: 'Urgență',
                  indiciu: 'Cât de repede ai nevoie de ajutor?',
                  complet: _urgenta != null,
                  child: FormField<NivelUrgenta>(
                    validator: (_) => _urgenta == null ? 'Alege nivelul de urgență.' : null,
                    builder: (stare) => _CuEroare(
                      eroare: stare.errorText,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (i, (u, text, descriere, culoare)) in const [
                            (NivelUrgenta.scazut, 'Scăzută', 'Poate aștepta', cGreenFg),
                            (NivelUrgenta.mediu, 'Medie', 'În câteva zile', cOrange),
                            (NivelUrgenta.ridicat, 'Ridicată', 'Cât mai repede', cWarnFg),
                          ].indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _PlacaUrgenta(
                                text: text,
                                descriere: descriere,
                                culoare: culoare,
                                selectata: _urgenta == u,
                                onTap: () {
                                  setState(() => _urgenta = u);
                                  stare.didChange(u);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                _CardSectiune(
                  numar: 5,
                  titlu: 'Fotografii (opțional)',
                  indiciu: 'O poză clară ajută mult la găsirea soluției.',
                  complet: _fotografii.isNotEmpty,
                  dreapta: Text(
                    '${_fotografii.length} din ${ValidariProblema.fotografiiMax}',
                    key: const Key('contor_fotografii'),
                    style: const TextStyle(color: cBrownSoft, fontSize: 13),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final (i, cale) in _fotografii.indexed)
                        _Miniatura(
                          key: ValueKey(cale),
                          cale: _caiSalvate[cale] ?? cale,
                          numar: i + 1,
                          onElimina: () => setState(() => _fotografii.removeAt(i)),
                        ),
                      if (_locuriLibere > 0)
                        _ButonAdauga(onTap: _seSalveaza ? null : _alegeSursa),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: cCream,
            boxShadow: [
              BoxShadow(
                color: Colors.brown.withAlpha(30),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: FilledButton.icon(
                onPressed: _seSalveaza ? null : _publica,
                style: FilledButton.styleFrom(
                  backgroundColor: cBrown,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(54),
                  shape: const StadiumBorder(),
                ),
                icon: _seSalveaza
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(_modificare ? Icons.save_outlined : Icons.send_rounded),
                label: Text(
                  _modificare ? 'Salvează modificările' : 'Publică problema',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static InputDecoration _decoratie(String indiciu) => InputDecoration(
        hintText: indiciu,
        hintMaxLines: 3,
        alignLabelWithHint: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: cBrownSoft.withAlpha(40)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cGold, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cWarnFg),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cWarnFg, width: 2),
        ),
      );
}

/// Introducerea de sus, cu bara „x din 4 completate”.
class _Antet extends StatelessWidget {
  final bool modificare;
  final int completate;
  const _Antet({required this.modificare, required this.completate});

  static const _total = 4;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              modificare ? 'Actualizează detaliile' : 'Ce s-a stricat?',
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w300),
            ),
            const SizedBox(height: 4),
            const Text(
              'Cu cât dai mai multe detalii, cu atât primești soluții mai bune.',
              style: TextStyle(color: cBrownSoft, fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: completate / _total),
                      duration: const Duration(milliseconds: 250),
                      builder: (_, v, _) => LinearProgressIndicator(
                        key: const Key('progres_formular'),
                        value: v,
                        minHeight: 6,
                        color: completate == _total ? cGreenFg : cGold,
                        backgroundColor: const Color(0xFFEADFCB),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '$completate din $_total completate',
                  key: const Key('completate'),
                  style: const TextStyle(color: cBrownSoft, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      );
}

/// Un pas al formularului, într-un card: număr (bifă când e complet),
/// titlu, un indiciu scurt și conținutul.
class _CardSectiune extends StatelessWidget {
  final int numar;
  final String titlu;
  final String? indiciu;
  final bool complet;
  final Widget? dreapta;
  final Widget child;
  const _CardSectiune({
    required this.numar,
    required this.titlu,
    required this.complet,
    required this.child,
    this.indiciu,
    this.dreapta,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          color: cCream.withAlpha(235),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: Colors.brown.withAlpha(18), blurRadius: 14, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: complet ? cGreenFg : cGoldSoft,
                    shape: BoxShape.circle,
                  ),
                  child: complet
                      ? const Icon(Icons.check, size: 16, color: Colors.white,
                          semanticLabel: 'Completat')
                      : Text('$numar',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(titlu,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                ?dreapta,
              ],
            ),
            if (indiciu != null)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 2),
                child: Text(indiciu!,
                    style: const TextStyle(color: cBrownSoft, fontSize: 13, height: 1.3)),
              ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );
}

/// Pune mesajul de eroare sub un grup de opțiuni, ca la câmpurile de text.
class _CuEroare extends StatelessWidget {
  final String? eroare;
  final Widget child;
  const _CuEroare({required this.eroare, required this.child});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      child,
      if (eroare != null)
        Padding(
          padding: const EdgeInsets.only(left: 12, top: 8),
          child: Text(
            eroare!,
            style: const TextStyle(color: cWarnFg, fontSize: 12),
          ),
        ),
    ],
  );
}

class _PlacaCategorie extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool selectata;
  final bool sugerata;
  final VoidCallback onTap;
  const _PlacaCategorie({
    required this.text,
    required this.icon,
    required this.selectata,
    required this.sugerata,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selectata,
        child: Material(
          color: selectata ? cBrown : Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: sugerata ? cGold : (selectata ? cBrown : cBrownSoft.withAlpha(40)),
                  width: sugerata ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: selectata ? Colors.white.withAlpha(40) : cGoldSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 19, color: selectata ? Colors.white : cBrown),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selectata ? Colors.white : cBrown,
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: selectata ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (sugerata)
                    const Icon(Icons.auto_awesome, size: 16, color: cGoldDeep,
                        semanticLabel: 'Sugerată'),
                ],
              ),
            ),
          ),
        ),
      );
}

class _PlacaUrgenta extends StatelessWidget {
  final String text;
  final String descriere;
  final Color culoare;
  final bool selectata;
  final VoidCallback onTap;
  const _PlacaUrgenta({
    required this.text,
    required this.descriere,
    required this.culoare,
    required this.selectata,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selectata,
        child: Material(
          color: selectata ? culoare.withAlpha(28) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selectata ? culoare : cBrownSoft.withAlpha(40),
                  width: selectata ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.circle, size: 10, color: culoare),
                      const Spacer(),
                      if (selectata) Icon(Icons.check_circle, size: 18, color: culoare),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(text,
                      style: TextStyle(
                          color: selectata ? culoare : cBrown,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(descriere,
                      style: const TextStyle(color: cBrownSoft, fontSize: 12, height: 1.25)),
                ],
              ),
            ),
          ),
        ),
      );
}

const double _laturaMiniatura = 88;

class _Miniatura extends StatelessWidget {
  final String cale;
  final int numar;
  final VoidCallback onElimina;
  const _Miniatura({
    super.key,
    required this.cale,
    required this.numar,
    required this.onElimina,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _laturaMiniatura,
    height: _laturaMiniatura,
    child: Stack(
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(
              File(cale),
              fit: BoxFit.cover,
              cacheWidth: 264, // 88 px × 3, nu încărcăm poza întreagă
              semanticLabel: 'Fotografia $numar',
              errorBuilder: (_, _, _) => Container(
                color: cCream,
                child: const Icon(Icons.broken_image_outlined, color: cBrownSoft),
              ),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: Material(
            color: Colors.black54,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onElimina,
              child: Tooltip(
                message: 'Elimină fotografia $numar',
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ButonAdauga extends StatelessWidget {
  final VoidCallback? onTap;
  const _ButonAdauga({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: cGold, width: 1.5),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onTap: onTap,
        child: const SizedBox(
          width: _laturaMiniatura,
          height: _laturaMiniatura,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: cGoldSoft,
                child: Icon(Icons.add_a_photo_outlined, color: cBrown, size: 18),
              ),
              SizedBox(height: 6),
              Text('Adaugă',
                  style: TextStyle(color: cBrown, fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Problemele existente asemănătoare cu ce scrie utilizatorul. Nu blochează
/// nimic: utilizatorul poate publica oricând.
class _ProblemeSimilare extends StatelessWidget {
  final bool arata;
  final List<Problema> probleme;
  final Map<String, int> numarSolutii;
  final void Function(Problema) onDeschide;
  const _ProblemeSimilare({
    required this.arata,
    required this.probleme,
    required this.numarSolutii,
    required this.onDeschide,
  });

  @override
  Widget build(BuildContext context) {
    if (!arata) return const SizedBox.shrink();
    if (probleme.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(8, 0, 8, 14),
        child: Row(
          children: [
            Icon(Icons.search_off_rounded, size: 16, color: cBrownSoft),
            SizedBox(width: 6),
            Expanded(
              child: Text('Nu s-au găsit probleme similare.',
                  style: TextStyle(color: cBrownSoft, fontSize: 13)),
            ),
          ],
        ),
      );
    }
    return Container(
      key: const Key('probleme_similare'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(170),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cGoldSoft, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.manage_search_rounded, color: cGoldDeep, size: 20),
              SizedBox(width: 8),
              Text('Probleme similare',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 2, bottom: 6),
            child: Text(
              'Poate cineva a avut deja aceeași problemă. Poți publica oricum.',
              style: TextStyle(color: cBrownSoft, fontSize: 12, height: 1.3),
            ),
          ),
          for (final p in probleme)
            _RandSimilar(
              problema: p,
              numarSolutii: numarSolutii[p.id] ?? 0,
              onTap: () => onDeschide(p),
            ),
        ],
      ),
    );
  }
}

class _RandSimilar extends StatelessWidget {
  final Problema problema;
  final int numarSolutii;
  final VoidCallback onTap;
  const _RandSimilar({required this.problema, required this.numarSolutii, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = problema;
    final (textStare, fundal, culoare) = etichetaStare(p.stare);
    return InkWell(
      key: ValueKey('similara-${p.id}'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: cGoldSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(iconitaCategorie(p.idCategorie), size: 19, color: cBrown),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.titlu,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(categoriaDupaId(p.idCategorie)?.denumire ?? 'Fără categorie',
                          style: const TextStyle(color: cBrownSoft, fontSize: 12)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration:
                            BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(10)),
                        child: Text(textStare, style: TextStyle(color: culoare, fontSize: 11)),
                      ),
                      Text(
                        switch (numarSolutii) {
                          0 => 'Nicio soluție',
                          1 => '1 soluție',
                          < 20 && final n => '$n soluții',
                          final n => '$n de soluții',
                        },
                        style: const TextStyle(color: cBrownSoft, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: cBrownSoft),
          ],
        ),
      ),
    );
  }
}
