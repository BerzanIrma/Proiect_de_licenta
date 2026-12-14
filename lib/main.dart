import 'dart:async';

import 'package:flutter/material.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_widgets.dart';
import 'package:asistenta_casnica/features/auth/login_screen.dart';
import 'package:asistenta_casnica/app/main_navigation.dart';
import 'package:asistenta_casnica/features/administrare/admin_navigation.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository_supabase.dart';
import 'package:asistenta_casnica/data/servicii/supabase_conexiune.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (await initializeazaSupabase()) {
    // Nu blocăm pornirea: categoriile din baza de date înlocuiesc lista
    // implicită când vine răspunsul; problemele le citește repository-ul.
    unawaited(verificaConexiuneaSupabase());
    unawaited(incarcaCategoriileDinServer());
  }
  final auth = AuthService()..init();
  runApp(App(auth: auth));
}

class App extends StatelessWidget {
  final AuthService auth;
  const App({super.key, required this.auth});

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      auth: auth,
      child: MaterialApp(
        title: 'Asistență casnică',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AuthGate(),
      ),
    );
  }
}

/// Arată ecranul de login sau aplicația, în funcție de sesiune.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    if (!auth.initializat) {
      return const GradientBackground(
        child: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(size: 88),
                SizedBox(height: 18),
                Text(
                  'Asistență casnică',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 4),
                Text(
                  'Comunitatea care repară',
                  style: TextStyle(color: cTextFin),
                ),
              ],
            ),
          ),
        ),
      );
    }
    // Interfața se alege după rolul citit din „profiluri” la autentificare
    // sau la pornire. Dacă rolul nu a putut fi citit, nu arătăm niciuna.
    final u = auth.utilizator;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: switch (u) {
        null => const LoginScreen(key: ValueKey('login')),
        Utilizator(rolConfirmat: false) => const EcranRolNeconfirmat(
          key: ValueKey('rol_neconfirmat'),
        ),
        Utilizator(esteAdministrator: true) => const AdminNavigation(
          key: ValueKey('admin'),
        ),
        _ => const MainNavigation(key: ValueKey('app')),
      },
    );
  }
}

/// Rolul contului nu a putut fi citit din baza de date (ex. fără internet):
/// nu știm ce interfață să arătăm, deci cerem reîncercarea.
class EcranRolNeconfirmat extends StatefulWidget {
  const EcranRolNeconfirmat({super.key});

  @override
  State<EcranRolNeconfirmat> createState() => _EcranRolNeconfirmatState();
}

class _EcranRolNeconfirmatState extends State<EcranRolNeconfirmat> {
  bool _lucreaza = false;

  Future<void> _reincearca() async {
    setState(() => _lucreaza = true);
    final ok = await AuthScope.of(context).reverificaRolul();
    if (!mounted) return;
    setState(() => _lucreaza = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tot nu am putut verifica tipul contului.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => GradientBackground(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 56, color: cTextFin),
                const SizedBox(height: 16),
                const Text(
                  'Nu am putut verifica tipul contului.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Verifică internetul și încearcă din nou.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cTextFin),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  key: const Key('reincearca_rol'),
                  onPressed: _lucreaza ? null : _reincearca,
                  style: FilledButton.styleFrom(backgroundColor: cPrimar),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reîncearcă'),
                ),
                TextButton(
                  onPressed: _lucreaza ? null : AuthScope.of(context).logout,
                  child: const Text(
                    'Ieși din cont',
                    style: TextStyle(color: cText),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
