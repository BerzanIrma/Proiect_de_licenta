import 'dart:async';

import 'package:flutter/material.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_widgets.dart';
import 'package:asistenta_casnica/features/auth/login_screen.dart';
import 'package:asistenta_casnica/app/main_navigation.dart';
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
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: auth.autentificat
          ? const MainNavigation(key: ValueKey('app'))
          : const LoginScreen(key: ValueKey('login')),
    );
  }
}
