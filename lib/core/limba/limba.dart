import 'package:flutter/widgets.dart';

import 'package:asistenta_casnica/l10n/generated/texte.dart';

export 'package:asistenta_casnica/l10n/generated/texte.dart';

/// Limbile interfeței. Valorile sunt cele din coloana „profiluri.limba”.
enum Limba {
  ro('Română'),
  ru('Русский');

  /// Numele limbii, scris în limba ei (la fel în ambele interfețe).
  final String nume;
  const Limba(this.nume);

  Locale get locale => Locale(name);

  /// Limba dintr-o valoare citită (baza de date, preferințe); null dacă nu
  /// e una cunoscută.
  static Limba? din(Object? valoare) {
    for (final l in values) {
      if (l.name == valoare) return l;
    }
    return null;
  }
}

/// Limba interfeței în acest moment. O schimbă doar [AuthService] (la
/// pornire, autentificare, ieșire sau din selectorul „Limba / Язык”).
Limba _limbaCurenta = Limba.ro;
Texte _texte = lookupTexte(Limba.ro.locale);

Limba get limbaCurenta => _limbaCurenta;

set limbaCurenta(Limba l) {
  if (l == _limbaCurenta) return;
  _limbaCurenta = l;
  _texte = lookupTexte(l.locale);
}

/// Textele interfeței în limba curentă, pentru codul din afara ecranelor
/// (mesaje de eroare din repository-uri, denumiri de stări). Ecranele
/// folosesc `context.t`, ca să se reconstruiască la schimbarea limbii.
Texte get tx => _texte;

extension TexteContext on BuildContext {
  /// Textele interfeței. Un ecran montat fără sistemul de limbi (ex. în
  /// teste) primește limba curentă.
  Texte get t => Localizations.of<Texte>(this, Texte) ?? _texte;
}
