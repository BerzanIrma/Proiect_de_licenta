import 'package:asistenta_casnica/core/limba/limba.dart';

/// Numele lunii (1–12) în limba interfeței, la genitiv („9 decembrie”,
/// „9 декабря”).
String _luna(int luna) => switch (luna) {
  1 => tx.lunaIanuarie,
  2 => tx.lunaFebruarie,
  3 => tx.lunaMartie,
  4 => tx.lunaAprilie,
  5 => tx.lunaMai,
  6 => tx.lunaIunie,
  7 => tx.lunaIulie,
  8 => tx.lunaAugust,
  9 => tx.lunaSeptembrie,
  10 => tx.lunaOctombrie,
  11 => tx.lunaNoiembrie,
  _ => tx.lunaDecembrie,
};

/// „9 decembrie 2026” / „9 декабря 2026”.
String dataInRomana(DateTime d) => '${d.day} ${_luna(d.month)} ${d.year}';

/// „9 decembrie 2026, 14:05”.
String dataSiOra(DateTime d) =>
    '${dataInRomana(d)}, ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// „acum”, „acum 5 min”, „acum 3 h”, „ieri”, apoi data: pentru liste de
/// mesaje, unde contează cât de recent e ceva. [acum] e pentru teste.
String timpRelativ(DateTime d, {DateTime? acum}) {
  final n = acum ?? DateTime.now();
  final dif = n.difference(d);
  if (dif.inMinutes < 1) return tx.timpAcum;
  if (dif.inMinutes < 60) return tx.timpMinute(dif.inMinutes);
  final azi = DateTime(n.year, n.month, n.day);
  final ziua = DateTime(d.year, d.month, d.day);
  if (ziua == azi) return tx.timpOre(dif.inHours);
  if (azi.difference(ziua).inDays == 1) return tx.timpIeri;
  return dataInRomana(d);
}

/// „decembrie 2026” / „декабрь 2026”.
String lunaSiAnul(DateTime d) => '${tx.lunaNominativ('m${d.month}')} ${d.year}';
