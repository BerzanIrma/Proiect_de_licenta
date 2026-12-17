import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_widgets.dart';
import 'package:asistenta_casnica/features/auth/login_screen.dart';
import 'package:asistenta_casnica/app/main_navigation.dart';
import 'package:asistenta_casnica/features/administrare/admin_navigation.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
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
  // Aspectul ales se citește înainte de primul ecran (fără clipire în
  // tema greșită). E local și rapid; la o eroare rămâne „Ca sistemul”.
  await temaAplicatie.incarca();
  runApp(App(auth: auth));
}

class App extends StatefulWidget {
  final AuthService auth;

  /// Aspectul aplicației; implicit cel salvat pe telefon.
  final ControlerTema? tema;
  const App({super.key, required this.auth, this.tema});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  ControlerTema get _tema => widget.tema ?? temaAplicatie;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tema.addListener(_schimbaAspectul);
    _aplicaPaleta();
  }

  @override
  void dispose() {
    _tema.removeListener(_schimbaAspectul);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// „Ca sistemul”: telefonul a trecut pe luminos sau întunecat.
  @override
  void didChangePlatformBrightness() => _schimbaAspectul();

  void _schimbaAspectul() {
    if (!mounted) return;
    if (_aplicaPaleta()) {
      setState(() {});
      reconstruiesteTot(context);
    }
  }

  /// Alege paleta după aspectul ales și telefon; true dacă s-a schimbat.
  bool _aplicaPaleta() {
    final noua = _tema.paletaPentru(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
    if (identical(noua, paleta)) return false;
    paleta = noua;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    return AuthScope(
      auth: auth,
      // Limba interfeței vine din AuthService (profilul sau dispozitivul);
      // la schimbarea ei, aplicația se redesenează în noua limbă.
      child: ListenableBuilder(
        listenable: auth,
        builder: (context, _) => MaterialApp(
          onGenerateTitle: (context) => context.t.numeAplicatie,
          debugShowCheckedModeBanner: false,
          // Tema Material urmează paleta aleasă mai sus; fără animație,
          // ca ecranele și componentele să se schimbe în același cadru.
          theme: buildTheme(paleta),
          themeAnimationDuration: Duration.zero,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: stilBaraSistem(paleta),
            child: child ?? const SizedBox.shrink(),
          ),
          locale: auth.limba.locale,
          supportedLocales: Texte.supportedLocales,
          localizationsDelegates: Texte.localizationsDelegates,
          home: const AuthGate(),
        ),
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
      return GradientBackground(
        child: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(size: 88),
                SizedBox(height: 18),
                Text(
                  context.t.numeAplicatie,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 4),
                Text(
                  context.t.sloganAplicatie,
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.t.rolNeverificatDinNou)));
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
                Icon(Icons.cloud_off_outlined, size: 56, color: cTextFin),
                const SizedBox(height: 16),
                Text(
                  context.t.rolNeverificatTitlu,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  context.t.rolNeverificatDetaliu,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cTextFin),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  key: const Key('reincearca_rol'),
                  onPressed: _lucreaza ? null : _reincearca,
                  style: FilledButton.styleFrom(backgroundColor: cPrimar),
                  icon: const Icon(Icons.refresh),
                  label: Text(context.t.butonReincearca),
                ),
                TextButton(
                  onPressed: _lucreaza ? null : AuthScope.of(context).logout,
                  child: Text(
                    context.t.butonIesiDinCont,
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
