import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class DetailScreen extends StatefulWidget {
  final Problema problema;
  const DetailScreen({super.key, required this.problema});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  final solCtrl = TextEditingController();
  Problema get p => widget.problema;

  @override
  void dispose() {
    solCtrl.dispose();
    super.dispose();
  }

  void msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void adaugaSolutie() {
    final t = solCtrl.text.trim();
    if (t.length < 10) {
      msg('Soluția trebuie să aibă cel puțin 10 caractere.');
      return;
    }
    setState(() {
      p.solutii.add(Solutie('Tu', t));
      solCtrl.clear();
    });
    msg('Soluția a fost publicată.');
  }

  void evalueaza(Solutie s, int v) {
    if (s.evaluareaMea != null) {
      msg('Ai evaluat deja această soluție.');
      return;
    }
    setState(() {
      s.evaluareaMea = v;
      s.suma += v;
      s.nrEvaluari += 1;
    });
  }

  Future<void> raporteaza() async {
    final motive = ['Conținut necorespunzător', 'Informații înșelătoare', 'Sfat nesigur', 'Spam'];
    final m = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: cCream,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Motivul raportării', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
          for (final x in motive) ListTile(title: Text(x), onTap: () => Navigator.pop(context, x)),
        ]),
      ),
    );
    if (m != null) msg('Raportare trimisă administratorului.');
  }

  @override
  Widget build(BuildContext context) {
    final rezolvata = p.stare == StareProblema.rezolvata;
    return GradientBackground(
      child: Scaffold(
        appBar: AppBar(actions: [
          IconButton(
            icon: Icon(p.salvata ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () => setState(() => p.salvata = !p.salvata),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'raporteaza') raporteaza();
              if (v == 'modifica') msg('Modificarea problemei (ecran de dezvoltat).');
              if (v == 'rezolvata') {
                setState(() => p.stare = StareProblema.rezolvata);
                msg('Problema a fost marcată ca rezolvată.');
              }
            },
            itemBuilder: (_) => [
              if (!rezolvata) const PopupMenuItem(value: 'rezolvata', child: Text('Marchează rezolvată')),
              const PopupMenuItem(value: 'modifica', child: Text('Modifică problema')),
              const PopupMenuItem(value: 'raporteaza', child: Text('Raportează')),
            ],
          ),
        ]),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
          Text(p.titlu, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            Pill(p.categorie.nume),
            Pill('Urgență: ${numeUrgenta(p.urgenta)}', bg: cWarnBg, fg: cWarnFg),
            if (rezolvata) const Pill('Soluționată', bg: cGreenBg, fg: cGreenFg),
          ]),
          const SizedBox(height: 14),
          if (p.risc) ...[const RiskBanner(), const SizedBox(height: 14)],
          SoftCard(child: Text(p.descriere, style: const TextStyle(fontSize: 15, height: 1.4))),
          const SizedBox(height: 4),
          Text('Soluții (${p.solutii.length})',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          if (p.solutii.isEmpty)
            const Padding(padding: EdgeInsets.all(12), child: Text('Nicio soluție încă. Fii primul care ajută.')),
          for (final s in p.solutii) _solutie(s),
          const SizedBox(height: 8),
          SoftCard(
            child: Column(children: [
              TextField(
                controller: solCtrl,
                maxLines: 3,
                maxLength: 2000,
                decoration: const InputDecoration(border: InputBorder.none, hintText: 'Propune o soluție…'),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: cBrown),
                  onPressed: adaugaSolutie,
                  child: const Text('Publică soluția'),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _solutie(Solutie s) => SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CircleAvatar(radius: 14, backgroundColor: cGold, child: Icon(Icons.person, size: 16, color: cBrown)),
            const SizedBox(width: 8),
            Text(s.autor, style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            if (s.nrEvaluari > 0)
              Text('★ ${s.medie.toStringAsFixed(1)} (${s.nrEvaluari})',
                  style: const TextStyle(color: cBrownSoft)),
          ]),
          const SizedBox(height: 8),
          Text(s.text, style: const TextStyle(height: 1.4)),
          const SizedBox(height: 8),
          Row(children: [
            Text(s.evaluareaMea == null ? 'Evaluează:' : 'Evaluarea ta:',
                style: const TextStyle(color: cBrownSoft, fontSize: 13)),
            const SizedBox(width: 6),
            for (var i = 1; i <= 5; i++)
              GestureDetector(
                onTap: () => evalueaza(s, i),
                child: Icon(
                  (s.evaluareaMea ?? 0) >= i ? Icons.star : Icons.star_border,
                  color: cGold,
                  size: 26,
                ),
              ),
          ]),
        ]),
      );
}
