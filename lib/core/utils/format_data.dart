const _luni = [
  'ianuarie',
  'februarie',
  'martie',
  'aprilie',
  'mai',
  'iunie',
  'iulie',
  'august',
  'septembrie',
  'octombrie',
  'noiembrie',
  'decembrie',
];

/// „9 decembrie 2026”.
String dataInRomana(DateTime d) => '${d.day} ${_luni[d.month - 1]} ${d.year}';

/// „9 decembrie 2026, 14:05”.
String dataSiOra(DateTime d) =>
    '${dataInRomana(d)}, ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// „acum”, „acum 5 min”, „acum 3 h”, „ieri”, apoi data: pentru liste de
/// mesaje, unde contează cât de recent e ceva. [acum] e pentru teste.
String timpRelativ(DateTime d, {DateTime? acum}) {
  final n = acum ?? DateTime.now();
  final dif = n.difference(d);
  if (dif.inMinutes < 1) return 'acum';
  if (dif.inMinutes < 60) return 'acum ${dif.inMinutes} min';
  final azi = DateTime(n.year, n.month, n.day);
  final ziua = DateTime(d.year, d.month, d.day);
  if (ziua == azi) return 'acum ${dif.inHours} h';
  if (azi.difference(ziua).inDays == 1) return 'ieri';
  return dataInRomana(d);
}

/// „decembrie 2026”.
String lunaSiAnul(DateTime d) => '${_luni[d.month - 1]} ${d.year}';
