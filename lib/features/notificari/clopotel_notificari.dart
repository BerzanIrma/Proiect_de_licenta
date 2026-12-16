import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/notificari/mesaje_necitite.dart';
import 'package:asistenta_casnica/features/notificari/notificari_screen.dart';

/// Textul insignei: numărul exact până la 99, apoi „99+”.
String textInsigna(int necitite) => necitite > 99 ? '99+' : '$necitite';

/// Clopoțelul din bara de sus a ecranelor principale, cu insigna roșie a
/// notificărilor necitite (ascunsă la 0). Vizitatorul nu îl vede. Pe
/// ecranele utilizatorului apare doar pentru utilizatorul obișnuit; în
/// interfața de administrare ([pentruAdministrator]) doar pentru
/// administrator (notificările raportare_noua).
class ClopotelNotificari extends StatelessWidget {
  /// Pe antetul auriu de pe Acasă: într-un cerc semitransparent.
  final bool cerc;

  /// În antetul paginilor de administrare.
  final bool pentruAdministrator;

  /// Culoarea iconiței (implicit: textul obișnuit).
  final Color? culoare;
  const ClopotelNotificari({
    super.key,
    this.cerc = false,
    this.pentruAdministrator = false,
    this.culoare,
  });

  @override
  Widget build(BuildContext context) {
    final u = context
        .dependOnInheritedWidgetOfExactType<AuthScope>()
        ?.notifier
        ?.utilizator;
    if (u == null || u.esteAdministrator != pentruAdministrator) {
      return const SizedBox.shrink();
    }
    final mesaje = MesajeScope.maybeOf(context);
    final n = mesaje?.numar ?? 0;
    final t = context.t;
    final buton = Semantics(
      label: n > 0
          ? '${t.notificariTitlu}, ${t.notificariNecitite(n)}'
          : t.notificariTitlu,
      excludeSemantics: true,
      button: true,
      child: IconButton(
        key: const Key('clopotel_notificari'),
        tooltip: t.notificariTitlu,
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => NotificariScreen(
                repository: mesaje?.repository,
                laSchimbare: () => mesaje?.actualizeaza(u.id),
                laRaportareNoua: mesaje?.laRaportareNoua,
              ),
            ),
          );
          await mesaje?.actualizeaza(u.id);
        },
        icon: Badge(
          isLabelVisible: n > 0,
          backgroundColor: cRisc,
          label: Text(textInsigna(n), key: const Key('insigna_notificari')),
          child: Icon(
            n > 0
                ? Icons.notifications_rounded
                : Icons.notifications_none_rounded,
            color: culoare ?? (cerc ? cPeGradient : cText),
          ),
        ),
      ),
    );
    if (!cerc) return buton;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: Color(0x26FFFFFF),
          shape: BoxShape.circle,
        ),
        child: Center(child: buton),
      ),
    );
  }
}
