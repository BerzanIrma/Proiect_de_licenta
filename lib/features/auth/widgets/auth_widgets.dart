import 'package:flutter/material.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

// Piesele vizuale folosite de ecranele de autentificare.
// Scheletul ecranului (fundal, antet, card) este în auth_layout.dart.

/// Etichetă mică deasupra câmpului (ca „Titlu" / „Descriere" din machete).
class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        color: cTextFin,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}

class AuthField extends StatelessWidget {
  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool password;
  final VoidCallback? onSubmitted;

  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.password = false,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label),
      password
          ? _PasswordInput(
              controller: controller,
              hint: hint,
              validator: validator,
              textInputAction: textInputAction,
              autofillHints: autofillHints,
              onSubmitted: onSubmitted,
            )
          : TextFormField(
              controller: controller,
              validator: validator,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              autofillHints: autofillHints,
              onFieldSubmitted: (_) => onSubmitted?.call(),
              style: TextStyle(fontSize: 16, color: cText),
              decoration: InputDecoration(
                hintText: hint,
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 18, right: 8),
                  child: Icon(icon),
                ),
              ),
            ),
    ],
  );
}

class _PasswordInput extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final VoidCallback? onSubmitted;
  const _PasswordInput({
    required this.controller,
    required this.hint,
    this.validator,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
  });
  @override
  State<_PasswordInput> createState() => _PasswordInputState();
}

class _PasswordInputState extends State<_PasswordInput> {
  bool ascunsa = true;
  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    validator: widget.validator,
    obscureText: ascunsa,
    textInputAction: widget.textInputAction,
    autofillHints: widget.autofillHints,
    onFieldSubmitted: (_) => widget.onSubmitted?.call(),
    style: TextStyle(fontSize: 16, color: cText),
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: Padding(
        padding: EdgeInsets.only(left: 18, right: 8),
        child: Icon(Icons.lock_outline_rounded),
      ),
      suffixIcon: Padding(
        padding: EdgeInsets.only(right: 8),
        child: IconButton(
          tooltip: ascunsa ? context.t.parolaArata : context.t.parolaAscunde,
          icon: Icon(
            ascunsa ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => ascunsa = !ascunsa),
        ),
      ),
    ),
  );
}

/// Indicator sub câmpul de parolă: patru liniuțe care se colorează
/// pe măsură ce parola devine mai sigură.
class PasswordStrength extends StatelessWidget {
  final TextEditingController controller;
  const PasswordStrength({super.key, required this.controller});

  static int scor(String p) {
    if (p.isEmpty) return 0;
    var s = 0;
    if (p.length >= 6) s++;
    if (p.length >= 10) s++;
    if (RegExp(r'\d').hasMatch(p)) s++;
    if (RegExp(r'[A-Z]').hasMatch(p) || RegExp(r'[^A-Za-z0-9]').hasMatch(p)) {
      s++;
    }
    return s == 0 ? 1 : s;
  }

  static List<String> _etichete(Texte t) => [
    '',
    t.parolaSlaba,
    t.parolaAcceptabila,
    t.parolaBuna,
    t.parolaPuternica,
  ];
  // Getter: culorile temei curente, nu cele de la prima folosire.
  static List<Color> get _culori => [
    cTextFin,
    cRisc,
    cPortocaliu,
    cStea,
    cVerde,
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final s = scor(controller.text);
      return AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: s == 0
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: Row(
                  children: [
                    for (var i = 1; i <= 4; i++) ...[
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          height: 5,
                          decoration: BoxDecoration(
                            color: i <= s ? _culori[s] : cTextFin.withAlpha(45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      if (i < 4) const SizedBox(width: 6),
                    ],
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 84,
                      child: Text(
                        _etichete(context.t)[s],
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: _culori[s],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      );
    },
  );
}

/// Butonul maro mare cu săgeată în cerc (ca „Publică problema").
class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData icon;
  const PrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.loading = false,
    this.icon = Icons.arrow_forward_rounded,
  });

