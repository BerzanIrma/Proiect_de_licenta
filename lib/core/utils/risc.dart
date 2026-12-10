import 'package:asistenta_casnica/core/utils/cautare.dart';
import 'package:asistenta_casnica/core/config/risc.dart';

final _regex = RegExp(
  '(^|[^a-z0-9])(${indicatoriRisc.map((i) => RegExp.escape(normalizeaza(i))).join('|')})',
);

/// Indicatorul de risc găsit în text, sau null. Potrivire la început de
/// cuvânt, fără diacritice și fără litere mari.
String? indicatorRisc(String text) =>
    _regex.firstMatch(normalizeaza(text))?.group(2);

bool areRisc(String titlu, String descriere) =>
    indicatorRisc('$titlu\n$descriere') != null;
