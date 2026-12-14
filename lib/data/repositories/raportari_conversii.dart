import 'package:asistenta_casnica/data/models/raportare.dart';

// Conversii între raportările din aplicație și tabelul „raportari”
// (fără rețea, ca să poată fi testate).

/// Coloana `motiv` din schemă e un singur text: codul motivului, urmat
/// opțional de „: ” și detaliile scrise de utilizator.
String motivPentruServer(MotivRaportare motiv, String? text) {
  final t = text?.trim() ?? '';
  return t.isEmpty ? motiv.name : '${motiv.name}: $t';
}

/// Motivul și detaliile din coloana `motiv`. Un text fără cod cunoscut
/// (ex. scris direct în baza de date) devine „Altul”, cu tot textul.
(MotivRaportare, String?) motivDinServer(String valoare) {
  final i = valoare.indexOf(':');
  final cod = (i == -1 ? valoare : valoare.substring(0, i)).trim();
  final motiv = MotivRaportare.values.where((m) => m.name == cod).firstOrNull;
  if (motiv == null) return (MotivRaportare.altul, valoare.trim());
  final rest = i == -1 ? '' : valoare.substring(i + 1).trim();
  return (motiv, rest.isEmpty ? null : rest);
}

const _stari = {
  'in_examinare': StareRaportare.inAsteptare,
  'respinsa': StareRaportare.respinsa,
  'acceptata': StareRaportare.acceptata,
};

StareRaportare stareRaportareDinServer(String v) =>
    _stari[v] ?? (throw FormatException('Stare de raportare necunoscută: $v'));

/// Coloana cu id-ul conținutului raportat, după tip.
String coloanaContinut(TipContinut tip) => switch (tip) {
  TipContinut.problema => 'id_problema',
  TipContinut.solutie => 'id_solutie',
  TipContinut.comentariu => 'id_comentariu',
};

const coloaneRaportare =
    'id, id_utilizator, tip_continut, id_problema, id_solutie, id_comentariu, '
    'motiv, stare, data_raportare, decizie, motiv_decizie, data_decizie';

/// O raportare din rândul citit din „raportari” (cu [coloaneRaportare]).
Raportare raportareDinRand(Map<String, dynamic> r) {
  final tip = TipContinut.values.byName(r['tip_continut'] as String);
  final (motiv, text) = motivDinServer(r['motiv'] as String);
  final decizie = r['decizie'] as String?;
  final dataDecizie = r['data_decizie'] as String?;
  return Raportare(
    id: '${r['id']}',
    tip: tip,
    idContinut: '${r[coloanaContinut(tip)]}',
    idUtilizator: r['id_utilizator'] as String,
    motiv: motiv,
    text: text,
    data: DateTime.parse(r['data_raportare'] as String).toLocal(),
    stare: stareRaportareDinServer(r['stare'] as String),
    decizie: decizie == null ? null : DecizieModerare.values.byName(decizie),
    motivDecizie: r['motiv_decizie'] as String?,
    dataDecizie: dataDecizie == null
        ? null
        : DateTime.parse(dataDecizie).toLocal(),
  );
}

/// Ordinea pentru administrator: cele nerezolvate primele, de la cea mai
/// veche (așteaptă de cel mai mult timp); apoi cele rezolvate, de la cea
/// mai recentă decizie.
List<Raportare> ordoneazaRaportari(Iterable<Raportare> raportari) =>
    raportari.toList()..sort((a, b) {
      if (a.stare.rezolvata != b.stare.rezolvata) {
        return a.stare.rezolvata ? 1 : -1;
      }
      if (!a.stare.rezolvata) return a.data.compareTo(b.data);
      return (b.dataDecizie ?? b.data).compareTo(a.dataDecizie ?? a.data);
    });
