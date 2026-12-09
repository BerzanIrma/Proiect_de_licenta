import 'package:flutter/material.dart';

import '../screens/home.dart';
import '../screens/new_problem.dart';
import '../screens/profile.dart';
import '../screens/saved.dart';
import '../screens/search.dart';
import '../theme.dart';
import '../widgets.dart';

/// Navigarea principală
class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _index = 0;
  int _versiuneAcasa = 0; // crește ca Acasă să-și reîncarce lista
  // Cresc la fiecare deschidere a tabului, ca ecranul să se reîncarce.
  int _versiuneCautare = 0;
  int _versiuneSalvate = 0;
  int _versiuneProfil = 0;

  void _deschideTab(int i) => setState(() {
        _index = i;
        // Datele se pot schimba din alte ecrane (ex. o problemă salvată).
        switch (i) {
          case 1:
            _versiuneCautare++;
          case 2:
            _versiuneSalvate++;
          case 3:
            _versiuneProfil++;
        }
      });

  Future<void> _problemaNoua() async {
    final publicata = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => const NewProblemScreen(),
    ));
    if (!mounted || publicata != true) return;
    // Înapoi pe Acasă, cu lista reîncărcată.
    setState(() {
      _index = 0;
      _versiuneAcasa++;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Problema a fost publicată.')));
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        // IndexedStack păstrează fiecare ecran în memorie când schimbi fila.
        body: IndexedStack(index: _index, children: [
          HomeScreen(
            versiune: _versiuneAcasa,
            onCauta: () => _deschideTab(1),
          ),
          SearchScreen(versiune: _versiuneCautare),
          SavedScreen(versiune: _versiuneSalvate),
          ProfileScreen(versiune: _versiuneProfil),
        ]),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Problemă nouă',
          onPressed: _problemaNoua,
          backgroundColor: cGold,
          foregroundColor: cBrown,
          shape: const CircleBorder(),
          child: const Icon(Icons.add, size: 30),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: BottomAppBar(
          color: cCream,
          shape: const CircularNotchedRectangle(),
          notchMargin: 8,
          padding: EdgeInsets.zero,
          child: Row(children: [
            _buton(0, Icons.home_outlined, Icons.home, 'Acasă'),
            _buton(1, Icons.search, Icons.search, 'Căutare'),
            const SizedBox(width: 72), // locul butonului +
            _buton(2, Icons.bookmark_outline, Icons.bookmark, 'Salvate'),
            _buton(3, Icons.person_outline, Icons.person, 'Profil'),
          ]),
        ),
      ),
    );
  }

  Widget _buton(int i, IconData icon, IconData iconActiv, String eticheta) {
    final activ = _index == i;
    final culoare = activ ? cBrown : cBrownSoft;
    return Expanded(
      child: InkWell(
        onTap: () => _deschideTab(i),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(activ ? iconActiv : icon, color: culoare),
          const SizedBox(height: 2),
          Text(eticheta,
              style: TextStyle(
                  fontSize: 12,
                  color: culoare,
                  fontWeight: activ ? FontWeight.w600 : FontWeight.normal)),
        ]),
      ),
    );
  }
}

/// Ecran gol, doar cu titlu. Îl umplem în pașii următori.
class EcranGol extends StatelessWidget {
  final String titlu;
  final bool cuInapoi;
  final List<Widget> actiuni;
  const EcranGol({super.key, required this.titlu, this.cuInapoi = false, this.actiuni = const []});

  @override
  Widget build(BuildContext context) {
    final ecran = Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: cuInapoi,
        title: Text(titlu, style: const TextStyle(fontWeight: FontWeight.w600)),
        actions: actiuni,
      ),
      body: const SizedBox.expand(),
    );
    // Ecranele deschise separat (nu din bara de jos) au nevoie de fundalul lor.
    return cuInapoi ? GradientBackground(child: ecran) : ecran;
  }
}