  @override
  Widget build(BuildContext context) => Container(
    height: 64,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(32),
      boxShadow: [
        BoxShadow(
          color: cPrimar.withAlpha(80),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Material(
      borderRadius: BorderRadius.circular(32),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        // Maro, ca la început; cercul auriu poartă săgeata.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              cPrimar,
              paleta.intunecata ? cAuriuInchis : const Color(0xFF654A35),
            ],
          ),
        ),
        child: InkWell(
          onTap: loading ? null : onPressed,
          child: Padding(
            padding: const EdgeInsets.only(left: 26, right: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: cPePrimar,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: cAccentCald,
                    shape: BoxShape.circle,
                  ),
                  child: loading
                      ? Padding(
                          padding: EdgeInsets.all(14),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cPeGradient,
                          ),
                        )
                      : Icon(icon, color: cPeGradient),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Rândul de la final, ex. „Nu ai cont? Creează unul".
class LinkActiune extends StatelessWidget {
  final String intrebare;
  final String actiune;
  final VoidCallback onTap;
  const LinkActiune({
    super.key,
    required this.intrebare,
    required this.actiune,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(intrebare, style: TextStyle(color: cTextFin, fontSize: 15)),
      TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: cText),
        child: Text(
          actiune,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            decoration: TextDecoration.underline,
            decorationColor: cPrimar,
            decorationThickness: 2,
          ),
        ),
      ),
    ],
  );
}

/// Banner roz cu eroare (același stil ca avertismentul „Recomandăm un specialist").
class ErrorBanner extends StatelessWidget {
  final String mesaj;
  const ErrorBanner(this.mesaj, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: cRiscFundal,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(Icons.warning_amber_rounded, color: cRisc, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(mesaj, style: TextStyle(color: cRisc, fontSize: 14)),
        ),
      ],
    ),
  );
}

/// Eroarea apare și dispare lin, fără să „sară" restul formularului.
class EroareAnimata extends StatelessWidget {
  final String? mesaj;
  const EroareAnimata(this.mesaj, {super.key});

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
    alignment: Alignment.topCenter,
    child: mesaj == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ErrorBanner(mesaj!),
          ),
  );
}

/// Bifă rotundă cu text, folosită pentru acordul cu regulile.
class BifaAcord extends StatelessWidget {
  final bool bifat;
  final String text;
  final VoidCallback onTap;
  const BifaAcord({
    super.key,
    required this.bifat,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: bifat ? cVerde : cSuprafata,
              border: Border.all(
                color: bifat ? cVerde : cTextFin.withAlpha(120),
                width: 1.5,
              ),
            ),
            child: bifat
                ? Icon(Icons.check_rounded, size: 16, color: cPePrimar)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13.5, height: 1.35),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Apariție lină (se ridică ușor și devine vizibil) când se deschide ecranul.
/// [intarziere] între 0 și 1 — cu cât e mai mare, cu atât pornește mai târziu.
class Intrare extends StatelessWidget {
  final Widget child;
  final double intarziere;
  const Intrare({super.key, required this.child, this.intarziere = 0});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 450 + (intarziere * 400).round()),
    curve: Interval(intarziere * 0.5, 1, curve: Curves.easeOutCubic),
    child: child,
    builder: (context, v, child) => Opacity(
      opacity: v,
      child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
    ),
  );
}

/// Buton rotund de „înapoi" (ca în ecranul „Problemă nouă").
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key});
  @override
  Widget build(BuildContext context) => Material(
    color: cSuprafata,
    shape: const CircleBorder(),
    elevation: 2,
    shadowColor: cPrimar.withAlpha(50),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: () => Navigator.maybePop(context),
      child: SizedBox(
        width: 52,
        height: 52,
        child: Icon(Icons.chevron_left_rounded, color: cText, size: 30),
      ),
    ),
  );
}

/// Sigla aplicației: pătrat rotunjit cu gradient auriu + trusa de unelte.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 76});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: gradientPrimar,
      borderRadius: BorderRadius.circular(size * 0.3),
      boxShadow: [
        BoxShadow(
          color: cAuriuInchis.withAlpha(110),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Icon(
      Icons.home_repair_service_rounded,
      color: cPeGradient,
      size: size * 0.46,
    ),
  );
}

void arataMesaj(BuildContext context, String mesaj) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mesaj)));
}
