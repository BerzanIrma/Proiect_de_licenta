import 'package:flutter/material.dart';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/core/widgets/banner_risc.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/servicii/selector_fotografii.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/probleme/logica/sugestie_categorie.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/utils/risc.dart';
import 'package:asistenta_casnica/features/probleme/logica/similare.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:asistenta_casnica/features/probleme/widgets/formular_widgets.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Regulile pentru câmpurile formularului „Problemă nouă”.
class ValidariProblema {
  static const titluMin = 5, titluMax = 100;
  static const descriereMin = 20, descriereMax = 2000;
  static const fotografiiMax = 5;

  static String? titlu(String? v) {
    final n = v?.trim().length ?? 0;
    if (n == 0) return tx.validareTitluGol;
    if (n < titluMin) {
      return tx.validareTitluMin(titluMin);
    }
    if (n > titluMax) {
      return tx.validareTitluMax(titluMax);
    }
    return null;
  }

  static String? descriere(String? v) {
    final n = v?.trim().length ?? 0;
    if (n == 0) return tx.validareDescriereGoala;
    if (n < descriereMin) {
      return tx.validareDescriereMin(descriereMin);
    }
    if (n > descriereMax) {
      return tx.validareDescriereMax(descriereMax);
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
    await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProblemDetailScreen(
          problema: p,
          probleme: _probleme,
          solutii: _solutii,
        ),
      ),
    );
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
        final sursa = await _probleme.sursaFotografie(rel);
        if (!mounted) return;
        setState(() => _caiSalvate[rel] = sursa);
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
  void _textSchimbat(String _) => setState(
    () => _sugestie = sugereazaCategorie(_titlu.text, _descriere.text),
  );

  bool get _titluBun => ValidariProblema.titlu(_titlu.text) == null;
  bool get _descriereBuna =>
      ValidariProblema.descriere(_descriere.text) == null;

