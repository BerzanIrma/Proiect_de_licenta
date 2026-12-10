import 'package:flutter/material.dart';

import 'package:asistenta_casnica/features/acasa/home_screen.dart';
import 'package:asistenta_casnica/features/probleme/new_problem_screen.dart';
import 'package:asistenta_casnica/features/profil/profile_screen.dart';
import 'package:asistenta_casnica/features/salvate/saved_screen.dart';
import 'package:asistenta_casnica/features/cautare/search_screen.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';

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
    final publicata = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const NewProblemScreen()));
    if (!mounted || publicata != true) return;
    // Înapoi pe Acasă, cu lista reîncărcată.
    setState(() {
      _index = 0;
      _versiuneAcasa++;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Problema a fost publicată.')));
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        // Conținutul trece pe sub bara plutitoare; ecranele au spațiu jos.
        extendBody: true,
        // IndexedStack păstrează fiecare ecran în memorie când schimbi fila.
        body: IndexedStack(
          index: _index,
          children: [
            HomeScreen(
              versiune: _versiuneAcasa,
              onCauta: () => _deschideTab(1),
              onProblemaNoua: _problemaNoua,
            ),
            SearchScreen(versiune: _versiuneCautare),
            SavedScreen(versiune: _versiuneSalvate),
            ProfileScreen(versiune: _versiuneProfil),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Container(
            height: 70,
            decoration: BoxDecoration(
              color: cSuprafata,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: cPrimar.withAlpha(40),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                _buton(0, Icons.home_outlined, Icons.home_rounded, 'Acasă'),
                _buton(
                  1,
                  Icons.search_rounded,
                  Icons.search_rounded,
                  'Căutare',
                ),
                _ButonPlus(onTap: _problemaNoua),
                _buton(
                  2,
                  Icons.bookmark_outline_rounded,
                  Icons.bookmark_rounded,
                  'Salvate',
                ),
                _buton(
                  3,
                  Icons.person_outline_rounded,
                  Icons.person_rounded,
                  'Profil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buton(int i, IconData icon, IconData iconActiv, String eticheta) {
    final activ = _index == i;
    final culoare = activ ? cPrimar : cTextFin;
    return Expanded(
      child: Semantics(
        button: true,
        selected: activ,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _deschideTab(i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: EdgeInsets.symmetric(
                  horizontal: activ ? 16 : 0,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: activ ? cPrimarFin : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(activ ? iconActiv : icon, color: culoare, size: 24),
              ),
              const SizedBox(height: 3),
              Text(
                eticheta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: culoare,
                  fontWeight: activ ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Butonul „+” din mijlocul barei: cerc cu gradient, ridicat puțin.
class _ButonPlus extends StatelessWidget {
  final VoidCallback onTap;
  const _ButonPlus({required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Tooltip(
      message: 'Problemă nouă',
      child: Semantics(
        button: true,
        label: 'Problemă nouă',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: gradientAccentCald,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: cAccentCald.withAlpha(100),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.add_rounded,
              color: cPrimarInchis,
              size: 30,
            ),
          ),
        ),
      ),
    ),
  );
}
