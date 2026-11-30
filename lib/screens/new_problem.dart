import 'package:flutter/material.dart';
import '../mock_data.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

const int maxFotografii = 5;

class NewProblemScreen extends StatefulWidget {
  const NewProblemScreen({super.key});
  @override
  State<NewProblemScreen> createState() => _NewProblemScreenState();
}

class _NewProblemScreenState extends State<NewProblemScreen> {
  final titlu = TextEditingController();
  final descriere = TextEditingController();
  Categorie? categorie; // aleasă de utilizator
  Urgenta urgenta = Urgenta.mediu;
  int nrFotografii = 0;

  @override
  void dispose() {
    titlu.dispose();
    descriere.dispose();
    super.dispose();
  }

  Categorie? get sugerata => sugereazaCategorie('${titlu.text} ${descriere.text}');
  Categorie? get finala => categorie ?? sugerata;

  void publica() {
    String? eroare;
    if (titlu.text.trim().length < 5) {
      eroare = 'Titlul trebuie să aibă cel puțin 5 caractere.';
    } else if (descriere.text.trim().length < 20) {
      eroare = 'Descrierea trebuie să aibă cel puțin 20 de caractere.';
    } else if (finala == null) {
      eroare = 'Alege o categorie.';
    }
    if (eroare != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(eroare)));
      return;
    }
    final risc = ['scantei', 'scurtcircuit', 'gaz', 'fum']
        .any((w) => descriere.text.toLowerCase().contains(w));
    probleme.insert(
      0,
      Problema(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        titlu: titlu.text.trim(),
        descriere: descriere.text.trim(),
        categorie: finala!,
        urgenta: urgenta,
        risc: risc || finala!.nume == 'Electricitate',
      ),
    );
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Problema a fost publicată.')));
  }

  @override
  Widget build(BuildContext context) {
    final sim = similare('${titlu.text} ${descriere.text}');
    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(title: const Text('Problemă nouă', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300))),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
          const Text('Titlu', style: TextStyle(color: cBrownSoft)),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: titlu,
              maxLength: 100,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(border: InputBorder.none, counterText: ''),
            ),
          ),
          const Text('Descriere', style: TextStyle(color: cBrownSoft)),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: descriere,
              maxLines: 5,
              maxLength: 2000,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          Row(children: [
            const Icon(Icons.auto_awesome, color: cGold, size: 18),
            const SizedBox(width: 6),
            Text(sugerata != null ? 'Categorie sugerată' : 'Categorie', style: const TextStyle(color: cBrownSoft)),
            const Spacer(),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in categorii)
              ChoiceChip(
                label: Text(c.nume),
                selected: finala == c,
                onSelected: (_) => setState(() => categorie = c),
              ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            const Text('Fotografii', style: TextStyle(color: cBrownSoft)),
            const Spacer(),
            Text('$nrFotografii din $maxFotografii', style: const TextStyle(color: cBrownSoft)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < nrFotografii; i++)
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [cGoldSoft, cOrange]),
                      borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.image_outlined),
                ),
                Positioned(
                  right: -6,
                  top: -6,
                  child: GestureDetector(
                    onTap: () => setState(() => nrFotografii--),
                    child: const CircleAvatar(radius: 11, backgroundColor: Colors.white, child: Icon(Icons.close, size: 14)),
                  ),
                ),
              ]),
            if (nrFotografii < maxFotografii)
              GestureDetector(
                onTap: () => setState(() => nrFotografii++), // aici va intra camera
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                      border: Border.all(color: cBrownSoft),
                      borderRadius: BorderRadius.circular(16)),
                  child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.photo_camera_outlined, color: cBrownSoft),
                    Text('Adaugă', style: TextStyle(fontSize: 12, color: cBrownSoft)),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          const Text('Grad de urgență', style: TextStyle(color: cBrownSoft)),
          const SizedBox(height: 8),
          SegmentedButton<Urgenta>(
            segments: [for (final u in Urgenta.values) ButtonSegment(value: u, label: Text(numeUrgenta(u)))],
            selected: {urgenta},
            onSelectionChanged: (s) => setState(() => urgenta = s.first),
          ),
          const SizedBox(height: 16),
          if (sim.isNotEmpty)
            SoftCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Probleme similare', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                for (final s in sim)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(s.stare == StareProblema.rezolvata ? Icons.check_circle : Icons.help_outline,
                        color: s.stare == StareProblema.rezolvata ? cGreenFg : cBrownSoft),
                    title: Text(s.titlu),
                    trailing: Text('${s.solutii.length} soluții', style: const TextStyle(color: cBrownSoft)),
                  ),
              ]),
            ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: cBrown, minimumSize: const Size.fromHeight(56), shape: const StadiumBorder()),
            onPressed: publica,
            child: const Text('Publică problema', style: TextStyle(fontSize: 16)),
          ),
        ]),
      ),
    );
  }
}
