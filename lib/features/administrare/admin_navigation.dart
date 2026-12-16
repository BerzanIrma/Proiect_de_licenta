import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/bara_navigare.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/features/administrare/continut_screen.dart';
import 'package:asistenta_casnica/features/administrare/gestionare_screen.dart';
import 'package:asistenta_casnica/features/administrare/profil_admin_screen.dart';
import 'package:asistenta_casnica/features/administrare/raportari_screen.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Navigarea administratorului: Raportări (pagina principală), Conținut,
/// Gestionare, Profil. Fără butonul „+”, Salvate, puncte sau evaluări:
/// administratorul nu ajunge la ecranele utilizatorului.
class AdminNavigation extends StatefulWidget {
  final AdministrareRepository? repo;
  const AdminNavigation({super.key, this.repo});

  @override
  State<AdminNavigation> createState() => _AdminNavigationState();
}

class _AdminNavigationState extends State<AdminNavigation> {
  late final AdministrareRepository _repo =
      widget.repo ?? AdministrareRepository();
  int _index = 0;
  final _versiuni = [0, 0, 0, 0];
  int _nerezolvate = 0;

  void _deschideTab(int i) => setState(() {
    _index = i;
    _versiuni[i]++; // datele se pot schimba din altă filă
  });

  @override
  Widget build(BuildContext context) => GradientBackground(
    child: Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: [
          RaportariScreen(
            repo: _repo,
            versiune: _versiuni[0],
            onNerezolvate: (n) {
              if (mounted && n != _nerezolvate) {
                setState(() => _nerezolvate = n);
              }
            },
          ),
          ContinutScreen(repo: _repo, versiune: _versiuni[1]),
          GestionareScreen(repo: _repo, versiune: _versiuni[2]),
          const ProfilAdminScreen(),
        ],
      ),
      bottomNavigationBar: BaraNavigare(
        children: [
          _buton(
            0,
            Icons.flag_outlined,
            Icons.flag_rounded,
            context.t.adminRaportari,
            insigna: _nerezolvate,
          ),
          _buton(
            1,
            Icons.search_rounded,
            Icons.search_rounded,
            context.t.adminContinut,
          ),
          _buton(
            2,
            Icons.tune_outlined,
            Icons.tune_rounded,
            context.t.adminGestionare,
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
  );

  Widget _buton(
    int i,
    IconData icon,
    IconData iconActiv,
    String eticheta, {
    int insigna = 0,
  }) => ButonNavigare(
    activ: _index == i,
    icon: icon,
    iconActiv: iconActiv,
    eticheta: eticheta,
    insigna: insigna,
    onTap: () => _deschideTab(i),
  );
}
