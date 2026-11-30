import 'package:flutter/material.dart';
import '../theme.dart';
import 'auth_layout.dart';
import 'auth_service.dart';
import 'auth_widgets.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String emailInitial;
  const ForgotPasswordScreen({super.key, this.emailInitial = ''});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.emailInitial);
  bool _seIncarca = false;
  bool _trimis = false;
  String? _eroare;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _trimite() async {
    setState(() => _eroare = null);
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _seIncarca = true);
    try {
      await AuthScope.of(context).resetPassword(_email.text);
      if (mounted) setState(() => _trimis = true);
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
      eticheta: 'Resetare parolă',
      titlu: 'Ai uitat parola?',
      centrat: true,
      // După trimitere, cardul de confirmare are propria iconiță și propriul text.
      ilustratie: _trimis ? null : const _IconitaCheie(),
      subtitlu: _trimis
          ? null
          : 'Se întâmplă. Introdu emailul contului și îți trimitem un link pentru o parolă nouă.',
      formular: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _trimis ? _confirmare() : _formular(),
      ),
      subsol: _trimis
          ? null
          : LinkActiune(
              intrebare: 'Ți-ai amintit parola?',
              actiune: 'Autentifică-te',
              onTap: () => Navigator.pop(context),
            ),
    );
  }

  Widget _formular() => Form(
        key: _form,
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
              textInputAction: TextInputAction.done,
              onSubmitted: _trimite,
            ),
            const SizedBox(height: 20),
            EroareAnimata(_eroare),
            PrimaryButton(
              text: 'Trimite linkul',
              icon: Icons.send_rounded,
              loading: _seIncarca,
              onPressed: _trimite,
            ),
          ],
        ),
      );

  Widget _confirmare() => Column(
        key: const ValueKey('trimis'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 450),
              curve: Curves.elasticOut,
              builder: (context, s, child) => Transform.scale(scale: s, child: child),
              child: Container(
                width: 76,
                height: 76,
                decoration: const BoxDecoration(color: cGreenBg, shape: BoxShape.circle),
                child: const Icon(Icons.mark_email_read_outlined, color: cGreenFg, size: 36),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text('Verifică-ți emailul',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(
            'Dacă există un cont pentru ${_email.text.trim()}, vei primi un link de resetare.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: cBrownSoft, height: 1.45),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            text: 'Înapoi la autentificare',
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => setState(() => _trimis = false),
            style: TextButton.styleFrom(foregroundColor: cBrownSoft),
            child: const Text('Folosește alt email'),
          ),
        ],
      );
}

/// Cercul auriu cu o cheie, afișat deasupra titlului.
class _IconitaCheie extends StatelessWidget {
  const _IconitaCheie();

  @override
  Widget build(BuildContext context) => Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cGoldSoft, cGold],
          ),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(color: cGoldDeep.withAlpha(80), blurRadius: 24, offset: const Offset(0, 10)),
          ],
        ),
        child: const Icon(Icons.key_rounded, color: cBrown, size: 38),
      );
}
