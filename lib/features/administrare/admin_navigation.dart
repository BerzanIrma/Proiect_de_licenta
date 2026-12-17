import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/bara_navigare.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/mesaje_repository.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/notificari/mesaje_necitite.dart';
import 'package:asistenta_casnica/features/administrare/continut_screen.dart';
import 'package:asistenta_casnica/features/administrare/gestionare_screen.dart';
import 'package:asistenta_casnica/features/administrare/panou_screen.dart';
import 'package:asistenta_casnica/features/administrare/profil_admin_screen.dart';
import 'package:asistenta_casnica/features/administrare/raportari_screen.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// Navigarea administratorului: Panou (pagina principală), Raportări,
/// Conținut, Gestionare, Profil. Fără butonul „+”, Salvate, puncte sau evaluări:
/// administratorul nu ajunge la ecranele utilizatorului.
class AdminNavigation extends StatefulWidget {
  final AdministrareRepository? repo;

  /// Notificările (implicit: Supabase sau local); pentru teste.
  final MesajeRepository? mesaje;
  const AdminNavigation({super.key, this.repo, this.mesaje});

  @override
  State<AdminNavigation> createState() => _AdminNavigationState();
}

class _AdminNavigationState extends State<AdminNavigation> {
  late final AdministrareRepository _repo =
      widget.repo ?? AdministrareRepository();
  int _index = 0;
  static const _filaRaportari = 1;
  final _versiuni = [0, 0, 0, 0, 0];
  int _nerezolvate = 0;

  /// Notificările necitite ale administratorului (raportări noi), pentru
  /// clopoțelul din antet; apăsarea uneia deschide fila Raportări.
  late final MesajeNecitite _mesaje = MesajeNecitite(repository: widget.mesaje)
    ..laRaportareNoua = () => _deschideTab(_filaRaportari);
  late final AppLifecycleListener _ciclu;
  String? _idUtilizator;

  Future<void> _actualizeazaMesaje() => _mesaje.actualizeaza(_idUtilizator);

  @override
  void initState() {
    super.initState();
    _ciclu = AppLifecycleListener(onResume: _actualizeazaMesaje);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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

  void _deschideTab(int i) {
    if (!mounted) return;
    setState(() {
      _index = i;
      _versiuni[i]++; // datele se pot schimba din altă filă
    });
  }

  @override
  Widget build(BuildContext context) => MesajeScope(
    mesaje: _mesaje,
    child: GradientBackground(
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _index,
          children: [
            PanouScreen(
              repo: _repo,
              versiune: _versiuni[0],
              onDeschideRaportari: () => _deschideTab(_filaRaportari),
            ),
            RaportariScreen(
              repo: _repo,
              versiune: _versiuni[1],
              onNerezolvate: (n) {
                if (mounted && n != _nerezolvate) {
                  setState(() => _nerezolvate = n);
                }
              },
            ),
            ContinutScreen(repo: _repo, versiune: _versiuni[2]),
            GestionareScreen(repo: _repo, versiune: _versiuni[3]),
            const ProfilAdminScreen(),
          ],
        ),
        bottomNavigationBar: BaraNavigare(
          children: [
            _buton(
              0,
              Icons.space_dashboard_outlined,
              Icons.space_dashboard_rounded,
              context.t.adminPanou,
            ),
            _buton(
              _filaRaportari,
              Icons.flag_outlined,
              Icons.flag_rounded,
              context.t.adminRaportari,
              insigna: _nerezolvate,
            ),
            _buton(
              2,
              Icons.search_rounded,
              Icons.search_rounded,
              context.t.adminContinut,
            ),
            _buton(
              3,
              Icons.tune_outlined,
              Icons.tune_rounded,
              context.t.adminGestionare,
            ),
            _buton(
              4,
              Icons.person_outline_rounded,
              Icons.person_rounded,
              context.t.navProfil,
            ),
          ],
        ),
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
