import 'package:flutter/material.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_layout.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_widgets.dart';
import 'package:asistenta_casnica/features/auth/forgot_password_screen.dart';
import 'package:asistenta_casnica/features/auth/register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _parola = TextEditingController();
  bool _seIncarca = false;
  String? _eroare;

  @override
  void dispose() {
    _email.dispose();
    _parola.dispose();
    super.dispose();
  }

  Future<void> _trimite() async {
    setState(() => _eroare = null);
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _seIncarca = true);
    try {
      await AuthScope.of(context)
          .login(email: _email.text, parola: _parola.text);
    } on AuthException catch (e) {
      if (mounted) setState(() => _eroare = e.mesaj);
    } finally {
      if (mounted) setState(() => _seIncarca = false);
    }
  }

  void _deschide(Widget ecran) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ecran));

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      eticheta: 'Bine ai revenit',
      titlu: 'Intră în contul tău',
      centrat: true,
      subtitlu: 'Problemele din casă se rezolvă mai ușor împreună.',
      formular: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                label: 'Email',
                hint: 'nume@exemplu.md',
                icon: Icons.mail_outline_rounded,
                controller: _email,
                validator: Validari.email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
              ),
              const SizedBox(height: 18),
              AuthField(
                label: 'Parolă',
                hint: 'Parola ta',
                icon: Icons.lock_outline_rounded,
                controller: _parola,
                password: true,
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Introdu parola' : null,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: _trimite,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _deschide(
                    ForgotPasswordScreen(emailInitial: _email.text),
                  ),
                  style: TextButton.styleFrom(foregroundColor: cTextFin),
                  child: const Text('Ai uitat parola?'),
                ),
              ),
              const SizedBox(height: 4),
              EroareAnimata(_eroare),
              PrimaryButton(
                text: 'Autentificare',
                loading: _seIncarca,
                onPressed: _trimite,
              ),
            ],
          ),
        ),
      ),
      subsol: LinkActiune(
        intrebare: 'Nu ai cont?',
        actiune: 'Creează unul',
        onTap: () => _deschide(const RegisterScreen()),
      ),
    );
  }
}