  /// Câte dintre cele 4 câmpuri obligatorii sunt completate corect.
  int get _completate => [
    _titluBun,
    _descriereBuna,
    _categorie != null,
    _urgenta != null,
  ].where((x) => x).length;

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
      backgroundColor: cSuprafata,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: cPrimar),
              title: Text(context.t.faPoza),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: cPrimar),
              title: Text(context.t.alegeDinGalerie),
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

  int get _locuriLibere => ValidariProblema.fotografiiMax - _fotografii.length;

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
        _mesaj(tx.fotografiiPastrate(ValidariProblema.fotografiiMax, libere));
      }
    } on AccesRefuzatException catch (e) {
      if (!mounted) return;
      if (e.camera) {
        _mesaj(
          tx.faraAccesCamera,
          actiune: SnackBarAction(
            label: tx.alegeDinGalerie,
            textColor: cPrimar,
            onPressed: _alegeDinGalerie,
          ),
        );
      } else {
        _mesaj(tx.faraAccesGalerie);
      }
    } on NuEsteImagineException {
      if (mounted) {
        _mesaj(tx.nuEsteImagine);
      }
    } catch (_) {
      if (mounted) {
        _mesaj(tx.fotografieNeadaugata);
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
            idAutor: autor.id,
            dataPublicarii: DateTime.now(),
          ),
          fotografii: List.of(_fotografii),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _seSalveaza = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mesajEroare(e, context.t.problemaNesalvata))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _modificare ? context.t.modificaProblema : context.t.problemaNoua,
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
                AntetFormular(modificare: _modificare, completate: _completate),
                const SizedBox(height: 16),
                CardSectiune(
                  numar: 1,
                  titlu: context.t.campTitlu,
                  indiciu: context.t.campTitluIndiciu,
                  complet: _titluBun,
                  child: TextFormField(
                    key: const Key('titlu'),
                    controller: _titlu,
                    maxLength: ValidariProblema.titluMax,
                    validator: ValidariProblema.titlu,
                    onChanged: _textSchimbat,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 16, color: cText),
                    decoration: _decoratie(context.t.exempluTitlu),
                  ),
                ),
                CardSectiune(
                  numar: 2,
                  titlu: context.t.campDescriere,
                  indiciu: context.t.campDescriereIndiciu,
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
                    style: const TextStyle(
                      fontSize: 16,
                      color: cText,
                      height: 1.4,
                    ),
                    decoration: _decoratie(context.t.exempluDescriere),
                  ),
                ),
                if (areRisc(_titlu.text, _descriere.text)) ...[
                  const BannerRisc(),
                  const SizedBox(height: 14),
                ],
                ProblemeSimilare(
                  // Fără cuvinte-cheie încă: secțiunea nu apare deloc.
                  arata: cuvinteCheie('${_titlu.text} ${_descriere.text}')
                      .isNotEmpty,
                  probleme: problemeSimilare(
                    _existente,
                    titlu: _titlu.text,
                    descriere: _descriere.text,
                    exclude: widget.problema?.id,
                  ),
                  numarSolutii: _numarSolutii,
                  onDeschide: _deschideSimilara,
                ),
                CardSectiune(
                  numar: 3,
                  titlu: context.t.titluCategorie,
                  complet: _categorie != null,
                  child: FormField<String>(
                    validator: (_) =>
                        _categorie == null ? context.t.validareCategorie : null,
                    builder: (stare) => CuEroare(
                      eroare: stare.errorText,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_sugestie != null && _categorieAleasa == null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: cPrimarFin.withAlpha(160),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome,
                                    color: cStea,
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      context.t.categorieSugerata,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.3,
                                      ),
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
                                  for (final cat in categoriiPentruProblema(
                                    widget.problema?.idCategorie,
                                  ))
                                    SizedBox(
                                      width: latime,
                                      child: PlacaCategorie(
                                        text: cat.nume,
                                        icon: iconitaCategorie(cat.id),
                                        selectata: _categorie == cat.id,
                                        sugerata:
                                            _categorieAleasa == null &&
                                            _sugestie == cat.id,
                                        onTap: () {
                                          setState(
                                            () => _categorieAleasa = cat.id,
                                          );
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
                CardSectiune(
                  numar: 4,
                  titlu: context.t.titluUrgenta,
                  indiciu: context.t.urgentaIntrebare,
                  complet: _urgenta != null,
                  child: FormField<NivelUrgenta>(
                    validator: (_) =>
                        _urgenta == null ? context.t.validareUrgenta : null,
                    builder: (stare) => CuEroare(
                      eroare: stare.errorText,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (i, (u, text, descriere, culoare)) in [
                            (
                              NivelUrgenta.scazut,
                              context.t.urgentaScazutaScurt,
                              context.t.urgentaScazutaDetaliu,
                              cVerde,
                            ),
                            (
                              NivelUrgenta.mediu,
                              context.t.urgentaMedieScurt,
                              context.t.urgentaMedieDetaliu,
                              cPortocaliu,
                            ),
                            (
                              NivelUrgenta.ridicat,
                              context.t.urgentaRidicataScurt,
                              context.t.urgentaRidicataDetaliu,
                              cRisc,
                            ),
                          ].indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: PlacaUrgenta(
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
                CardSectiune(
                  numar: 5,
                  titlu: context.t.fotografiiOptional,
                  indiciu: context.t.fotografiiIndiciu,
                  complet: _fotografii.isNotEmpty,
                  dreapta: Text(
                    context.t.xDinY(
                      _fotografii.length,
                      ValidariProblema.fotografiiMax,
                    ),
                    key: const Key('contor_fotografii'),
                    style: const TextStyle(color: cTextFin, fontSize: 13),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final (i, cale) in _fotografii.indexed)
                        MiniaturaFoto(
                          key: ValueKey(cale),
                          cale: _caiSalvate[cale] ?? cale,
                          numar: i + 1,
                          onElimina: () =>
                              setState(() => _fotografii.removeAt(i)),
                        ),
                      if (_locuriLibere > 0)
                        ButonAdaugaFoto(
                          onTap: _seSalveaza ? null : _alegeSursa,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: cSuprafata,
            boxShadow: [
              BoxShadow(
                color: cPrimar.withAlpha(30),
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
                  backgroundColor: cPrimar,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(54),
                  shape: const StadiumBorder(),
                ),
                icon: _seSalveaza
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _modificare ? Icons.save_outlined : Icons.send_rounded,
                      ),
                label: Text(
                  _modificare
                      ? context.t.salveazaModificarile
                      : context.t.publicaProblemaButon,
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
    fillColor: cFundal,
    contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: cTextFin.withAlpha(40)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: cPrimar, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: cRisc),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: cRisc, width: 2),
    ),
  );
}
