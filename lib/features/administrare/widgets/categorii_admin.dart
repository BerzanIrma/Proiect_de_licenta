import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/categorie_iconita.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/features/probleme/widgets/detalii_widgets.dart';

enum ActiuneCategorie { modifica, comuta }

/// Secțiunea „Categorii” din Gestionare: lista (și cele ascunse), cu
/// numele RO și RU, numărul de probleme și de cuvinte-cheie.
class SectiuneCategorii extends StatelessWidget {
  final List<CategorieAdmin>? categorii; // null = se încarcă
  final String? eroare;
  final bool lucreaza;
  final VoidCallback onAdauga;
  final VoidCallback onReincearca;
  final void Function(CategorieAdmin, ActiuneCategorie) onActiune;

  const SectiuneCategorii({
    super.key,
    required this.categorii,
    required this.eroare,
    required this.lucreaza,
    required this.onAdauga,
    required this.onReincearca,
    required this.onActiune,
  });

  @override
  Widget build(BuildContext context) {
    final lista = categorii;
    Widget card(CategorieAdmin c) => _CardCategorie(
      c,
      key: ValueKey('categorie-${c.categorie.id}'),
      lucreaza: lucreaza,
      onActiune: (a) => onActiune(c, a),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitluAdmin(
          context.t.titluCategorii,
          numar: lista?.length,
          subtitlu: context.t.adminCategoriiSubtitlu,
        ),
        if (eroare == null && lista != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton.icon(
              key: const Key('adauga_categorie'),
              onPressed: lucreaza ? null : onAdauga,
              style: FilledButton.styleFrom(
                backgroundColor: cPrimar,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(context.t.adminAdaugaCategorie),
            ),
          ),
        if (eroare case final e?)
          StareEroareAdmin(
            key: const Key('categorii_eroare'),
            mesaj: e,
            onReincearca: onReincearca,
          )
        else if (lista == null)
          const ScheletLista(key: Key('categorii_incarcare'), inaltime: 104)
        else if (lista.isEmpty)
          StareGoala(
            key: const Key('categorii_gol'),
            icon: Icons.category_outlined,
            text: context.t.adminCategoriiGol,
            detaliu: context.t.adminCategoriiGolDetaliu,
          )
        else ...[
          for (final c in lista.where((c) => c.categorie.activa)) card(c),
          if (lista.any((c) => !c.categorie.activa))
            _GrupAscunse(
              numar: lista.where((c) => !c.categorie.activa).length,
              children: [
                for (final c in lista.where((c) => !c.categorie.activa))
                  card(c),
              ],
            ),
        ],
      ],
    );
  }
}

class _CardCategorie extends StatelessWidget {
  final CategorieAdmin c;
  final bool lucreaza;
  final void Function(ActiuneCategorie) onActiune;
  const _CardCategorie(
    this.c, {
    super.key,
    required this.lucreaza,
    required this.onActiune,
  });

