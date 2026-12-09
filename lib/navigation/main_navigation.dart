import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../screens/home.dart';
import '../screens/new_problem.dart';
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
            onCauta: () => setState(() => _index = 1),
          ),
          const EcranGol(titlu: 'Căutare'),
          const EcranGol(titlu: 'Salvate'),
          const EcranProfil(),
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
        onTap: () => setState(() => _index = i),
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

/// Profilul e tot gol, dar are butonul de deconectare.
class EcranProfil extends StatelessWidget {
  const EcranProfil({super.key});

  @override
  Widget build(BuildContext context) {
    return EcranGol(titlu: 'Profil', actiuni: [
      IconButton(
        tooltip: 'Deconectare',
        icon: const Icon(Icons.logout),
        onPressed: AuthScope.of(context).logout,
      ),
    ]);
  }
}
