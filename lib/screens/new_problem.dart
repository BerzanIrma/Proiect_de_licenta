import 'dart:io';

import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../data/categorii.dart';
import '../data/probleme_repository.dart';
import '../data/selector_fotografii.dart';
import '../data/sugestie_categorie.dart';
import '../models/problema.dart';
import '../theme.dart';
import '../widgets.dart';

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
  final Problema? problema;
  const NewProblemScreen({
    super.key,
    this.probleme,
    this.selector,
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

  @override
  void initState() {
    super.initState();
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

  void _textSchimbat(String _) {
    final s = sugereazaCategorie(_titlu.text, _descriere.text);
    if (s != _sugestie) setState(() => _sugestie = s);
  }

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
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        body: Form(
          key: _form,
          autovalidateMode: _validare,
          // Nu ListView: acela distruge câmpurile ieșite din ecran, iar
          // Form.validate() nu le-ar mai verifica.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Eticheta('Titlu'),
                TextFormField(
                  key: const Key('titlu'),
                  controller: _titlu,
                  maxLength: ValidariProblema.titluMax,
                  validator: ValidariProblema.titlu,
                  onChanged: _textSchimbat,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 16, color: cBrown),
                  decoration: const InputDecoration(
                    hintText: 'Ex.: Robinetul din bucătărie picură',
                  ),
                ),
                const SizedBox(height: 12),
                const _Eticheta('Descriere'),
                TextFormField(
                  key: const Key('descriere'),
                  controller: _descriere,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: ValidariProblema.descriereMax,
                  validator: ValidariProblema.descriere,
                  onChanged: _textSchimbat,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 16, color: cBrown),
                  decoration: const InputDecoration(
                    hintText: 'Ce se întâmplă, de când, ce ai încercat deja…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                const _Eticheta('Categorie'),
                FormField<String>(
                  validator: (_) =>
                      _categorie == null ? 'Alege o categorie.' : null,
                  builder: (stare) => _CuEroare(
                    eroare: stare.errorText,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_sugestie != null && _categorieAleasa == null)
                          const Padding(
                            padding: EdgeInsets.only(left: 8, bottom: 8),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  color: cGoldDeep,
                                  size: 16,
                                ),
                                SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Am sugerat o categorie după text. Poți alege alta.',
                                    style: TextStyle(
                                      color: cBrownSoft,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final c in categorii)
                              _Alegere(
                                text: c.denumire,
                                selectata: _categorie == c.id,
                                sugerata:
                                    _categorieAleasa == null &&
                                    _sugestie == c.id,
                                onTap: () {
                                  setState(() => _categorieAleasa = c.id);
                                  stare.didChange(c.id);
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _Eticheta('Urgență'),
                FormField<NivelUrgenta>(
                  validator: (_) =>
                      _urgenta == null ? 'Alege nivelul de urgență.' : null,
                  builder: (stare) => _CuEroare(
                    eroare: stare.errorText,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (u, text) in const [
                          (NivelUrgenta.scazut, 'Scăzută'),
                          (NivelUrgenta.mediu, 'Medie'),
                          (NivelUrgenta.ridicat, 'Ridicată'),
                        ])
                          _Alegere(
                            text: text,
                            selectata: _urgenta == u,
                            onTap: () {
                              setState(() => _urgenta = u);
                              stare.didChange(u);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: _Eticheta('Fotografii (opțional)')),
                    Padding(
                      padding: const EdgeInsets.only(right: 8, bottom: 8),
                      child: Text(
                        '${_fotografii.length} din ${ValidariProblema.fotografiiMax}',
                        key: const Key('contor_fotografii'),
                        style: const TextStyle(color: cBrownSoft, fontSize: 13),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (i, cale) in _fotografii.indexed)
                      _Miniatura(
                        key: ValueKey(cale),
                        cale: _caiSalvate[cale] ?? cale,
                        numar: i + 1,
                        onElimina: () =>
                            setState(() => _fotografii.removeAt(i)),
                      ),
                    if (_locuriLibere > 0)
                      _ButonAdauga(onTap: _seSalveaza ? null : _alegeSursa),
                  ],
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: _seSalveaza ? null : _publica,
                  style: FilledButton.styleFrom(
                    backgroundColor: cBrown,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(56),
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
                      : Icon(_modificare ? Icons.save_outlined : Icons.send_rounded),
                  label: Text(
                    _modificare ? 'Salvează modificările' : 'Publică problema',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Eticheta extends StatelessWidget {
  final String text;
  const _Eticheta(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        color: cBrownSoft,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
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
    crossAxisAlignment: CrossAxisAlignment.start,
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

class _Alegere extends StatelessWidget {
  final String text;
  final bool selectata;
  final bool sugerata;
  final VoidCallback onTap;
  const _Alegere({
    required this.text,
    required this.selectata,
    required this.onTap,
    this.sugerata = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selectata,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selectata ? cBrown : cCream,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sugerata) ...[
              const Icon(Icons.auto_awesome, size: 16, color: cGold),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                text,
                style: TextStyle(color: selectata ? Colors.white : cBrown),
              ),
            ),
          ],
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
      color: cCream,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: const SizedBox(
          width: _laturaMiniatura,
          height: _laturaMiniatura,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_a_photo_outlined, color: cBrown),
              SizedBox(height: 4),
              Text('Adaugă', style: TextStyle(color: cBrown, fontSize: 13)),
            ],
          ),
        ),
      ),
    ),
  );
}
