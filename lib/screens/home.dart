import 'package:flutter/material.dart';
import '../mock_data.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'detail.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onChanged;
  const HomeScreen({super.key, required this.onChanged});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Categorie? filtru;
  bool ro = true;

  @override
  Widget build(BuildContext context) {
    final lista = probleme.where((p) => filtru == null || p.categorie == filtru).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 120), children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('Bună ziua', style: TextStyle(color: cBrownSoft, fontSize: 16)),
        Container(
          decoration: BoxDecoration(color: cCream, borderRadius: BorderRadius.circular(24)),
          padding: const EdgeInsets.all(4),
          child: Row(children: [
            _lang('RO', ro, () => setState(() => ro = true)),
            _lang('RU', !ro, () => setState(() => ro = false)),
          ]),
        ),
      ]),
      const SizedBox(height: 8),
      const Text('Ce s-a stricat azi?', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w300)),
      const SizedBox(height: 20),
      SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: const Row(children: [
          Icon(Icons.search, color: cBrownSoft),
          SizedBox(width: 10),
          Expanded(child: Text('Caută o problemă…', style: TextStyle(color: cBrownSoft))),
          Icon(Icons.tune, color: cBrownSoft),
        ]),
      ),
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          _chip('Toate', filtru == null, () => setState(() => filtru = null)),
          for (final c in categorii)
            _chip(c.nume, filtru == c, () => setState(() => filtru = c)),
        ]),
      ),
      const SizedBox(height: 16),
      const Text('Probleme recente', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
      const SizedBox(height: 12),
      if (lista.isEmpty)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Nu au fost găsite probleme în această categorie.')))
      else
        for (final p in lista)
          ProblemCard(
            p: p,
            onTap: () async {
              await Navigator.push(
                  context, MaterialPageRoute(builder: (_) => DetailScreen(problema: p)));
              widget.onChanged();
              setState(() {});
            },
          ),
    ]);
  }

  Widget _lang(String t, bool on, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
              color: on ? cBrown : Colors.transparent, borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: TextStyle(color: on ? Colors.white : cBrownSoft)),
        ),
      );

  Widget _chip(String t, bool on, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: on ? cBrown : cCream, borderRadius: BorderRadius.circular(22)),
            child: Text(t, style: TextStyle(color: on ? Colors.white : cBrown)),
          ),
        ),
      );
}
