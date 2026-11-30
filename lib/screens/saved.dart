import 'package:flutter/material.dart';
import '../mock_data.dart';
import '../widgets.dart';
import 'detail.dart';

class SavedScreen extends StatefulWidget {
  final VoidCallback onChanged;
  const SavedScreen({super.key, required this.onChanged});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  @override
  Widget build(BuildContext context) {
    final lista = probleme.where((p) => p.salvata).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 120), children: [
      const Text('Salvate', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)),
      const SizedBox(height: 14),
      if (lista.isEmpty)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Nu ai salvat nicio publicație încă.')))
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
}
