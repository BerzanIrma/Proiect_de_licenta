import 'package:flutter/material.dart';
import '../mock_data.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'detail.dart';

class SearchScreen extends StatefulWidget {
  final VoidCallback onChanged;
  const SearchScreen({super.key, required this.onChanged});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  Urgenta? urgenta;
  Categorie? categorie;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = ctrl.text.trim().toLowerCase();
    final rez = probleme.where((p) {
      final okText = q.isEmpty || '${p.titlu} ${p.descriere}'.toLowerCase().contains(q);
      return okText &&
          (urgenta == null || p.urgenta == urgenta) &&
          (categorie == null || p.categorie == categorie);
    }).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 120), children: [
      const Text('Căutare', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)),
      const SizedBox(height: 14),
      SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          controller: ctrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
              border: InputBorder.none,
              icon: Icon(Icons.search, color: cBrownSoft),
              hintText: 'Cuvinte-cheie…'),
        ),
      ),
      const Text('Urgență'),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        ChoiceChip(label: const Text('Toate'), selected: urgenta == null, onSelected: (_) => setState(() => urgenta = null)),
        for (final u in Urgenta.values)
          ChoiceChip(label: Text(numeUrgenta(u)), selected: urgenta == u, onSelected: (_) => setState(() => urgenta = u)),
      ]),
      const SizedBox(height: 10),
      const Text('Categorie'),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        ChoiceChip(label: const Text('Toate'), selected: categorie == null, onSelected: (_) => setState(() => categorie = null)),
        for (final c in categorii)
          ChoiceChip(label: Text(c.nume), selected: categorie == c, onSelected: (_) => setState(() => categorie = c)),
      ]),
      const SizedBox(height: 16),
      if (rez.isEmpty)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Nu s-au găsit probleme pentru căutarea ta.')))
      else
        for (final p in rez)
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
}
