import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  // date de test; vor veni din baza de date
  static const puncte = 1240;
  static const urmatorulNivel = 1500;

  Widget _stat(String n, String l) => Expanded(
        child: SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            Text(n, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
            Text(l, style: const TextStyle(color: cBrownSoft, fontSize: 13)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 120), children: [
      const Text('Profil', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300)),
      const SizedBox(height: 14),
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CircleAvatar(radius: 32, backgroundColor: cGold, child: Text('ER', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600))),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Elena Rusu', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                Text('Membră din ianuarie 2026', style: TextStyle(color: cBrownSoft)),
                SizedBox(height: 6),
                Pill('Silver'),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          const Row(children: [
            Text('Reputație'),
            Spacer(),
            Text('$puncte / $urmatorulNivel puncte', style: TextStyle(color: cBrownSoft)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: const LinearProgressIndicator(
                value: puncte / urmatorulNivel, minHeight: 8, color: cGold, backgroundColor: Color(0xFFEADFCB)),
          ),
        ]),
      ),
      Row(children: [
        _stat('12', 'Probleme'),
        const SizedBox(width: 10),
        _stat('38', 'Soluții'),
        const SizedBox(width: 10),
        _stat('126', 'Evaluări 4–5'),
      ]),
      SoftCard(
        child: Row(children: [
          const Text('Recompense'),
          const Spacer(),
          for (final i in [Icons.check, Icons.star_border, Icons.water_drop_outlined, Icons.lock_outline])
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: CircleAvatar(backgroundColor: cGoldSoft, child: Icon(i, color: cBrown)),
            ),
        ]),
      ),
      SoftCard(
        onTap: () {},
        child: const Row(children: [
          Icon(Icons.logout, color: cBrownSoft),
          SizedBox(width: 10),
          Text('Deconectare'),
        ]),
      ),
    ]);
  }
}