  @override
  Widget build(BuildContext context) {
    final cat = c.categorie;
    final ascunsa = !cat.activa;
    // Numele în limba interfeței, iar dedesubt cel din cealaltă limbă
    // (administratorul le îngrijește pe amândouă).
    final ru = limbaCurenta == Limba.ru;
    final altNume = ru ? cat.denumire : (cat.denumireRu ?? '–');
    return Opacity(
      opacity: ascunsa ? 0.72 : 1,
      child: CardCuDunga(
        culoare: ascunsa ? cTextFin : cPrimar,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconitaPatrat(iconitaCategorie(cat.id), latura: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cat.nume,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    altNume,
                    style: const TextStyle(color: cTextFin, fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (ascunsa)
                        _Eticheta(
                          Icons.visibility_off_outlined,
                          context.t.adminCategorieAscunsaEticheta,
                          fundal: cAtentieFundal,
                          culoare: cAtentie,
                        ),
                      _Eticheta(
                        Icons.assignment_outlined,
                        context.t.adminCategorieProbleme(c.numarProbleme),
                        fundal: cPrimarFin,
                        culoare: cText,
                      ),
                      _Eticheta(
                        Icons.key_outlined,
                        context.t.adminCategorieCuvinteNumar(
                          c.cuvinte.ro.length,
                          c.cuvinte.ru.length,
                        ),
                        fundal: cPrimarFin,
                        culoare: cText,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<ActiuneCategorie>(
              key: ValueKey('actiuni-categorie-${cat.id}'),
              enabled: !lucreaza,
              tooltip: context.t.actiuni,
              color: cSuprafata,
              icon: const Icon(Icons.more_vert_rounded, color: cTextFin),
              onSelected: onActiune,
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: ActiuneCategorie.modifica,
                  child: ElementMeniu(
                    Icons.edit_outlined,
                    context.t.butonModifica,
                  ),
                ),
                PopupMenuItem(
                  value: ActiuneCategorie.comuta,
                  child: ascunsa
                      ? ElementMeniu(
                          Icons.visibility_outlined,
                          context.t.adminCategorieReactiveaza,
                        )
                      : ElementMeniu(
                          Icons.visibility_off_outlined,
                          context.t.adminCategorieAscunde,
                          culoare: cAtentie,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Formularul pentru o categorie nouă sau modificată: numele RO și RU și
/// cuvintele-cheie RO și RU (separate prin virgulă). [salveaza] întoarce
/// mesajul de eroare de afișat (ex. nume existent) sau null dacă a reușit;
/// atunci formularul se închide cu true.
class FormularCategorie extends StatefulWidget {
  final CategorieAdmin? categorie; // null = categorie nouă
  final Future<String?> Function(DateCategorie) salveaza;
  const FormularCategorie({super.key, this.categorie, required this.salveaza});

  @override
  State<FormularCategorie> createState() => _FormularCategorieState();
}

class _FormularCategorieState extends State<FormularCategorie> {
  final _cheie = GlobalKey<FormState>();
  late final _ro = TextEditingController(
    text: widget.categorie?.categorie.denumire,
  );
  late final _ru = TextEditingController(
    text: widget.categorie?.categorie.denumireRu,
  );
  late final _cuvinteRo = TextEditingController(
    text: widget.categorie?.cuvinte.ro.join(', '),
  );
  late final _cuvinteRu = TextEditingController(
    text: widget.categorie?.cuvinte.ru.join(', '),
  );
  String? _eroare;
  bool _seSalveaza = false;

  @override
  void dispose() {
    for (final c in [_ro, _ru, _cuvinteRo, _cuvinteRu]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _trimite() async {
    if (!_cheie.currentState!.validate()) return;
    setState(() {
      _seSalveaza = true;
      _eroare = null;
    });
    final eroare = await widget.salveaza(
      DateCategorie(
        ro: _ro.text,
        ru: _ru.text,
        cuvinteRo: ValidariCategorie.desparte(_cuvinteRo.text),
        cuvinteRu: ValidariCategorie.desparte(_cuvinteRu.text),
      ),
    );
    if (!mounted) return;
    if (eroare == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _seSalveaza = false;
        _eroare = eroare;
      });
    }
  }

  Widget _camp(
    Key key,
    TextEditingController c,
    String eticheta,
    String? Function(String?) validare, {
    int maxLines = 1,
    String? ajutor,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      key: key,
      controller: c,
      minLines: 1,
      maxLines: maxLines,
      validator: validare,
      textCapitalization: maxLines == 1
          ? TextCapitalization.sentences
          : TextCapitalization.none,
      decoration: InputDecoration(
        labelText: eticheta,
        helperText: ajutor,
        helperMaxLines: 5,
        errorMaxLines: 3,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Form(
          key: _cheie,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.categorie == null
                    ? t.adminCategorieNoua
                    : t.adminModificaCategorie,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              _camp(
                const Key('categorie_ro'),
                _ro,
                t.adminCategorieNumeRo,
                ValidariCategorie.nume,
              ),
              _camp(
                const Key('categorie_ru'),
                _ru,
                t.adminCategorieNumeRu,
                ValidariCategorie.nume,
              ),
              _camp(
                const Key('categorie_cuvinte_ro'),
                _cuvinteRo,
                t.adminCategorieCuvinteRo,
                ValidariCategorie.cuvinte,
                maxLines: 4,
              ),
              _camp(
                const Key('categorie_cuvinte_ru'),
                _cuvinteRu,
                t.adminCategorieCuvinteRu,
                ValidariCategorie.cuvinte,
                maxLines: 4,
                ajutor: t.adminCategorieCuvinteAjutor,
              ),
              if (_eroare case final e?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    e,
                    key: const Key('categorie_eroare'),
                    style: const TextStyle(
                      color: cRisc,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _seSalveaza
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: Text(
                      t.butonAnuleaza,
                      style: const TextStyle(color: cText),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('salveaza_categorie'),
                    onPressed: _seSalveaza ? null : _trimite,
                    style: FilledButton.styleFrom(backgroundColor: cPrimar),
                    child: _seSalveaza
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(t.butonSalveaza),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O etichetă mică (ca [Insigna] din soluții), al cărei text se taie pe
/// ecranele înguste în loc să iasă din card.
class _Eticheta extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color fundal;
  final Color culoare;
  const _Eticheta(
    this.icon,
    this.text, {
    required this.fundal,
    required this.culoare,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: fundal,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: culoare),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: culoare,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Categoriile ascunse, la final, într-o grupă care se poate închide
/// (deschisă la început, ca administratorul să le vadă).
class _GrupAscunse extends StatefulWidget {
  final int numar;
  final List<Widget> children;
  const _GrupAscunse({required this.numar, required this.children});

  @override
  State<_GrupAscunse> createState() => _GrupAscunseState();
}

class _GrupAscunseState extends State<_GrupAscunse> {
  bool _deschis = true;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InkWell(
        key: const Key('grup_ascunse'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _deschis = !_deschis),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
          child: Row(
            children: [
              const Icon(
                Icons.visibility_off_outlined,
                size: 18,
                color: cTextFin,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.t.adminCategoriiAscunseGrup(widget.numar),
                  style: const TextStyle(
                    color: cTextFin,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              AnimatedRotation(
                turns: _deschis ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.expand_more_rounded, color: cTextFin),
              ),
            ],
          ),
        ),
      ),
      if (_deschis) ...widget.children,
    ],
  );
}
