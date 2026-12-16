import 'package:flutter/material.dart';

import 'package:asistenta_casnica/data/repositories/mesaje_repository.dart';
import 'package:asistenta_casnica/features/acasa/home_screen.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/notificari/mesaje_necitite.dart';
import 'package:asistenta_casnica/features/probleme/new_problem_screen.dart';
import 'package:asistenta_casnica/features/profil/profile_screen.dart';
import 'package:asistenta_casnica/features/salvate/saved_screen.dart';
import 'package:asistenta_casnica/features/cautare/search_screen.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/bara_navigare.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Navigarea principală
class MainNavigation extends StatefulWidget {
  /// Mesajele de sistem (implicit: Supabase sau local); pentru teste.
  final MesajeRepository? mesaje;
  const MainNavigation({super.key, this.mesaje});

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

  /// Numărul de notificări necitite (insigna clopoțelului din ecranele
  /// principale, prin [MesajeScope]).
  late final MesajeNecitite _mesaje = MesajeNecitite(repository: widget.mesaje);
  late final AppLifecycleListener _ciclu;
  String? _idUtilizator;

  Future<void> _actualizeazaMesaje() => _mesaje.actualizeaza(_idUtilizator);

  @override
  void initState() {
    super.initState();
    // La revenirea aplicației în prim-plan.
    _ciclu = AppLifecycleListener(onResume: _actualizeazaMesaje);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // La pornire și când se schimbă utilizatorul conectat.
    final id = AuthScope.of(context).utilizator?.id;
    if (id != _idUtilizator) {
      _idUtilizator = id;
      _actualizeazaMesaje();
    }
  }

  @override
  void dispose() {
    _ciclu.dispose();
    _mesaje.dispose();
    super.dispose();
  }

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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.t.problemaPublicata)));
  }

  @override
  Widget build(BuildContext context) {
    return MesajeScope(
      mesaje: _mesaje,
      child: GradientBackground(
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
          bottomNavigationBar: BaraNavigare(
            children: [
              _buton(
                0,
                Icons.home_outlined,
                Icons.home_rounded,
                context.t.navAcasa,
              ),
              _buton(
                1,
                Icons.search_rounded,
                Icons.search_rounded,
                context.t.navCautare,
              ),
              _ButonPlus(onTap: _problemaNoua),
              _buton(
                2,
                Icons.bookmark_outline_rounded,
                Icons.bookmark_rounded,
                context.t.navSalvate,
              ),
              _buton(
                3,
                Icons.person_outline_rounded,
                Icons.person_rounded,
                context.t.navProfil,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buton(int i, IconData icon, IconData iconActiv, String eticheta) =>
      ButonNavigare(
        activ: _index == i,
        icon: icon,
        iconActiv: iconActiv,
        eticheta: eticheta,
        onTap: () => _deschideTab(i),
      );
}

/// Butonul „+” din mijlocul barei: cerc cu gradient, ridicat puțin.
class _ButonPlus extends StatelessWidget {
  final VoidCallback onTap;
  const _ButonPlus({required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Tooltip(
      message: context.t.problemaNoua,
      child: Semantics(
        button: true,
        label: context.t.problemaNoua,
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
