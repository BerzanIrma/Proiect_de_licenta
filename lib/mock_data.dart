import 'package:flutter/material.dart';
import 'models.dart';

const categorii = <Categorie>[
  Categorie('Electrocasnice', Icons.local_laundry_service_outlined,
      ['masina de spalat', 'frigider', 'cuptor', 'aspirator', 'rufe']),
  Categorie('Instalații sanitare', Icons.water_drop_outlined,
      ['chiuvet', 'robinet', 'sifon', 'scurgere', 'teava', 'picur']),
  Categorie('Electricitate', Icons.bolt_outlined,
      ['priza', 'intrerupator', 'siguranta', 'scantei', 'bec', 'curent']),
  Categorie('Încălzire', Icons.thermostat_outlined,
      ['calorifer', 'centrala', 'aer conditionat', 'incalzire']),
  Categorie('Reparații', Icons.handyman_outlined,
      ['usa', 'geam', 'perete', 'parchet', 'balama']),
  Categorie('Curățenie', Icons.cleaning_services_outlined,
      ['mucegai', 'miros', 'pata', 'gandaci', 'soareci']),
];

final List<Problema> probleme = [
  Problema(
    id: '1',
    titlu: 'Mașina de spălat nu stoarce rufele',
    descriere:
        'După spălare rufele rămân foarte ude. Tamburul se învârte, dar nu mai accelerează la stoarcere.',
    categorie: categorii[0],
    urgenta: Urgenta.mediu,
    stare: StareProblema.rezolvata,
    solutii: [
      Solutie('Andrei M.', 'Verifică filtrul de scurgere, de multe ori e înfundat cu scame.',
          suma: 18, nrEvaluari: 4),
      Solutie('Maria C.', 'Curăță furtunul de evacuare și verifică dacă nu e îndoit.',
          suma: 9, nrEvaluari: 2),
    ],
  ),
  Problema(
    id: '2',
    titlu: 'Apa picură de sub chiuvetă',
    descriere:
        'Am observat o baltă mică sub chiuvetă. Picură de la îmbinarea sifonului, mai ales când folosesc apa caldă.',
    categorie: categorii[1],
    urgenta: Urgenta.ridicat,
    solutii: [
      Solutie('Ion P.', 'Strânge piulița sifonului și înlocuiește garnitura dacă e uzată.',
          suma: 14, nrEvaluari: 3),
    ],
  ),
  Problema(
    id: '3',
    titlu: 'Priza din bucătărie face scântei',
    descriere: 'Când conectez fierbătorul, priza face scântei și miroase a ars.',
    categorie: categorii[2],
    urgenta: Urgenta.ridicat,
    risc: true,
    solutii: [
      Solutie('Vlad R.', 'Oprește siguranța și cheamă un electrician. Nu folosi priza.',
          suma: 20, nrEvaluari: 4),
    ],
  ),
  Problema(
    id: '4',
    titlu: 'Mucegai pe peretele din baie',
    descriere: 'Apar pete negre în colțul băii, după fiecare duș. Ventilația pare slabă.',
    categorie: categorii[5],
    urgenta: Urgenta.mediu,
  ),
];

/// Clasificare automată simplă pe cuvinte-cheie (aceeași idee ca în baza de date).
Categorie? sugereazaCategorie(String text) {
  final t = ' ${_norm(text)} ';
  Categorie? best;
  var bestScore = 0, second = 0;
  for (final c in categorii) {
    var s = 0;
    for (final k in c.cuvinte) {
      if (t.contains(' $k') || t.contains(k)) s += 2;
    }
    if (s > bestScore) {
      second = bestScore;
      bestScore = s;
      best = c;
    } else if (s > second) {
      second = s;
    }
  }
  return (bestScore >= 2 && bestScore - second >= 2) ? best : null;
}

List<Problema> similare(String text) {
  final cuv = _norm(text).split(' ').where((w) => w.length > 4).toSet();
  if (cuv.isEmpty) return [];
  return probleme.where((p) {
    final t = _norm('${p.titlu} ${p.descriere}');
    return cuv.where(t.contains).length >= 2;
  }).take(3).toList();
}

String _norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ăâ]'), 'a')
    .replaceAll('î', 'i')
    .replaceAll(RegExp('[șş]'), 's')
    .replaceAll(RegExp('[țţ]'), 't')
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');
