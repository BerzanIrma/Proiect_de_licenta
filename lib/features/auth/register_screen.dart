import 'package:flutter/material.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_layout.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/auth/widgets/auth_widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _nume = TextEditingController();
  final _email = TextEditingController();
  final _parola = TextEditingController();
  final _confirmare = TextEditingController();
  bool _accept = false;
  bool _seIncarca = false;
  String? _eroare;

  @override
  void dispose() {
    for (final c in [_nume, _email, _parola, _confirmare]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _trimite() async {
    setState(() => _eroare = null);
    if (!_form.currentState!.validate()) return;
    if (!_accept) {
      setState(() => _eroare = 'Trebuie să accepți regulile comunității.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _seIncarca = true);
    final nav = Navigator.of(context);
    final mesageri = ScaffoldMessenger.of(context);
    try {
      final conectat = await AuthScope.of(context)
          .register(nume: _nume.text, email: _email.text, parola: _parola.text);
      if (!conectat) {
        // Serverul cere confirmarea emailului înainte de prima autentificare.
        mesageri.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            content: Text(
              'Contul a fost creat. Deschide emailul trimis la '
              '${_email.text.trim()} și confirmă adresa, apoi autentifică-te.',
            ),
          ),
        );
      }
      // Închidem ecranele de autentificare: fie intră în aplicație, fie se
      // întoarce la login după confirmare.
      nav.popUntil((r) => r.isFirst);
    } on AuthException catch (e) {
      if (mounted) setState(() => _eroare = e.mesaj);
    } finally {
      if (mounted) setState(() => _seIncarca = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      cuInapoi: true,
      eticheta: 'Cont nou',
      titlu: 'Alătură-te comunității',
      centrat: true,
      subtitlu:
          'Găsește soluții pentru problemele din casă și ajută-i pe alții.',
      formular: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                label: 'Nume complet',
                hint: 'Numele și prenumele',
                icon: Icons.person_outline_rounded,
                controller: _nume,
                validator: Validari.nume,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: 16),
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
              const SizedBox(height: 16),
              AuthField(
                label: 'Parolă',
                hint: 'Cel puțin 6 caractere',
                icon: Icons.lock_outline_rounded,
                controller: _parola,
                password: true,
                validator: Validari.parola,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
              ),
              PasswordStrength(controller: _parola),
              const SizedBox(height: 16),
              AuthField(
                label: 'Confirmă parola',
                hint: 'Repetă parola',
                icon: Icons.lock_outline_rounded,
                controller: _confirmare,
                password: true,
                validator: (v) =>
                    v != _parola.text ? 'Parolele nu coincid' : null,
                textInputAction: TextInputAction.done,
                onSubmitted: _trimite,
              ),
              const SizedBox(height: 12),
              BifaAcord(
                bifat: _accept,
                text: 'Accept regulile comunității și înțeleg că sfaturile membrilor nu sunt consultanță profesională.',
                onTap: () => setState(() {
                  _accept = !_accept;
                  if (_accept) _eroare = null;
                }),
              ),
              const SizedBox(height: 14),
              EroareAnimata(_eroare),
              PrimaryButton(
                text: 'Creează contul',
                loading: _seIncarca,
                onPressed: _trimite,
              ),
            ],
          ),
        ),
      ),
      subsol: LinkActiune(
        intrebare: 'Ai deja cont?',
        actiune: 'Autentifică-te',
        onTap: () => Navigator.pop(context),
      ),
    );
  }
}
