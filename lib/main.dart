import 'package:flutter/material.dart';
import 'auth/auth_service.dart';
import 'auth/auth_widgets.dart';
import 'auth/login_screen.dart';
import 'theme.dart';
import 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AppLogo(size: 88),
              SizedBox(height: 18),
              Text('Asistență casnică',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('Comunitatea care repară', style: TextStyle(color: cBrownSoft)),
            ]),
          ),
        ),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: auth.autentificat
          ? const _AcasaTemporar(key: ValueKey('app'))
          : const LoginScreen(key: ValueKey('login')),
    );
  }
}

/// Ecran temporar după autentificare — îl înlocuim la pasul următor
/// cu navigația completă (Acasă, Căutare, Salvate, Profil).
class _AcasaTemporar extends StatelessWidget {
  const _AcasaTemporar({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final u = auth.utilizator;
    // În timpul animației de ieșire (după deconectare) utilizatorul e deja null.
    if (u == null) return const SizedBox.shrink();
    return GradientBackground(
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Bună ziua', style: TextStyle(color: cBrownSoft, fontSize: 16)),
                const SizedBox(height: 6),
                Text(u.nume,
                    style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w300)),
                const SizedBox(height: 24),
                SoftCard(
                  child: Row(children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: cGold,
                      child: Text(u.initiale,
                          style: const TextStyle(
                              color: cBrown, fontSize: 20, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Autentificare reușită',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                        Text(u.email, style: const TextStyle(color: cBrownSoft)),
                      ]),
                    ),
                  ]),
                ),
                const Spacer(),
                SoftCard(
                  onTap: auth.logout,
                  child: const Row(children: [
                    Icon(Icons.logout, color: cBrownSoft),
                    SizedBox(width: 10),
                    Text('Deconectare'),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
