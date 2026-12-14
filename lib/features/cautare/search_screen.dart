import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/animatii/intrare_cascada.dart';

import 'package:asistenta_casnica/core/widgets/card_problema.dart';
import 'package:asistenta_casnica/core/utils/cautare.dart';
import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';

/// Căutare în problemele publicate sau rezolvate: text (titlu și descriere,
/// fără diferență între litere mari/mici și fără diacritice), plus filtre
/// pe categorie și urgență.
class SearchScreen extends StatefulWidget {
  /// Crește când ecranul e deschis: reîncarcă problemele și pune cursorul
  /// în câmpul de căutare.
  final int versiune;
  final ProblemeRepository? probleme;
  final SolutiiRepository? solutii;
  const SearchScreen({
    super.key,
    this.versiune = 0,
    this.probleme,
    this.solutii,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final ProblemeRepository _probleme =
      widget.probleme ?? ProblemeRepository();
  late final SolutiiRepository _solutii = widget.solutii ?? SolutiiRepository();
  final _text = TextEditingController();
  final _focus = FocusNode();

  List<Problema>? _toate; // null = se încarcă
  Map<String, int> _numarSolutii = {};
  bool _eroare = false;
  String _textEroare = '';
  String? _categorie;
  NivelUrgenta? _urgenta;

  @override
  void initState() {
    super.initState();
    _incarca();
  }

  @override
  void didUpdateWidget(SearchScreen old) {
    super.didUpdateWidget(old);
    if (old.versiune != widget.versiune) {
      _incarca();
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _incarca() async {
    try {
      final toate = await _probleme.toate();
      final numar = await _solutii.numarPeProbleme();
      if (!mounted) return;
      setState(() {
        _toate = toate;
        _numarSolutii = numar;
        _eroare = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _eroare = true;
          _textEroare = e is ProblemeException
              ? '${e.mesaj} Trage în jos ca să reîncerci.'
              : 'Problemele nu au putut fi încărcate. Trage în jos ca să reîncerci.';
        });
      }
    }
  }

  Future<void> _deschide(Problema p) async {
    _focus.unfocus();
    await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProblemDetailScreen(
          problema: p,
          probleme: _probleme,
          solutii: _solutii,
        ),
      ),
    );
    await _incarca();
  }

  bool get _filtreActive =>
      _categorie != null || _urgenta != null || _text.text.trim().isNotEmpty;

  void _reseteaza() => setState(() {
    _text.clear();
    _categorie = null;
    _urgenta = null;
  });

  @override
  Widget build(BuildContext context) {
    final toate = _toate;
    final rezultate = toate == null
        ? null
        : (cauta(
            toate,
            text: _text.text,
            idCategorie: _categorie,
            urgenta: _urgenta,
          )..sort(
            (a, b) => (b.dataPublicarii ?? DateTime(0)).compareTo(
              a.dataPublicarii ?? DateTime(0),
            ),
          ));

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text(
          'Căutare',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: TextField(
              key: const Key('camp_cautare'),
              controller: _text,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 16, color: cText),
              decoration: InputDecoration(
                hintText: 'Caută o problemă…',
                prefixIcon: const Icon(Icons.search, color: cTextFin),
                suffixIcon: _text.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Șterge textul',
                        icon: const Icon(Icons.close, color: cTextFin),
                        onPressed: () => setState(_text.clear),
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: cTextFin.withAlpha(40)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: cPrimar, width: 2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _RandFiltre(
            eticheta: 'Categorie',
            optiuni: [
              _Optiune(
                'Toate',
                _categorie == null,
                () => setState(() => _categorie = null),
              ),
              for (final c in categorii)
                _Optiune(
                  c.denumire,
                  _categorie == c.id,
                  () => setState(() => _categorie = c.id),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _RandFiltre(
            eticheta: 'Urgență',
            optiuni: [
              _Optiune(
                'Toate',
                _urgenta == null,
                () => setState(() => _urgenta = null),
              ),
              for (final (u, t) in const [
                (NivelUrgenta.scazut, 'Scăzută'),
                (NivelUrgenta.mediu, 'Medie'),
                (NivelUrgenta.ridicat, 'Ridicată'),
              ])
                _Optiune(t, _urgenta == u, () => setState(() => _urgenta = u)),
            ],
          ),
          const SizedBox(height: 8),
          if (rezultate != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      switch (rezultate.length) {
                        1 => '1 rezultat',
                        < 20 && final n => '$n rezultate',
                        final n => '$n de rezultate',
                      },
                      key: const Key('numar_rezultate'),
                      style: const TextStyle(color: cTextFin, fontSize: 13),
                    ),
                  ),
                  if (_filtreActive)
                    TextButton(
                      onPressed: _reseteaza,
                      child: const Text(
                        'Resetează',
                        style: TextStyle(color: cText),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: cText,
              onRefresh: _incarca,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  if (_eroare)
                    StareGoala(
                      icon: Icons.cloud_off_outlined,
                      text: _textEroare,
                    )
                  else if (rezultate == null)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(color: cText),
                      ),
                    )
                  else if (rezultate.isEmpty)
                    const StareGoala(
                      icon: Icons.search_off_rounded,
                      text: 'Nu s-au găsit probleme pentru căutarea ta.',
                    )
                  else
                    for (final (i, p) in rezultate.indexed)
                      IntrareCascada(
                        key: ValueKey('intrare-${p.id}'),
                        index: i,
                        child: CardProblema(
                          key: ValueKey('rezultat-${p.id}'),
                          problema: p,
                          numarSolutii: _numarSolutii[p.id] ?? 0,
                          onTap: () => _deschide(p),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Optiune {
  final String text;
  final bool activa;
  final VoidCallback onTap;
  const _Optiune(this.text, this.activa, this.onTap);
}

/// Un rând de filtre care se derulează orizontal, cu eticheta în față.
class _RandFiltre extends StatelessWidget {
  final String eticheta;
  final List<_Optiune> optiuni;
  const _RandFiltre({required this.eticheta, required this.optiuni});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 38,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(
              eticheta,
              style: const TextStyle(
                color: cTextFin,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        for (final o in optiuni)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: o.activa,
              child: GestureDetector(
                onTap: o.onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: o.activa ? cPrimar : cSuprafata,
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(
                      color: o.activa ? cPrimar : cTextFin.withAlpha(50),
                    ),
                  ),
                  child: Text(
                    o.text,
                    style: TextStyle(
                      color: o.activa ? Colors.white : cText,
                      fontSize: 13,
                      fontWeight: o.activa
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
