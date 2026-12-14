import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/widgets/avatar.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:asistenta_casnica/features/administrare/widgets/admin_ui.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';

/// Profilul administratorului: doar numele, emailul și ieșirea din cont
/// (fără puncte, niveluri sau recompense).
class ProfilAdminScreen extends StatelessWidget {
  const ProfilAdminScreen({super.key});

  Future<void> _iesi(BuildContext context) async {
    final auth = AuthScope.of(context);
    final da = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ieși din cont?'),
        content: const Text('Vei reveni la ecranul de autentificare.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anulează', style: TextStyle(color: cText)),
          ),
          FilledButton(
            key: const Key('confirma_iesire_admin'),
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: cRisc),
            child: const Text('Ieși'),
          ),
        ],
      ),
    );
    if (da == true) await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final u = AuthScope.of(context).utilizator;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: u == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.only(bottom: 120),
              children: [
                AntetAdmin(
                  titlu: 'Profil',
                  subtitlu: 'Contul de administrator',
                  icon: Icons.person_rounded,
                  jos: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          gradient: gradientAccentCald,
                          shape: BoxShape.circle,
                        ),
                        child: AvatarInitiale(
                          nume: u.nume,
                          email: u.email,
                          raza: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.nume,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Pill(
                              'Administrator',
                              bg: cAccentCald,
                              fg: cPrimarInchis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const TitluAdmin('Cont'),
                      _Grup(
                        children: [
                          _Rand(
                            icon: Icons.alternate_email_rounded,
                            eticheta: 'Email',
                            valoare: u.email,
                          ),
                          const _Rand(
                            icon: Icons.verified_user_outlined,
                            eticheta: 'Drepturi',
                            valoare: 'Moderare și restaurare conținut',
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const TitluAdmin('Bune practici'),
                      const _Grup(
                        children: [
                          _Rand(
                            icon: Icons.timer_outlined,
                            eticheta: 'Răspuns',
                            valoare: 'Rezolvă raportările în cel mult 48 h',
                          ),
                          _Rand(
                            icon: Icons.edit_note_rounded,
                            eticheta: 'Motiv',
                            valoare:
                                'Fiecare decizie are un motiv clar, păstrat '
                                'în jurnal',
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        key: const Key('iesire_admin'),
                        onPressed: () => _iesi(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: cRisc,
                          side: const BorderSide(color: cRisc, width: 1.4),
                          minimumSize: const Size.fromHeight(52),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Ieși din cont'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _Grup extends StatelessWidget {
  final List<Widget> children;
  const _Grup({required this.children});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: cSuprafata,
      borderRadius: BorderRadius.circular(22),
      boxShadow: umbraCard(),
    ),
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 64, color: cContur),
          c,
        ],
      ],
    ),
  );
}

class _Rand extends StatelessWidget {
  final IconData icon;
  final String eticheta;
  final String valoare;
  const _Rand({
    required this.icon,
    required this.eticheta,
    required this.valoare,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    child: Row(
      children: [
        IconitaPatrat(icon, latura: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eticheta,
                style: const TextStyle(color: cTextFin, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                valoare,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
